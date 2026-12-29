/// Manual export of the board.
///
/// There is no cloud backup in this app, so this is the backup: the owner taps
/// export and gets every booking as text they can keep or hand to an
/// accountant. Producing the text is pure; handing it to the share sheet is
/// the UI's job.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'board.dart';
import 'money.dart';

/// Quotes a CSV field when it contains a comma, a quote or a line break, and
/// doubles any embedded quotes, per RFC 4180.
String csvEscape(String field) {
  final needsQuotes =
      field.contains(',') ||
      field.contains('"') ||
      field.contains('\n') ||
      field.contains('\r');
  if (!needsQuotes) return field;
  return '"${field.replaceAll('"', '""')}"';
}

/// Every booking as CSV, earliest check-in first. Amounts are plain decimals
/// with no symbol so a spreadsheet reads them as numbers; the currency is
/// named in the header row. Cancelled bookings are included with their status,
/// so the file is a full record, not a silently filtered one.
String exportCsv(Board board) {
  final code = board.currency.code.toLowerCase();
  final rows = <String>[
    'room,guest,check_in,check_out,nights,status,'
        'rate_per_night_$code,total_$code',
  ];
  final sorted = board.bookings.toList()
    ..sort((a, b) {
      final byDate = a.checkIn.compareTo(b.checkIn);
      return byDate != 0 ? byDate : a.createdAt.compareTo(b.createdAt);
    });
  for (final b in sorted) {
    final room = board.roomById(b.roomId)?.name ?? b.roomId;
    rows.add(
      <String>[
        csvEscape(room),
        csvEscape(b.guestName),
        b.checkIn.iso,
        b.checkOut.iso,
        '${b.nights}',
        b.status.code,
        minorToDecimalString(b.ratePerNightMinor),
        minorToDecimalString(b.totalMinor),
      ].join(','),
    );
  }
  return '${rows.join('\n')}\n';
}
