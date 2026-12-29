import 'package:flutter_test/flutter_test.dart';
import 'package:roombook/domain/board.dart';
import 'package:roombook/domain/booking.dart';
import 'package:roombook/domain/calendar_date.dart';
import 'package:roombook/domain/money.dart';
import 'package:roombook/domain/quote.dart';

void main() {
  group('quoteMessage (trap 7 / 22) — matches a hand calculation', () {
    final room = const Room(id: 'r1', name: 'Garden Room');
    final booking = Booking(
      id: 'b1',
      roomId: 'r1',
      guestName: 'Asha Rao',
      checkIn: const CalendarDate(2027, 1, 10),
      checkOut: const CalendarDate(2027, 1, 13),
      ratePerNightMinor: 180000, // ₹1,800
      createdAt: DateTime(2027, 1, 1),
    );

    test('total is rate x nights, exact in minor units', () {
      // Hand calc: 3 nights x ₹1,800 = ₹5,400 = 540000 paise.
      expect(booking.nights, 3);
      expect(booking.totalMinor, 540000);
    });

    test('the message states the nights, rate and total', () {
      final msg = quoteMessage(
        booking,
        room,
        Currency.inr,
        propertyName: 'Hill View Homestay',
      );
      expect(msg, contains('Hill View Homestay'));
      expect(msg, contains('Quote for Asha Rao'));
      expect(msg, contains('Room: Garden Room'));
      expect(msg, contains('Nights: 3'));
      expect(msg, contains('₹1,800 / night'));
      expect(msg, contains('Total: ₹5,400'));
    });

    test('a single night reads "night", not "nights"', () {
      final one = booking.copyWith(checkOut: const CalendarDate(2027, 1, 11));
      final msg = quoteMessage(one, room, Currency.inr);
      expect(one.nights, 1);
      expect(msg, contains('1 night x'));
    });
  });

  group('availabilityMessage (trap 11) — never a silent all-clear', () {
    final board = Board(
      rooms: const [
        Room(id: 'r1', name: 'Garden Room'),
        Room(id: 'r2', name: 'Loft'),
      ],
      bookings: [
        Booking(
          id: 'b1',
          roomId: 'r1',
          guestName: 'Asha',
          checkIn: const CalendarDate(2027, 1, 10),
          checkOut: const CalendarDate(2027, 1, 13),
          ratePerNightMinor: 180000,
          createdAt: DateTime(2027, 1, 1),
        ),
      ],
      propertyName: 'Hill View',
    );

    test('lists the free rooms', () {
      final msg = availabilityMessage(
        board,
        const CalendarDate(2027, 1, 10),
        const CalendarDate(2027, 1, 12),
      );
      expect(msg, contains('Free rooms:'));
      expect(msg, contains('- Loft'));
      expect(msg, isNot(contains('- Garden Room')));
    });

    test('says plainly when nothing is free', () {
      final full = Board(
        rooms: const [Room(id: 'r1', name: 'Garden Room')],
        bookings: board.bookings,
      );
      final msg = availabilityMessage(
        full,
        const CalendarDate(2027, 1, 10),
        const CalendarDate(2027, 1, 12),
      );
      expect(msg, contains('no rooms are free'));
    });

    test('says plainly when no rooms are set up', () {
      final msg = availabilityMessage(
        const Board(),
        const CalendarDate(2027, 1, 10),
        const CalendarDate(2027, 1, 12),
      );
      expect(msg, contains('No rooms have been set up'));
    });
  });
}
