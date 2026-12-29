/// The booking board itself: the rooms, the bookings, and every question of
/// "is this room free?" answered over them.
///
/// Immutable. Every change returns a new [Board], which keeps the availability
/// maths pure and makes saving a single assignment.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'dart:convert';

import 'booking.dart';
import 'calendar_date.dart';
import 'money.dart';

/// One room's status across a date range, for the board view.
class RoomStatus {
  const RoomStatus({required this.room, required this.clashes});

  final Room room;

  /// The confirmed bookings that occupy the room in the asked range. Empty
  /// means free.
  final List<Booking> clashes;

  bool get isFree => clashes.isEmpty;
}

/// The whole board.
class Board {
  const Board({
    this.rooms = const <Room>[],
    this.bookings = const <Booking>[],
    this.currency = Currency.inr,
    this.propertyName,
  });

  static const Board empty = Board();

  final List<Room> rooms;
  final List<Booking> bookings;

  /// The property's own currency. One property, one currency.
  final Currency currency;

  /// Optional, used to sign quotes and availability messages.
  final String? propertyName;

  // ---------------------------------------------------------------- lookups

  Room? roomById(String id) {
    for (final r in rooms) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// A room whose folded name matches [name], or `null`. Used to stop a typo
  /// creating a second room (trap 20).
  Room? roomByName(String name) {
    final key = foldName(name);
    if (key.isEmpty) return null;
    for (final r in rooms) {
      if (r.key == key) return r;
    }
    return null;
  }

  Booking? bookingById(String id) {
    for (final b in bookings) {
      if (b.id == id) return b;
    }
    return null;
  }

  // ----------------------------------------------------------- availability

  /// The confirmed bookings in [roomId] that clash with the stay
  /// [[checkIn], [checkOut])), ignoring the booking whose id is
  /// [excludeBookingId] (so editing a booking never clashes with itself).
  ///
  /// This is the one computation the whole tool exists for. A room is free for
  /// a stay exactly when this list is empty.
  List<Booking> conflicts(
    String roomId,
    CalendarDate checkIn,
    CalendarDate checkOut, {
    String? excludeBookingId,
  }) {
    final out = <Booking>[];
    for (final b in bookings) {
      if (b.roomId != roomId) continue;
      if (!b.isActive) continue;
      if (b.id == excludeBookingId) continue;
      if (b.overlapsRange(checkIn, checkOut)) out.add(b);
    }
    out.sort((a, b) => a.checkIn.compareTo(b.checkIn));
    return out;
  }

  /// Whether [roomId] can take the stay [[checkIn], [checkOut])).
  bool isAvailable(
    String roomId,
    CalendarDate checkIn,
    CalendarDate checkOut, {
    String? excludeBookingId,
  }) => conflicts(
    roomId,
    checkIn,
    checkOut,
    excludeBookingId: excludeBookingId,
  ).isEmpty;

  /// Every room with its clashes for the stay [[from], [to])), in the order the
  /// rooms were added. The board view and the availability message both read
  /// this; a room appears whether free or not, so a missing room can never be
  /// mistaken for a free one (trap 11).
  List<RoomStatus> statusFor(CalendarDate from, CalendarDate to) => rooms
      .map((r) => RoomStatus(room: r, clashes: conflicts(r.id, from, to)))
      .toList();

  /// Rooms free for the whole stay [[from], [to])).
  List<Room> freeRooms(CalendarDate from, CalendarDate to) =>
      statusFor(from, to).where((s) => s.isFree).map((s) => s.room).toList();

  // ------------------------------------------------------------------ sums

  /// Active bookings whose check-in is on or after [from], soonest first.
  List<Booking> upcomingFrom(CalendarDate from) {
    final out =
        bookings.where((b) => b.isActive && !b.checkIn.isBefore(from)).toList()
          ..sort((a, b) => a.checkIn.compareTo(b.checkIn));
    return out;
  }

  /// The value of all confirmed stays that have not yet checked out as of
  /// [asOf] — the money on the books. Cancelled stays are excluded.
  int bookedValueFrom(CalendarDate asOf) {
    var total = 0;
    for (final b in bookings) {
      if (!b.isActive) continue;
      if (b.checkOut.isAfter(asOf)) total += b.totalMinor;
    }
    return total;
  }

  // --------------------------------------------------------------- mutation

  Board withRoom(Room room) {
    final next = rooms.where((r) => r.id != room.id).toList()..add(room);
    return copyWith(rooms: next);
  }

  /// Removes a room. Refuses while any active booking still points at it, so
  /// the board can never hold a booking with no room (which would read as a
  /// vanished guest). The caller checks [roomInUse] first and tells the user.
  Board withoutRoom(String roomId) =>
      copyWith(rooms: rooms.where((r) => r.id != roomId).toList());

  /// Whether [roomId] has any active booking.
  bool roomInUse(String roomId) =>
      bookings.any((b) => b.roomId == roomId && b.isActive);

  Board withBooking(Booking booking) {
    final next = bookings.where((b) => b.id != booking.id).toList()
      ..add(booking);
    return copyWith(bookings: next);
  }

  Board copyWith({
    List<Room>? rooms,
    List<Booking>? bookings,
    Currency? currency,
    String? propertyName,
  }) => Board(
    rooms: rooms ?? this.rooms,
    bookings: bookings ?? this.bookings,
    currency: currency ?? this.currency,
    propertyName: propertyName ?? this.propertyName,
  );

  // -------------------------------------------------------------- storage

  Map<String, dynamic> toJson() => <String, dynamic>{
    'version': 1,
    'currency': currency.code,
    if (propertyName != null && propertyName!.isNotEmpty)
      'propertyName': propertyName,
    'rooms': rooms.map((r) => r.toJson()).toList(),
    'bookings': bookings.map((b) => b.toJson()).toList(),
  };

  String encode() => jsonEncode(toJson());

  /// Opens a stored board.
  ///
  /// A **missing or empty** store is a brand-new board — returned as
  /// [BoardLoad.fresh]. A store that is **present but unreadable** — not JSON,
  /// not the expected shape, a wrong version, or holding a room or booking
  /// record that cannot be trusted — is returned as [BoardLoad.damaged] and is
  /// never shown as an empty board. An empty board would read as "every room
  /// free", the most dangerous way this tool could fail (trap 11 / 23).
  static BoardLoad decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return const BoardLoad.fresh();
    }
    Object? parsed;
    try {
      parsed = jsonDecode(raw);
    } on FormatException {
      return const BoardLoad.damaged('the saved board is not readable');
    }
    if (parsed is! Map) {
      return const BoardLoad.damaged(
        'the saved board is not in the expected form',
      );
    }
    final version = parsed['version'];
    if (version != 1) {
      return BoardLoad.damaged('the saved board is version $version, not 1');
    }

