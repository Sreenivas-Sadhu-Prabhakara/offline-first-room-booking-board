import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:roombook/domain/board.dart';
import 'package:roombook/domain/booking.dart';
import 'package:roombook/domain/calendar_date.dart';

String goodJson() => jsonEncode(
  Board(
    rooms: const [Room(id: 'r1', name: 'Garden Room')],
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
  ).toJson(),
);

void main() {
  group('decode — a damaged file never opens as empty (trap 23)', () {
    test('a missing or empty store is a fresh board', () {
      expect(Board.decode(null).isFresh, isTrue);
      expect(Board.decode('').isFresh, isTrue);
      expect(Board.decode('   ').isFresh, isTrue);
    });

    test('a good document round-trips', () {
      final load = Board.decode(goodJson());
      expect(load.isDamaged, isFalse);
      expect(load.board.rooms, hasLength(1));
      expect(load.board.bookings.single.guestName, 'Asha');
    });

    test('truncated JSON is damaged, not empty', () {
      final cut = goodJson().substring(0, goodJson().length - 20);
      final load = Board.decode(cut);
      expect(load.isDamaged, isTrue);
      expect(load.board.rooms, isEmpty); // but flagged, not shown as a board
    });

    test(
      'a booking with a mangled rate is damage, not a silently dropped row',
      () {
        final map = jsonDecode(goodJson()) as Map<String, dynamic>;
        (map['bookings'] as List)[0]['ratePerNightMinor'] = -5;
        expect(Board.decode(jsonEncode(map)).isDamaged, isTrue);
      },
    );

    test('a booking pointing at a vanished room is damage', () {
      final map = jsonDecode(goodJson()) as Map<String, dynamic>;
      (map['bookings'] as List)[0]['roomId'] = 'ghost';
      expect(Board.decode(jsonEncode(map)).isDamaged, isTrue);
    });

    test('an unknown version is damage', () {
      final map = jsonDecode(goodJson()) as Map<String, dynamic>;
      map['version'] = 2;
      expect(Board.decode(jsonEncode(map)).isDamaged, isTrue);
    });
  });
}
