import 'package:flutter/material.dart';

import '../domain/booking.dart';
import '../domain/booking_draft.dart';
import '../domain/calendar_date.dart';
import '../domain/money.dart';

/// A padded surface card used across the screens.
class AppCard extends StatelessWidget {
  const AppCard({required this.child, this.padding, super.key});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }
}

/// A coloured notice (error, warning or info). Text uses onSurface, never the
/// tint colour, so it stays legible on the band (trap 18).
class NoticeBanner extends StatelessWidget {
  const NoticeBanner({
    required this.text,
    this.icon = Icons.info_outline,
    this.tone = NoticeTone.info,
    this.action,
    super.key,
  });

  final String text;
  final IconData icon;
  final NoticeTone tone;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final Color bg;
    final Color fg;
    switch (tone) {
      case NoticeTone.error:
        bg = scheme.errorContainer;
        fg = scheme.onErrorContainer;
      case NoticeTone.warning:
        bg = scheme.tertiaryContainer;
        fg = scheme.onTertiaryContainer;
      case NoticeTone.info:
        bg = scheme.secondaryContainer;
        fg = scheme.onSecondaryContainer;
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: fg),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(color: fg, fontSize: 16, height: 1.3),
                ),
              ),
            ],
          ),
          if (action != null) ...[const SizedBox(height: 8), action!],
        ],
      ),
    );
  }
}

enum NoticeTone { error, warning, info }

/// A labelled button that shows a chosen date and opens the system date picker.
class DateField extends StatelessWidget {
  const DateField({
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstDate,
    super.key,
  });

  final String label;
  final CalendarDate value;
  final ValueChanged<CalendarDate> onChanged;
  final CalendarDate? firstDate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 15, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: () async {
            final first = firstDate ?? const CalendarDate(2000, 1, 1);
            final initial = value.isBefore(first) ? first : value;
            final picked = await showDatePicker(
              context: context,
              initialDate: DateTime(initial.year, initial.month, initial.day),
              firstDate: DateTime(first.year, first.month, first.day),
              lastDate: DateTime(value.year + 5, 12, 31),
            );
            if (picked != null) onChanged(CalendarDate.from(picked));
          },
          icon: const Icon(Icons.calendar_today_outlined),
          label: Align(
            alignment: Alignment.centerLeft,
            child: Text(value.pretty()),
          ),
          style: OutlinedButton.styleFrom(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 14),
          ),
        ),
      ],
    );
  }
}

/// A plain-English reason a draft cannot be saved.
String draftProblemText(DraftProblem p) {
  switch (p) {
    case DraftProblem.roomMissing:
      return 'Choose a room.';
    case DraftProblem.guestMissing:
      return 'Add the guest’s name.';
    case DraftProblem.checkInMissing:
      return 'Pick a check-in date.';
    case DraftProblem.checkOutMissing:
      return 'Pick a check-out date.';
    case DraftProblem.checkOutNotAfterCheckIn:
      return 'Check-out must be at least one night after check-in.';
    case DraftProblem.rateMissing:
      return 'Enter a rate per night.';
  }
}

/// A plain-English reason a typed amount was refused — naming what was typed,
/// as trap 25 requires.
String moneyErrorText(MoneyParseError e, String typed) {
  switch (e) {
    case MoneyParseError.empty:
      return 'Enter a rate per night.';
    case MoneyParseError.notANumber:
      return '“$typed” is not a number. Write it like 1500 or 1,500.';
    case MoneyParseError.badGrouping:
      return '“$typed” has misplaced commas. Write it like 1,500 or 1,00,000.';
    case MoneyParseError.tooManyDecimals:
      return '“$typed” has too many decimals. Use at most two, like 1500.50.';
    case MoneyParseError.tooLarge:
      return '“$typed” is too large for a nightly rate.';
  }
}

/// A one-line description of a clashing booking, for the "room not free"
/// message (trap 20: the look-alike is shown right beside the result).
String clashLine(Booking b) =>
    '${b.guestName}: ${b.checkIn.pretty()} → ${b.checkOut.pretty()}';