    final rooms = <Room>[];
    final rawRooms = parsed['rooms'];
    if (rawRooms is! List) {
      return const BoardLoad.damaged('the saved board has no room list');
    }
    for (final item in rawRooms) {
      final r = Room.fromJson(item);
      if (r == null) {
        return const BoardLoad.damaged(
          'a room record in the saved board is damaged',
        );
      }
      if (rooms.any((x) => x.id == r.id)) {
        return const BoardLoad.damaged(
          'two rooms in the saved board share an id',
        );
      }
      rooms.add(r);
    }
    final roomIds = rooms.map((r) => r.id).toSet();

    final bookings = <Booking>[];
    final rawBookings = parsed['bookings'];
    if (rawBookings is! List) {
      return const BoardLoad.damaged('the saved board has no booking list');
    }
    for (final item in rawBookings) {
      final b = Booking.fromJson(item);
      if (b == null) {
        return const BoardLoad.damaged(
          'a booking record in the saved board is damaged',
        );
      }
      if (!roomIds.contains(b.roomId)) {
        return const BoardLoad.damaged(
          'a booking points at a room that is gone',
        );
      }
      if (bookings.any((x) => x.id == b.id)) {
        return const BoardLoad.damaged(
          'two bookings in the saved board share an id',
        );
      }
      bookings.add(b);
    }

    final propertyName = parsed['propertyName'];
    return BoardLoad.ok(
      Board(
        rooms: rooms,
        bookings: bookings,
        currency: Currency.fromCode(parsed['currency'] as String?),
        propertyName: propertyName is String && propertyName.isNotEmpty
            ? propertyName
            : null,
      ),
    );
  }
}

/// The three outcomes of opening a stored board.
class BoardLoad {
  const BoardLoad.fresh() : board = Board.empty, damage = null, isFresh = true;
  const BoardLoad.ok(this.board) : damage = null, isFresh = false;
  const BoardLoad.damaged(this.damage) : board = Board.empty, isFresh = false;

  final Board board;

  /// A plain description of what is wrong, or `null` when the board opened.
  final String? damage;

  /// True only for a never-used store.
  final bool isFresh;

  bool get isDamaged => damage != null;
}
