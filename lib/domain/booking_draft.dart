/// The booking being filled in, before it reaches the board.
///
/// The question "may this be saved?" is answered here by a pure function with
/// a test beside it, rather than by a disabled button buried in the widget
/// tree. The clash check against other bookings is separate and lives on
/// [Board], because it needs the whole board; this covers only the fields of
/// the one booking.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'calendar_date.dart';
import 'money.dart';

/// Why a draft booking cannot be saved yet.
enum DraftProblem {
  roomMissing,
  guestMissing,
  checkInMissing,
  checkOutMissing,
  checkOutNotAfterCheckIn,
  rateMissing,
}

/// A booking that has not been written yet.
class BookingDraft {
  const BookingDraft({
    this.roomId,
    this.guestName = '',
    this.guestPhone = '',
    this.checkIn,
    this.checkOut,
    this.rateMinor,
    this.note = '',
  });

  final String? roomId;
  final String guestName;
  final String guestPhone;
  final CalendarDate? checkIn;
  final CalendarDate? checkOut;

  /// Already-parsed rate in minor units, or `null` when the field is empty or
  /// did not parse. The UI reports a bad rate from [parseMoney] directly, so
  /// only a good value ever reaches here.
  final int? rateMinor;

  final String note;

  /// Nights for this draft, or `null` when either date is missing or the dates
  /// are not a real stay.
  int? get nights {
    final ci = checkIn;
    final co = checkOut;
    if (ci == null || co == null) return null;
    final n = ci.nightsUntil(co);
    return n >= 1 ? n : null;
  }

  /// The quote for this draft (rate x nights), or `null` when it cannot be
  /// worked out yet. Never shown as a figure until both parts are present, so
  /// a half-filled form never displays a misleading ₹0.
  int? get totalMinor {
    final n = nights;
    final r = rateMinor;
    if (n == null || r == null) return null;
    return r * n;
  }

  /// Everything standing between this draft and the board, in the order a
  /// person would fix it.
  List<DraftProblem> problems() {
    final out = <DraftProblem>[];
    if (roomId == null || roomId!.isEmpty) out.add(DraftProblem.roomMissing);
    if (guestName.trim().isEmpty) out.add(DraftProblem.guestMissing);
    if (checkIn == null) out.add(DraftProblem.checkInMissing);
    if (checkOut == null) out.add(DraftProblem.checkOutMissing);
    if (checkIn != null && checkOut != null && !checkIn!.isBefore(checkOut!)) {
      out.add(DraftProblem.checkOutNotAfterCheckIn);
    }
    if (rateMinor == null || rateMinor! <= 0) out.add(DraftProblem.rateMissing);
    return out;
  }

  /// True only when every field is present and sane. The clash check is still
  /// to come; this does not mean the room is free.
  bool get isComplete => problems().isEmpty;

  BookingDraft copyWith({
    String? roomId,
    String? guestName,
    String? guestPhone,
    CalendarDate? checkIn,
    CalendarDate? checkOut,
    int? rateMinor,
    String? note,
    bool clearRate = false,
    bool clearCheckIn = false,
    bool clearCheckOut = false,
  }) => BookingDraft(
    roomId: roomId ?? this.roomId,
    guestName: guestName ?? this.guestName,
    guestPhone: guestPhone ?? this.guestPhone,
    checkIn: clearCheckIn ? null : (checkIn ?? this.checkIn),
    checkOut: clearCheckOut ? null : (checkOut ?? this.checkOut),
    rateMinor: clearRate ? null : (rateMinor ?? this.rateMinor),
    note: note ?? this.note,
  );
}
