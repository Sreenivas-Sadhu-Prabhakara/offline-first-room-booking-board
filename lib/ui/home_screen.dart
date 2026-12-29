import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../data/board_store.dart';
import '../domain/board.dart';
import '../domain/booking.dart';
import '../domain/calendar_date.dart';
import '../domain/money.dart';
import '../domain/quote.dart';
import 'app_scope.dart';
import 'booking_detail_screen.dart';
import 'new_booking_screen.dart';
import 'rooms_screen.dart';
import 'settings_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// The board: pick a date range, see which rooms are free, add a booking,
/// share availability.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late CalendarDate _from;
  late CalendarDate _to;

  @override
  void initState() {
    super.initState();
    // "Today" taken at the moment the screen opens (trap 21).
    final today = CalendarDate.from(DateTime.now());
    _from = today;
    _to = today.addDays(1);
  }

  void _setFrom(CalendarDate d) {
    setState(() {
      _from = d;
      if (!_from.isBefore(_to)) _to = _from.addDays(1);
    });
  }

  void _setTo(CalendarDate d) {
    setState(() {
      _to = d.isAfter(_from) ? d : _from.addDays(1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = BoardScope.of(context);
    final board = store.board;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          board.propertyName?.isNotEmpty == true
              ? board.propertyName!
              : 'Room board',
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: store.isDamaged
          ? _DamagedBody(store: store)
          : _BoardBody(
              store: store,
              from: _from,
              to: _to,
              onFrom: _setFrom,
              onTo: _setTo,
            ),
    );
  }
}

class _DamagedBody extends StatelessWidget {
  const _DamagedBody({required this.store});

  final BoardStore store;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        NoticeBanner(
          tone: NoticeTone.error,
          icon: Icons.error_outline,
          text:
              'The saved board could not be read (${store.damage}). To avoid '
              'showing rooms as free when they may be booked, nothing is shown '
              'and no change can be made. If you have a backup, restore it. '
              'Otherwise you can start a fresh, empty board — the old bookings '
              'will be gone for good.',
          action: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () async {
              final yes = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Start a fresh board?'),
                  content: const Text(
                    'This throws away the unreadable saved board for good. '
                    'There is no copy on any server.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Keep it'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: const Text('Start fresh'),
                    ),
                  ],
                ),
              );
              if (yes == true) await store.discardDamaged();
            },
            child: const Text('Start a fresh board'),
          ),
        ),
      ],
    );
  }
}

class _BoardBody extends StatelessWidget {
  const _BoardBody({
    required this.store,
    required this.from,
    required this.to,
    required this.onFrom,
    required this.onTo,
  });

  final BoardStore store;
  final CalendarDate from;
  final CalendarDate to;
  final ValueChanged<CalendarDate> onFrom;
  final ValueChanged<CalendarDate> onTo;

  @override
  Widget build(BuildContext context) {
    final board = store.board;
    final theme = Theme.of(context);
    final statuses = board.statusFor(from, to);
    final nights = from.nightsUntil(to);
    final today = CalendarDate.from(DateTime.now());
    final upcoming = board.upcomingFrom(today);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (!store.isPersistent)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: NoticeBanner(
              tone: NoticeTone.warning,
              icon: Icons.save_outlined,
              text:
                  'This phone would not give the app storage, so nothing you '
                  'add here will still be here next time. Clash checking still '
                  'works for this session.',
            ),
          ),
        if (store.saveError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: NoticeBanner(
              tone: NoticeTone.error,
              icon: Icons.save_outlined,
              text:
                  '${store.saveError} The last change may not be saved. Try '
                  'again, or export your board as a backup.',
            ),
          ),

        // --- date range ---
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Which dates?', style: theme.textTheme.titleMedium),
              const SizedBox(height: 12),
              DateField(label: 'Check-in', value: from, onChanged: onFrom),
              const SizedBox(height: 12),
              DateField(
                label: 'Check-out',
                value: to,
                firstDate: from.addDays(1),
                onChanged: onTo,
              ),
              const SizedBox(height: 10),
              Text(
                '$nights ${nights == 1 ? 'night' : 'nights'}. The check-out '
                'morning is free for a new guest.',
                style: TextStyle(
                  fontSize: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // --- rooms for these dates ---
        Text('Rooms for these dates', style: theme.textTheme.titleMedium),
        const SizedBox(height: 10),
        if (board.rooms.isEmpty)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'No rooms yet. Add your rooms first, then you can take '
                  'bookings and the board will keep two guests out of the '
                  'same room.',
                  style: TextStyle(fontSize: 16, height: 1.3),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const RoomsScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.meeting_room_outlined),
                  label: const Text('Add rooms'),
                ),
              ],
            ),
          )
        else
          ...statuses.map((s) => _RoomStatusTile(status: s, board: board)),
        const SizedBox(height: 16),

        // --- actions ---
        FilledButton.icon(
          onPressed: board.rooms.isEmpty
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => NewBookingScreen(
                      initialCheckIn: from,
                      initialCheckOut: to,
                    ),
                  ),
                ),
          icon: const Icon(Icons.add),
          label: const Text('New booking'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: board.rooms.isEmpty
              ? null
              : () => _shareAvailability(context, board, from, to),
          icon: const Icon(Icons.ios_share),
          label: const Text('Share availability'),
        ),
        const SizedBox(height: 24),

        // --- upcoming ---
        Text('Upcoming bookings', style: theme.textTheme.titleMedium),
        const SizedBox(height: 10),
        if (upcoming.isEmpty)
          Text(
            'No upcoming bookings.',
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          )
        else
          ...upcoming.map((b) => _BookingTile(booking: b, board: board)),
      ],
    );
  }

  Future<void> _shareAvailability(
    BuildContext context,
    Board board,
    CalendarDate from,
    CalendarDate to,
  ) async {
    final text = availabilityMessage(board, from, to);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, subject: 'Room availability'),
      );
    } on Exception {
      await Clipboard.setData(ClipboardData(text: text));
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('No share sheet on this phone. Copied instead.'),
        ),
      );
    }
  }
}

class _RoomStatusTile extends StatelessWidget {
  const _RoomStatusTile({required this.status, required this.board});

  final RoomStatus status;
  final Board board;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ink = AppTheme.stateInk(status.isFree, scheme);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    status.room.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  status.isFree ? 'Free' : 'Booked',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
              ],
            ),
            if (!status.isFree)
              // Stacked, never a wide row — nothing is cut on a phone (trap 19).
              ...status.clashes.map(
                (b) => Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    clashLine(b),
                    style: TextStyle(
                      fontSize: 15,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BookingTile extends StatelessWidget {
  const _BookingTile({required this.booking, required this.board});

  final Booking booking;
  final Board board;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final room = board.roomById(booking.roomId)?.name ?? '(room gone)';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => BookingDetailScreen(bookingId: booking.id),
          ),
        ),
        child: AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                booking.guestName,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$room · ${booking.nights} '
                '${booking.nights == 1 ? 'night' : 'nights'}',
              ),
              const SizedBox(height: 2),
              Text(
                '${booking.checkIn.pretty()} → ${booking.checkOut.pretty()}',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 6),
              Text(
                formatMoney(booking.totalMinor, board.currency),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
