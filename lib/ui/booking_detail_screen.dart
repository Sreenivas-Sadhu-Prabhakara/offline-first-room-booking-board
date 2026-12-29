import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../data/board_store.dart';
import '../domain/booking.dart';
import '../domain/money.dart';
import '../domain/quote.dart';
import 'app_scope.dart';
import 'new_booking_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// One booking: its quote, a share button, and edit / cancel.
class BookingDetailScreen extends StatelessWidget {
  const BookingDetailScreen({required this.bookingId, super.key});

  final String bookingId;

  @override
  Widget build(BuildContext context) {
    final store = BoardScope.of(context);
    final board = store.board;
    final booking = board.bookingById(bookingId);

    if (booking == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Booking')),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: Text('This booking is gone.'),
        ),
      );
    }

    final room = board.roomById(booking.roomId);
    final theme = Theme.of(context);
    final cancelled = !booking.isActive;
    final quote = room == null
        ? null
        : quoteMessage(
            booking,
            room,
            board.currency,
            propertyName: board.propertyName,
          );

    return Scaffold(
      appBar: AppBar(title: Text(booking.guestName)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (cancelled)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: NoticeBanner(
                tone: NoticeTone.warning,
                icon: Icons.cancel_outlined,
                text:
                    'This booking is cancelled. The room is free for these '
                    'dates again.',
              ),
            ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _row(context, 'Room', room?.name ?? '(room gone)'),
                _row(context, 'Check-in', booking.checkIn.pretty()),
                _row(context, 'Check-out', booking.checkOut.pretty()),
                _row(
                  context,
                  'Nights',
                  '${booking.nights} ${booking.nights == 1 ? 'night' : 'nights'}',
                ),
                _row(
                  context,
                  'Rate',
                  '${formatMoney(booking.ratePerNightMinor, board.currency)} / night',
                ),
                if (booking.guestPhone.isNotEmpty)
                  _row(context, 'Phone', booking.guestPhone),
                if (booking.note.isNotEmpty)
                  _row(context, 'Note', booking.note),
                const Divider(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Text('Total', style: theme.textTheme.titleMedium),
                    ),
                    Text(
                      formatMoney(booking.totalMinor, board.currency),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          if (!cancelled && quote != null) ...[
            FilledButton.icon(
              onPressed: () => _share(context, quote),
              icon: const Icon(Icons.ios_share),
              label: const Text('Share quote'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => _copy(context, quote),
              icon: const Icon(Icons.copy_outlined),
              label: const Text('Copy quote'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => NewBookingScreen(editBookingId: booking.id),
                ),
              ),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit booking'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => _cancel(context, store, booking),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.stateInk(false, theme.colorScheme),
              ),
              icon: const Icon(Icons.cancel_outlined),
              label: const Text('Cancel booking'),
            ),
          ],
          if (cancelled)
            OutlinedButton.icon(
              onPressed: () => _reinstate(context, store, booking),
              icon: const Icon(Icons.undo),
              label: const Text('Reinstate booking'),
            ),

          const SizedBox(height: 20),
          Text(
            'This app never sends a message itself. Share hands the quote to '
            'your own WhatsApp, SMS or email, under your own name.',
            style: TextStyle(
              fontSize: 14,
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, String label, String value) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      // Stacked label over value, so a long value never collides with the
      // label on a phone (trap 19).
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 17)),
        ],
      ),
    );
  }

  Future<void> _share(BuildContext context, String text) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, subject: 'Your quote'),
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

  Future<void> _copy(BuildContext context, String text) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    await Clipboard.setData(ClipboardData(text: text));
    messenger?.showSnackBar(
      const SnackBar(content: Text('Copied. Paste it in your chat app.')),
    );
  }

  Future<void> _cancel(
    BuildContext context,
    BoardStore store,
    Booking booking,
  ) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel this booking?'),
        content: Text(
          'The room will be free for ${booking.checkIn.pretty()} to '
          '${booking.checkOut.pretty()} again. The cancelled booking stays '
          'on your record and in the export.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Cancel booking'),
          ),
        ],
      ),
    );
    if (yes == true) await store.cancelBooking(booking.id);
  }

  Future<void> _reinstate(
    BuildContext context,
    BoardStore store,
    Booking booking,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final free = store.board.isAvailable(
      booking.roomId,
      booking.checkIn,
      booking.checkOut,
      excludeBookingId: booking.id,
    );
    if (!free) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Cannot reinstate: the room is now booked for those dates.',
          ),
        ),
      );
      return;
    }
    await store.reinstateBooking(booking.id);
  }
}
