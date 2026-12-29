/// Rooms and bookings — the records the board is made of.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'calendar_date.dart';
import 'money.dart';

/// Folds a room or guest name to a shape that can be compared for identity,
/// so "Room 1" and "room1", "A. Rao" and "a rao" are treated as the same thing
/// and a typo never silently opens a second room the board thinks is free
/// (trap 20). Case, spaces and punctuation are removed.
String foldName(String name) =>
    name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

/// A room that can be let.
class Room {
  const Room({required this.id, required this.name});

  final String id;

  /// As the owner writes it, e.g. "Garden Room". Not normalised for display.
  final String name;

  /// The identity key used to match rooms and to catch look-alike names.
  String get key => foldName(name);

  Room copyWith({String? name}) => Room(id: id, name: name ?? this.name);

  Map<String, dynamic> toJson() => <String, dynamic>{'id': id, 'name': name};

  static Room? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    if (id is! String || id.isEmpty) return null;
    if (name is! String || name.trim().isEmpty) return null;
    return Room(id: id, name: name);
  }
}

/// Whether a booking still holds the room.
enum BookingStatus {
  confirmed,
  cancelled;

  String get code =>
      this == BookingStatus.cancelled ? 'cancelled' : 'confirmed';

  static BookingStatus fromCode(String? code) =>
      code == 'cancelled' ? BookingStatus.cancelled : BookingStatus.confirmed;
}

/// One stay in one room.
///
/// The stay runs from [checkIn] (the first night) to [checkOut] (the morning
/// the guest leaves). The night of the check-out date is **not** occupied, so
/// one guest may check in on the very day another checks out. The constructor
/// refuses a stay of fewer than one night and a non-positive rate: those are
/// not real bookings and must never reach the board.
class Booking {
  Booking({
    required this.id,
    required this.roomId,
    required this.guestName,
    required this.checkIn,
    required this.checkOut,
    required this.ratePerNightMinor,
    required this.createdAt,
    this.status = BookingStatus.confirmed,
    this.guestPhone = '',
    this.note = '',
  }) {
    if (!checkIn.isBefore(checkOut)) {
      throw ArgumentError.value(
        checkOut.iso,
        'checkOut',
        'must be at least one night after check-in (${checkIn.iso})',
      );
    }
    if (ratePerNightMinor <= 0 || ratePerNightMinor > maxRateMinor) {
      throw ArgumentError.value(
        ratePerNightMinor,
        'ratePerNightMinor',
        'must be between 1 and $maxRateMinor minor units',
      );
    }
    if (roomId.isEmpty) {
      throw ArgumentError.value(roomId, 'roomId', 'must not be empty');
    }
    if (guestName.trim().isEmpty) {
      throw ArgumentError.value(guestName, 'guestName', 'must not be empty');
    }
  }

  final String id;
  final String roomId;
  final String guestName;
  final String guestPhone;
  final CalendarDate checkIn;
  final CalendarDate checkOut;

  /// Always positive, in minor units (paise / centavos).
  final int ratePerNightMinor;

  final BookingStatus status;
  final String note;

  /// When the record was created, kept separate from the stay dates (trap 4).
  final DateTime createdAt;

  /// Nights the guest sleeps: at least one, by construction.
  int get nights => checkIn.nightsUntil(checkOut);

  /// Total for the stay in minor units — the quote. Exact: rate x nights.
  int get totalMinor => ratePerNightMinor * nights;

  bool get isActive => status == BookingStatus.confirmed;

  /// True when this stay and the half-open range [[otherIn], [otherOut]))
  /// share at least one night. The check-out night is free, so a stay that
  /// ends exactly when the other begins does not overlap (trap 1 / core rule).
  bool overlapsRange(CalendarDate otherIn, CalendarDate otherOut) =>
      checkIn.isBefore(otherOut) && otherIn.isBefore(checkOut);

  Booking copyWith({
    String? roomId,
    String? guestName,
    String? guestPhone,
    CalendarDate? checkIn,
    CalendarDate? checkOut,
    int? ratePerNightMinor,
    BookingStatus? status,
    String? note,
  }) => Booking(
    id: id,
    roomId: roomId ?? this.roomId,
    guestName: guestName ?? this.guestName,
    guestPhone: guestPhone ?? this.guestPhone,
    checkIn: checkIn ?? this.checkIn,
    checkOut: checkOut ?? this.checkOut,
    ratePerNightMinor: ratePerNightMinor ?? this.ratePerNightMinor,
    status: status ?? this.status,
    note: note ?? this.note,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'roomId': roomId,
    'guestName': guestName,
    if (guestPhone.isNotEmpty) 'guestPhone': guestPhone,
    'checkIn': checkIn.iso,
    'checkOut': checkOut.iso,
    'ratePerNightMinor': ratePerNightMinor,
    'status': status.code,
    if (note.isNotEmpty) 'note': note,
    'createdAt': createdAt.toIso8601String(),
  };

  /// Reads a booking back from storage, or `null` if the record is unusable.
  /// A record that cannot be trusted (bad dates, missing room, non-positive
  /// rate) is treated as unreadable, not quietly dropped into a valid-looking
  /// booking — see [Board.decode] for how the whole file is then refused.
  static Booking? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final roomId = raw['roomId'];
    final guestName = raw['guestName'];
    final rate = raw['ratePerNightMinor'];
    if (id is! String || id.isEmpty) return null;
    if (roomId is! String || roomId.isEmpty) return null;
    if (guestName is! String || guestName.trim().isEmpty) return null;
    if (rate is! int || rate <= 0 || rate > maxRateMinor) return null;
    final checkIn = raw['checkIn'] is String
        ? CalendarDate.parse(raw['checkIn'] as String)
        : null;
    final checkOut = raw['checkOut'] is String
        ? CalendarDate.parse(raw['checkOut'] as String)
        : null;
    if (checkIn == null || checkOut == null) return null;
    if (!checkIn.isBefore(checkOut)) return null;
    final createdAt = raw['createdAt'] is String
        ? DateTime.tryParse(raw['createdAt'] as String)
        : null;
    if (createdAt == null) return null;
    final phone = raw['guestPhone'];
    final note = raw['note'];
    return Booking(
      id: id,
      roomId: roomId,
      guestName: guestName,
      guestPhone: phone is String ? phone : '',
      checkIn: checkIn,
      checkOut: checkOut,
      ratePerNightMinor: rate,
      status: BookingStatus.fromCode(raw['status'] as String?),
      note: note is String ? note : '',
      createdAt: createdAt,
    );
  }
}
