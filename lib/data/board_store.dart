import 'package:flutter/foundation.dart';

import '../domain/board.dart';
import '../domain/booking.dart';
import '../domain/booking_draft.dart';
import '../domain/calendar_date.dart';
import '../domain/money.dart';
import 'board_repository.dart';

/// What happened when a booking was offered to the board.
class BookingSaveResult {
  const BookingSaveResult.saved(this.booking)
    : problems = const <DraftProblem>[],
      clashes = const <Booking>[],
      blocked = null;
  const BookingSaveResult.incomplete(this.problems)
    : booking = null,
      clashes = const <Booking>[],
      blocked = null;
  const BookingSaveResult.clash(this.clashes)
    : booking = null,
      problems = const <DraftProblem>[],
      blocked = null;
  const BookingSaveResult.refused(this.blocked)
    : booking = null,
      problems = const <DraftProblem>[],
      clashes = const <Booking>[];

  /// The saved booking, when it went through.
  final Booking? booking;

  /// Field problems, when the draft was incomplete.
  final List<DraftProblem> problems;

  /// The bookings it clashed with, when the room was not free.
  final List<Booking> clashes;

  /// A plain reason the save was refused outright (e.g. a damaged board).
  final String? blocked;

  bool get ok => booking != null;
}

/// Holds the one board the app is showing and writes every change to the
/// phone.
///
/// All the availability maths lives in [Board]; this class decides *when* to
/// save, where new ids come from, and refuses to write over a board it could
/// not read.
class BoardStore extends ChangeNotifier {
  BoardStore(this._repository) {
    final loaded = _repository.load();
    _board = loaded.board;
    _damage = loaded.damage;
  }

  final BoardRepository _repository;

  late Board _board;
  Board get board => _board;

  /// Set when the stored board could not be read. While set, every mutation is
  /// refused so the unreadable file is never silently overwritten; the UI
  /// shows it and offers [discardDamaged].
  String? _damage;
  String? get damage => _damage;
  bool get isDamaged => _damage != null;

  /// Whether the board can be kept at all on this phone.
  bool get isPersistent => _repository.isPersistent;

  /// Set when the last write could not be stored, so the UI can say so instead
  /// of pretending the booking is safe.
  String? _saveError;
  String? get saveError => _saveError;

  int _sequence = 0;

  String _newId(String prefix) {
    _sequence++;
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    return '$prefix-$stamp-$_sequence';
  }

  Future<void> _commit(Board next) async {
    _board = next;
    notifyListeners();
    final ok = await _repository.save(next);
    final error = ok ? null : 'This phone would not store the last change.';
    if (error != _saveError) {
      _saveError = error;
      notifyListeners();
    }
  }

  /// Throws away an unreadable stored board and starts fresh. The only way out
  /// of the damaged state, and it is destructive, so the UI confirms first.
  Future<void> discardDamaged() async {
    await _repository.clear();
    _board = Board.empty;
    _damage = null;
    notifyListeners();
  }

  // ------------------------------------------------------------------ rooms

  /// Adds a room, refusing a name that folds to one already on the board
  /// (trap 20). Returns the new room, or `null` with a reason.
  ({Room? room, String? error}) addRoom(String name) {
    if (isDamaged) return (room: null, error: _damage);
    final trimmed = name.trim();
    if (trimmed.isEmpty) return (room: null, error: 'Give the room a name.');
    final clash = _board.roomByName(trimmed);
    if (clash != null) {
      return (room: null, error: 'Already have a room like "${clash.name}".');
    }
    final room = Room(id: _newId('r'), name: trimmed);
    _commit(_board.withRoom(room));
    return (room: room, error: null);
  }

  String? renameRoom(String roomId, String name) {
    if (isDamaged) return _damage;
    final room = _board.roomById(roomId);
    if (room == null) return 'That room is gone.';
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'Give the room a name.';
    final clash = _board.roomByName(trimmed);
    if (clash != null && clash.id != roomId) {
      return 'Already have a room like "${clash.name}".';
    }
    _commit(_board.withRoom(room.copyWith(name: trimmed)));
    return null;
  }

