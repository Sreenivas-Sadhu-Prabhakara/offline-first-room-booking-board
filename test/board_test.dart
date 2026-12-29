import 'package:flutter_test/flutter_test.dart';
import 'package:roombook/domain/board.dart';
import 'package:roombook/domain/booking.dart';
import 'package:roombook/domain/calendar_date.dart';

CalendarDate d(int day) => CalendarDate(2027, 1, day);

Booking stay(
  String id,
  String roomId,
  int inDay,
  int outDay, {
  BookingStatus status = BookingStatus.confirmed,
  int rate = 100000,
}) => Booking(
  id: id,
  roomId: roomId,
  guestName: 'Guest $id',
  checkIn: d(inDay),
  checkOut: d(outDay),
  ratePerNightMinor: rate,
  status: status,
  createdAt: DateTime(2027, 1, 1),
);

Board boardWith(List<Booking> bookings) => Board(
  rooms: const [
    Room(id: 'r1', name: 'Room 1'),
    Room(id: 'r2', name: 'Room 2'),
  ],
  bookings: bookings,
);

void main() {
  group('overlap — the core double-booking rule (trap 1)', () {
    // One guest 10 -> 12 (nights of the 10th and 11th).
    final existing = stay('a', 'r1', 10, 12);
    final board = boardWith([existing]);

    test('a stay starting the day the other ends does NOT clash', () {
      // Check-out night is free: new guest may check in on the 12th.
      expect(board.isAvailable('r1', d(12), d(14)), isTrue);
    });

    test('a stay ending the day the other starts does NOT clash', () {
      expect(board.isAvailable('r1', d(8), d(10)), isTrue);
    });

    test('an exact same-date stay clashes', () {
      expect(board.isAvailable('r1', d(10), d(12)), isFalse);
    });

    test('a stay overlapping the first night clashes', () {
      expect(board.isAvailable('r1', d(9), d(11)), isFalse);
    });

    test('a stay overlapping the last night clashes', () {
      expect(board.isAvailable('r1', d(11), d(13)), isFalse);
    });

    test('a stay wholly inside the other clashes', () {
      final wide = boardWith([stay('a', 'r1', 10, 20)]);
      expect(wide.isAvailable('r1', d(12), d(14)), isFalse);
    });

    test('a stay wholly containing the other clashes', () {
      expect(board.isAvailable('r1', d(5), d(25)), isFalse);
    });

    test('the same dates in a different room never clash', () {
      expect(board.isAvailable('r2', d(10), d(12)), isTrue);
    });

    test('conflicts lists the actual clashing booking', () {
      final c = board.conflicts('r1', d(11), d(13));
      expect(c, hasLength(1));
      expect(c.single.id, 'a');
    });
  });

  group('cancelled bookings', () {
    test('a cancelled stay frees the room', () {
      final board = boardWith([
        stay('a', 'r1', 10, 12, status: BookingStatus.cancelled),
      ]);
      expect(board.isAvailable('r1', d(10), d(12)), isTrue);
    });
  });

  group('editing a booking (exclude self)', () {
    final board = boardWith([stay('a', 'r1', 10, 12), stay('b', 'r1', 14, 16)]);

    test('a booking does not clash with itself when its dates are checked', () {
      expect(
        board.isAvailable('r1', d(10), d(13), excludeBookingId: 'a'),
        isTrue,
      );
    });

    test('but it still clashes with a different booking', () {
      // Extend 'a' to run into 'b' (14->16).
      expect(
        board.isAvailable('r1', d(10), d(15), excludeBookingId: 'a'),
        isFalse,
      );
    });
  });

  group('look-alike room names (trap 20)', () {
    final board = Board(
      rooms: const [Room(id: 'r1', name: 'Room 1')],
    );

    test('"room1" matches "Room 1"', () {
      expect(board.roomByName('room1')?.id, 'r1');
      expect(board.roomByName('ROOM 1')?.id, 'r1');
      expect(board.roomByName(' Room-1 ')?.id, 'r1');
    });

    test('a genuinely different name does not match', () {
      expect(board.roomByName('Room 2'), isNull);
    });
  });

  group('availability over all rooms (trap 11)', () {
    test('every room appears, free or not', () {
      final board = boardWith([stay('a', 'r1', 10, 12)]);
      final statuses = board.statusFor(d(10), d(12));
      expect(statuses, hasLength(2));
      expect(statuses.firstWhere((s) => s.room.id == 'r1').isFree, isFalse);
      expect(statuses.firstWhere((s) => s.room.id == 'r2').isFree, isTrue);
      expect(board.freeRooms(d(10), d(12)).map((r) => r.id), ['r2']);
    });

    test('no rooms at all yields no free rooms (never a silent all-clear)', () {
      const empty = Board();
      expect(empty.freeRooms(d(10), d(12)), isEmpty);
      expect(empty.statusFor(d(10), d(12)), isEmpty);
    });
  });

  group('booked value', () {
    test('sums active future stays, excludes cancelled and past', () {
      final board = boardWith([
        stay('a', 'r1', 10, 12, rate: 100000), // 2 nights = 2000.00
        stay('b', 'r2', 20, 21, rate: 150000), // 1 night = 1500.00
        stay('c', 'r1', 5, 7, status: BookingStatus.cancelled),
      ]);
      // As of the 10th: 'a' checks out on the 12th (after 10) -> counted;
      // 'b' future -> counted; cancelled -> excluded.
      expect(board.bookedValueFrom(d(10)), 200000 + 150000);
    });
  });

  group('removing a room', () {
    test('refused while an active booking points at it', () {
      final board = boardWith([stay('a', 'r1', 10, 12)]);
      expect(board.roomInUse('r1'), isTrue);
      expect(board.roomInUse('r2'), isFalse);
    });
  });
}
