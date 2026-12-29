/// A calendar date with no time of day — the only kind of date a booking
/// board deals in.
///
/// A hotel night belongs to a day on the wall calendar, not to a moment in
/// time. Counting nights as a difference of `DateTime`s in milliseconds goes
/// wrong across a daylight-saving change and across time zones (trap 6 / 21).
/// So a date here is just a year, a month and a day, and the number of nights
/// between two dates is an exact difference of whole days.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// A single calendar day.
class CalendarDate implements Comparable<CalendarDate> {
  const CalendarDate(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  /// The calendar day that [at] (a wall-clock `DateTime`) falls on, in its own
  /// zone. Call with `DateTime.now()` at the moment of entry so a board left
  /// open overnight never offers yesterday's date (trap 21).
  factory CalendarDate.from(DateTime at) =>
      CalendarDate(at.year, at.month, at.day);

  /// Reads `YYYY-MM-DD`, returning `null` for anything that is not a real date
  /// in that exact shape. A `2027-02-30` or `2027-13-01` is rejected, not
  /// rolled over into March.
  static CalendarDate? parse(String raw) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(raw.trim());
    if (m == null) return null;
    final y = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final d = int.parse(m.group(3)!);
    if (mo < 1 || mo > 12 || d < 1 || d > 31) return null;
    final date = CalendarDate(y, mo, d);
    // Reject a day that does not exist in that month (e.g. 31 April) by
    // checking the round-trip through the normalising DateTime.
    final probe = DateTime.utc(y, mo, d);
    if (probe.year != y || probe.month != mo || probe.day != d) return null;
    return date;
  }

  /// A count of whole days from a fixed epoch, measured in UTC so that no
  /// daylight-saving shift can make one day count as a fraction of another.
  /// Used only to subtract two dates; the absolute value is meaningless.
  int get _ordinal =>
      DateTime.utc(year, month, day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  /// Nights from this date (a check-in) to [checkOut) — the number of nights a
  /// guest sleeps. `10 Jan -> 13 Jan` is 3 nights. Negative or zero when
  /// [checkOut] is not strictly after this date.
  int nightsUntil(CalendarDate checkOut) => checkOut._ordinal - _ordinal;

  /// This date plus [days] (may be negative).
  CalendarDate addDays(int days) {
    final d = DateTime.utc(year, month, day).add(Duration(days: days));
    return CalendarDate(d.year, d.month, d.day);
  }

  bool isBefore(CalendarDate other) => _ordinal < other._ordinal;
  bool isAfter(CalendarDate other) => _ordinal > other._ordinal;

  /// `YYYY-MM-DD`, the form [parse] reads back.
  String get iso {
    final mo = month.toString().padLeft(2, '0');
    final d = day.toString().padLeft(2, '0');
    return '$year-$mo-$d';
  }

  static const List<String> _months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// `10 Jan`, or `10 Jan 2027` when not in [relativeTo]'s year.
  String pretty({CalendarDate? relativeTo}) {
    final mon = _months[month - 1];
    if (relativeTo != null && relativeTo.year == year) return '$day $mon';
    return '$day $mon $year';
  }

  @override
  int compareTo(CalendarDate other) => _ordinal.compareTo(other._ordinal);

  @override
  bool operator ==(Object other) =>
      other is CalendarDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => iso;
}