  /// Removes a room, refusing while an active booking still points at it
  /// (trap 11: a booking with no room would read as a vanished guest).
  String? removeRoom(String roomId) {
    if (isDamaged) return _damage;
    if (_board.roomById(roomId) == null) return 'That room is gone.';
    if (_board.roomInUse(roomId)) {
      return 'This room still has bookings. Cancel them first.';
    }
    _commit(_board.withoutRoom(roomId));
    return null;
  }

  // --------------------------------------------------------------- bookings

  /// Offers a draft to the board. Saves only a complete draft for a room that
  /// is free for the stay; otherwise reports exactly why.
  Future<BookingSaveResult> addBooking(BookingDraft draft) async {
    if (isDamaged) return BookingSaveResult.refused(_damage!);
    final problems = draft.problems();
    if (problems.isNotEmpty) return BookingSaveResult.incomplete(problems);
    final clashes = _board.conflicts(
      draft.roomId!,
      draft.checkIn!,
      draft.checkOut!,
    );
    if (clashes.isNotEmpty) return BookingSaveResult.clash(clashes);
    final booking = Booking(
      id: _newId('b'),
      roomId: draft.roomId!,
      guestName: draft.guestName.trim(),
      guestPhone: draft.guestPhone.trim(),
      checkIn: draft.checkIn!,
      checkOut: draft.checkOut!,
      ratePerNightMinor: draft.rateMinor!,
      note: draft.note.trim(),
      createdAt: DateTime.now(),
    );
    await _commit(_board.withBooking(booking));
    return BookingSaveResult.saved(booking);
  }

  /// Rewrites an existing booking, re-checking the room is free for the new
  /// dates against every *other* booking (trap: an edit must not clash with
  /// itself, and must re-check).
  Future<BookingSaveResult> updateBooking(
    String bookingId,
    BookingDraft draft,
  ) async {
    if (isDamaged) return BookingSaveResult.refused(_damage!);
    final existing = _board.bookingById(bookingId);
    if (existing == null) {
      return const BookingSaveResult.refused('That booking is gone.');
    }
    final problems = draft.problems();
    if (problems.isNotEmpty) return BookingSaveResult.incomplete(problems);
    final clashes = _board.conflicts(
      draft.roomId!,
      draft.checkIn!,
      draft.checkOut!,
      excludeBookingId: bookingId,
    );
    if (clashes.isNotEmpty) return BookingSaveResult.clash(clashes);
    final updated = existing.copyWith(
      roomId: draft.roomId,
      guestName: draft.guestName.trim(),
      guestPhone: draft.guestPhone.trim(),
      checkIn: draft.checkIn,
      checkOut: draft.checkOut,
      ratePerNightMinor: draft.rateMinor,
      note: draft.note.trim(),
    );
    await _commit(_board.withBooking(updated));
    return BookingSaveResult.saved(updated);
  }

  Future<void> cancelBooking(String bookingId) async {
    if (isDamaged) return;
    final existing = _board.bookingById(bookingId);
    if (existing == null || !existing.isActive) return;
    await _commit(
      _board.withBooking(existing.copyWith(status: BookingStatus.cancelled)),
    );
  }

  Future<void> reinstateBooking(String bookingId) async {
    if (isDamaged) return;
    final existing = _board.bookingById(bookingId);
    if (existing == null || existing.isActive) return;
    // Only reinstate when the room is still free; otherwise reinstating would
    // create exactly the double-booking the board exists to stop.
    final clashes = _board.conflicts(
      existing.roomId,
      existing.checkIn,
      existing.checkOut,
      excludeBookingId: bookingId,
    );
    if (clashes.isNotEmpty) return;
    await _commit(
      _board.withBooking(existing.copyWith(status: BookingStatus.confirmed)),
    );
  }

  // --------------------------------------------------------------- settings

  Future<void> setCurrency(Currency currency) async {
    if (isDamaged) return;
    await _commit(_board.copyWith(currency: currency));
  }

  Future<void> setPropertyName(String name) async {
    if (isDamaged) return;
    await _commit(_board.copyWith(propertyName: name.trim()));
  }

  /// Empties the board on this phone. There is no copy anywhere else, so the
  /// caller must confirm first.
  Future<void> deleteEverything() async {
    await _repository.clear();
    _board = Board.empty;
    _damage = null;
    notifyListeners();
  }

  /// Convenience for the UI: today, taken at the moment it is asked (trap 21).
  CalendarDate get today => CalendarDate.from(DateTime.now());
}
