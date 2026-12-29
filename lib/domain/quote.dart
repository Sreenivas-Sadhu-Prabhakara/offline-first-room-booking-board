/// The plain-text messages the owner shares with a guest.
///
/// These are *prepared*, never sent (trap 1): the app builds the text and the
/// owner sends it from their own WhatsApp, SMS or email, under their own name.
/// Producing the text is pure; handing it to the share sheet is the UI's job.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'board.dart';
import 'booking.dart';
import 'calendar_date.dart';
import 'money.dart';

/// A quote message for one booking: room, dates, nights and the total.
String quoteMessage(
  Booking booking,
  Room room,
  Currency currency, {
  String? propertyName,
}) {
  final nights = booking.nights;
  final nightsWord = nights == 1 ? 'night' : 'nights';
  final lines = <String>[
    if (propertyName != null && propertyName.isNotEmpty) propertyName,
    'Quote for ${booking.guestName}',
    '',
    'Room: ${room.name}',
    'Check-in: ${booking.checkIn.pretty()}',
    'Check-out: ${booking.checkOut.pretty()}',
    'Nights: $nights',
    'Rate: ${formatMoney(booking.ratePerNightMinor, currency)} / night',
    'Total: ${formatMoney(booking.totalMinor, currency)} '
        '($nights $nightsWord x ${formatMoney(booking.ratePerNightMinor, currency)})',
    if (booking.note.trim().isNotEmpty) '',
    if (booking.note.trim().isNotEmpty) booking.note.trim(),
  ];
  return '${lines.join('\n')}\n';
}

/// An availability message for a date range: which rooms are free.
///
/// When no room is free it says so in as many words — it never falls silent in
/// a way that could read as "all clear" (trap 11).
String availabilityMessage(Board board, CalendarDate from, CalendarDate to) {
  final nights = from.nightsUntil(to);
  final nightsWord = nights == 1 ? 'night' : 'nights';
  final free = board.freeRooms(from, to);
  final lines = <String>[
    if (board.propertyName != null && board.propertyName!.isNotEmpty)
      board.propertyName!,
    'Availability ${from.pretty()} to ${to.pretty()} '
        '($nights $nightsWord)',
    '',
  ];
  if (board.rooms.isEmpty) {
    lines.add('No rooms have been set up yet.');
  } else if (free.isEmpty) {
    lines.add('Sorry, no rooms are free for those dates.');
  } else {
    lines.add('Free rooms:');
    for (final r in free) {
      lines.add('- ${r.name}');
    }
  }
  return '${lines.join('\n')}\n';
}
