import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../data/board_store.dart';
import '../domain/export.dart';
import '../domain/money.dart';
import 'app_scope.dart';
import 'rooms_screen.dart';

/// Property name, currency, export, privacy, and the plain statement of what
/// the app does not do.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _property = TextEditingController();
  bool _loaded = false;

  @override
  void dispose() {
    _property.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = BoardScope.of(context);
    final board = store.board;
    final theme = Theme.of(context);
    if (!_loaded) {
      _property.text = board.propertyName ?? '';
      _loaded = true;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Property', style: theme.textTheme.titleMedium),
          const SizedBox(height: 10),
          TextField(
            controller: _property,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Property name (used on quotes)',
            ),
            onSubmitted: store.setPropertyName,
            onEditingComplete: () => store.setPropertyName(_property.text),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const RoomsScreen()),
            ),
            icon: const Icon(Icons.meeting_room_outlined),
            label: const Text('Manage rooms'),
          ),
          const SizedBox(height: 24),

          Text('Currency', style: theme.textTheme.titleMedium),
          const SizedBox(height: 10),
          SegmentedButton<Currency>(
            segments: const [
              ButtonSegment(value: Currency.inr, label: Text('₹ INR')),
              ButtonSegment(value: Currency.php, label: Text('₱ PHP')),
            ],
            selected: {board.currency},
            onSelectionChanged: (s) => store.setCurrency(s.first),
          ),
          const SizedBox(height: 8),
          Text(
            'One property, one currency. Changing it only swaps the symbol and '
            'the way digits are grouped — existing rates keep the same number.',
            style: TextStyle(
              fontSize: 14,
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 24),

          Text('Backup', style: theme.textTheme.titleMedium),
          const SizedBox(height: 10),
          const Text(
            'There is no cloud backup and no sync. The board lives on this one '
            'phone. Export it now and then and keep the file somewhere safe.',
            style: TextStyle(fontSize: 16, height: 1.3),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: board.bookings.isEmpty ? null : () => _exportCsv(store),
            icon: const Icon(Icons.table_chart_outlined),
            label: const Text('Export every booking (CSV)'),
          ),
          const SizedBox(height: 24),

          Text('Guest data & privacy', style: theme.textTheme.titleMedium),
          const SizedBox(height: 10),
          const Text(
            'Guest names and phone numbers stay on this phone. The app makes no '
            'network calls, keeps no account and sends nothing anywhere. '
            'Whoever can unlock this phone can read the booking file, so lock '
            'the phone.\n\n'
            'India’s Digital Personal Data Protection Act is not yet in force: '
            'its main duties start in May 2027. Treat this as getting ready for '
            'it, not as meeting a duty that already applies. The Philippines’ '
            'Data Privacy Act already requires you to protect guest data — '
            'keeping it on one offline device helps.',
            style: TextStyle(fontSize: 15, height: 1.35),
          ),
          const SizedBox(height: 24),

          Text('What this app does not do', style: theme.textTheme.titleMedium),
          const SizedBox(height: 10),
          const Text(
            '• It does not sync across phones. Two phones cannot share one '
            'board — there is no server to sync through. Keep the board on one '
            'phone, or each phone keeps its own and they will drift apart.\n\n'
            '• It does not send WhatsApp or SMS. It prepares the message and '
            'hands it to your own apps to send.\n\n'
            '• It is not a tax invoice. For a GST room-tax invoice see the Open '
            'MSME “Hotel Room GST Rate & Tax-Invoice Helper”. For a no-show '
            'deposit policy see the “No-Show Deposit & Policy Collector”.\n\n'
            '• It does not take OTA (Booking.com / Airbnb) calendars. See the '
            'Open MSME “OTA Calendar Sync Guard”.',
            style: TextStyle(fontSize: 15, height: 1.35),
          ),
          const SizedBox(height: 24),

          OutlinedButton.icon(
            onPressed: () => _deleteAll(store),
            style: OutlinedButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
            ),
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text('Delete everything on this phone'),
          ),
          const SizedBox(height: 24),
          Center(
            child: Text(
              'Part of Open MSME',
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _exportCsv(BoardStore store) async {
    final messenger = ScaffoldMessenger.of(context);
    final text = exportCsv(store.board);
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, subject: 'Room bookings (CSV)'),
      );
    } on Exception {
      await Clipboard.setData(ClipboardData(text: text));
      messenger.showSnackBar(
        const SnackBar(content: Text('No share sheet. Copied to clipboard.')),
      );
    }
  }

  Future<void> _deleteAll(BoardStore store) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete everything?'),
        content: const Text(
          'This erases every room and booking on this phone for good. There '
          'is no copy on any server. Export a backup first if you might need '
          'it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete everything'),
          ),
        ],
      ),
    );
    if (yes == true) {
      await store.deleteEverything();
      if (mounted) setState(() => _property.text = '');
    }
  }
}
