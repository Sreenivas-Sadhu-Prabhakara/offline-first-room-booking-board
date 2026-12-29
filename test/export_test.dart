import 'package:flutter_test/flutter_test.dart';
import 'package:roombook/domain/board.dart';
import 'package:roombook/domain/booking.dart';
import 'package:roombook/domain/calendar_date.dart';
import 'package:roombook/domain/export.dart';

void main() {
  test('csvEscape quotes fields with commas or quotes', () {
    expect(csvEscape('plain'), 'plain');
    expect(csvEscape('Rao, Asha'), '"Rao, Asha"');
    expect(csvEscape('she said "hi"'), '"she said ""hi"""');
  });

  test('exportCsv lists every booking, including cancelled, with totals', () {
    final board = Board(
      rooms: const [Room(id: 'r1', name: 'Garden Room')],
      bookings: [
        Booking(
          id: 'b1',
          roomId: 'r1',
          guestName: 'Asha, Rao',
          checkIn: const CalendarDate(2027, 1, 10),
          checkOut: const CalendarDate(2027, 1, 13),
          ratePerNightMinor: 180000,
          createdAt: DateTime(2027, 1, 1),
        ),
        Booking(
          id: 'b2',
          roomId: 'r1',
          guestName: 'Lito',
          checkIn: const CalendarDate(2027, 1, 20),
          checkOut: const CalendarDate(2027, 1, 21),
          ratePerNightMinor: 150000,
          status: BookingStatus.cancelled,
          createdAt: DateTime(2027, 1, 2),
        ),
      ],
    );
    final csv = exportCsv(board);
    final lines = csv.trim().split('\n');
    expect(lines.first, contains('rate_per_night_inr'));
    // Asha's row: 3 nights x 1800.00 = 5400.00, name quoted for its comma.
    expect(lines[1], contains('"Asha, Rao"'));
    expect(lines[1], contains('1800.00'));
    expect(lines[1], contains('5400.00'));
    expect(lines[1], contains('confirmed'));
    // Cancelled row is present and marked.
    expect(lines[2], contains('cancelled'));
  });
}
