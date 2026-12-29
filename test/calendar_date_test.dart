import 'package:flutter_test/flutter_test.dart';
import 'package:roombook/domain/calendar_date.dart';

void main() {
  group('nights (trap 6)', () {
    test('10 Jan to 13 Jan is three nights, not four', () {
      const a = CalendarDate(2027, 1, 10);
      const b = CalendarDate(2027, 1, 13);
      expect(a.nightsUntil(b), 3);
    });

    test('one night', () {
      expect(
        const CalendarDate(
          2027,
          1,
          10,
        ).nightsUntil(const CalendarDate(2027, 1, 11)),
        1,
      );
    });

    test('same day is zero nights (not a stay)', () {
      expect(
        const CalendarDate(
          2027,
          1,
          10,
        ).nightsUntil(const CalendarDate(2027, 1, 10)),
        0,
      );
    });

    test('check-out before check-in is negative', () {
      expect(
        const CalendarDate(
          2027,
          1,
          13,
        ).nightsUntil(const CalendarDate(2027, 1, 10)),
        -3,
      );
    });

    test('nights are counted across a month and a year boundary', () {
      expect(
        const CalendarDate(
          2027,
          1,
          30,
        ).nightsUntil(const CalendarDate(2027, 2, 2)),
        3,
      );
      expect(
        const CalendarDate(
          2026,
          12,
          31,
        ).nightsUntil(const CalendarDate(2027, 1, 1)),
        1,
      );
    });

    test('a spring-forward DST day is still one night', () {
      // India keeps no DST, but a device set to a zone that springs forward
      // must not count that day as a fraction. Using UTC day ordinals makes
      // the count independent of any local shift.
      expect(
        const CalendarDate(
          2027,
          3,
          8,
        ).nightsUntil(const CalendarDate(2027, 3, 9)),
        1,
      );
    });
  });

  group('parse / format', () {
    test('ISO round-trips', () {
      final d = CalendarDate.parse('2027-01-09');
      expect(d, const CalendarDate(2027, 1, 9));
      expect(d!.iso, '2027-01-09');
    });

    test('a non-date is rejected, not rolled over', () {
      expect(CalendarDate.parse('2027-02-30'), isNull);
      expect(CalendarDate.parse('2027-13-01'), isNull);
      expect(CalendarDate.parse('2027-00-10'), isNull);
      expect(CalendarDate.parse('09-01-2027'), isNull);
      expect(CalendarDate.parse('not a date'), isNull);
    });
  });

  group('addDays and ordering', () {
    test('addDays crosses a month end', () {
      expect(
        const CalendarDate(2027, 1, 30).addDays(3),
        const CalendarDate(2027, 2, 2),
      );
    });

    test('before / after', () {
      expect(
        const CalendarDate(
          2027,
          1,
          10,
        ).isBefore(const CalendarDate(2027, 1, 11)),
        isTrue,
      );
      expect(
        const CalendarDate(
          2027,
          1,
          11,
        ).isAfter(const CalendarDate(2027, 1, 10)),
        isTrue,
      );
      expect(
        const CalendarDate(
          2027,
          1,
          10,
        ).isBefore(const CalendarDate(2027, 1, 10)),
        isFalse,
      );
    });
  });
}
