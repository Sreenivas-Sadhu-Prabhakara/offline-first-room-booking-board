import 'package:flutter_test/flutter_test.dart';
import 'package:roombook/domain/booking_draft.dart';
import 'package:roombook/domain/calendar_date.dart';

void main() {
  group('BookingDraft.problems', () {
    test('an empty draft names every missing field', () {
      final p = const BookingDraft().problems();
      expect(p, contains(DraftProblem.roomMissing));
      expect(p, contains(DraftProblem.guestMissing));
      expect(p, contains(DraftProblem.checkInMissing));
      expect(p, contains(DraftProblem.checkOutMissing));
      expect(p, contains(DraftProblem.rateMissing));
    });

    test('check-out not after check-in is flagged', () {
      final draft = BookingDraft(
        roomId: 'r1',
        guestName: 'Asha',
        checkIn: const CalendarDate(2027, 1, 12),
        checkOut: const CalendarDate(2027, 1, 12),
        rateMinor: 180000,
      );
      expect(draft.problems(), contains(DraftProblem.checkOutNotAfterCheckIn));
      expect(draft.isComplete, isFalse);
    });

    test('a complete draft has no problems', () {
      final draft = BookingDraft(
        roomId: 'r1',
        guestName: 'Asha',
        checkIn: const CalendarDate(2027, 1, 10),
        checkOut: const CalendarDate(2027, 1, 13),
        rateMinor: 180000,
      );
      expect(draft.isComplete, isTrue);
    });

    test(
      'total is null until both nights and rate are present (no fake ₹0)',
      () {
        expect(const BookingDraft().totalMinor, isNull);
        final half = BookingDraft(
          roomId: 'r1',
          guestName: 'Asha',
          checkIn: const CalendarDate(2027, 1, 10),
          checkOut: const CalendarDate(2027, 1, 13),
        );
        expect(half.totalMinor, isNull);
        expect(half.nights, 3);
      },
    );

    test('a zero-night draft reports null nights', () {
      final draft = BookingDraft(
        checkIn: const CalendarDate(2027, 1, 10),
        checkOut: const CalendarDate(2027, 1, 10),
      );
      expect(draft.nights, isNull);
    });
  });
}
