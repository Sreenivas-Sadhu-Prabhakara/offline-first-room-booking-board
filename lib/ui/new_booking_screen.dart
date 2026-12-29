import 'package:flutter/material.dart';

import '../domain/booking.dart';
import '../domain/booking_draft.dart';
import '../domain/calendar_date.dart';
import '../domain/money.dart';
import 'app_scope.dart';
import 'widgets.dart';

/// The form for a new booking, or editing an existing one. The clash check
/// runs on save, against every other booking, and blocks a double-booking with
/// the clashing stay named.
class NewBookingScreen extends StatefulWidget {
  const NewBookingScreen({
    this.initialCheckIn,
    this.initialCheckOut,
    this.editBookingId,
    super.key,
  });

  final CalendarDate? initialCheckIn;
  final CalendarDate? initialCheckOut;
  final String? editBookingId;

  bool get isEdit => editBookingId != null;

  @override
  State<NewBookingScreen> createState() => _NewBookingScreenState();
}

class _NewBookingScreenState extends State<NewBookingScreen> {
  String? _roomId;
  final _guest = TextEditingController();
  final _phone = TextEditingController();
  final _rate = TextEditingController();
  final _note = TextEditingController();
  late CalendarDate _checkIn;
  late CalendarDate _checkOut;

  int? _rateMinor;
  MoneyParseError? _rateError;

  @override
  void initState() {
    super.initState();
    final store = BoardScope.read(context);
    final board = store.board;
    final today = CalendarDate.from(DateTime.now());

    final edit = widget.editBookingId == null
        ? null
        : board.bookingById(widget.editBookingId!);
    if (edit != null) {
      _roomId = edit.roomId;
      _guest.text = edit.guestName;
      _phone.text = edit.guestPhone;
      _checkIn = edit.checkIn;
      _checkOut = edit.checkOut;
      _note.text = edit.note;
      _rateMinor = edit.ratePerNightMinor;
      // Pre-fill the rate field through the same form the parser reads back,
      // so it can be saved again unchanged (trap 25 round-trip).
      _rate.text = minorToInputString(edit.ratePerNightMinor);
    } else {
      _roomId = board.rooms.length == 1 ? board.rooms.single.id : null;
      _checkIn = widget.initialCheckIn ?? today;
      _checkOut =
          widget.initialCheckOut ?? (widget.initialCheckIn ?? today).addDays(1);
      if (!_checkIn.isBefore(_checkOut)) _checkOut = _checkIn.addDays(1);
    }
  }

  @override
  void dispose() {
    _guest.dispose();
    _phone.dispose();
    _rate.dispose();
    _note.dispose();
    super.dispose();
  }

  void _onRateChanged(String raw) {
    setState(() {
      if (raw.trim().isEmpty) {
        _rateMinor = null;
        _rateError = null;
        return;
      }
      final parsed = parseMoney(raw);
      if (parsed.ok) {
        _rateMinor = parsed.minor;
        _rateError = null;
      } else {
        _rateMinor = null;
        _rateError = parsed.error;
      }
    });
  }

  BookingDraft _draft() => BookingDraft(
    roomId: _roomId,
    guestName: _guest.text,
    guestPhone: _phone.text,
    checkIn: _checkIn,
    checkOut: _checkOut,
    rateMinor: _rateMinor,
    note: _note.text,
  );

  Future<void> _save() async {
    final store = BoardScope.read(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final result = widget.isEdit
        ? await store.updateBooking(widget.editBookingId!, _draft())
        : await store.addBooking(_draft());

    if (!mounted) return;

    if (result.ok) {
      navigator.pop(result.booking);
      messenger.showSnackBar(
        SnackBar(
          content: Text(widget.isEdit ? 'Booking updated' : 'Booking saved'),
        ),
      );
      return;
    }
    if (result.clashes.isNotEmpty) {
      await _showClash(result.clashes);
      return;
    }
    if (result.blocked != null) {
      messenger.showSnackBar(SnackBar(content: Text(result.blocked!)));
      return;
    }
    // Incomplete: reveal the field problems inline.
    setState(() {});
  }

  Future<void> _showClash(List<Booking> clashes) async {
    final board = BoardScope.read(context).board;
    final roomName = board.roomById(_roomId ?? '')?.name ?? 'This room';
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Room is not free'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$roomName is already booked across these dates. '
              'Change the dates or the room:',
              style: const TextStyle(height: 1.3),
            ),
            const SizedBox(height: 12),
            ...clashes.map(
              (b) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '• ${clashLine(b)}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Change the dates'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = BoardScope.of(context);
    final board = store.board;
    final theme = Theme.of(context);
    final draft = _draft();
    final problems = draft.problems();
    final total = draft.totalMinor;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEdit ? 'Edit booking' : 'New booking'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Room
          DropdownButtonFormField<String>(
            initialValue: _roomId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Room'),
            items: [
              for (final r in board.rooms)
                DropdownMenuItem<String>(value: r.id, child: Text(r.name)),
            ],
            onChanged: (v) => setState(() => _roomId = v),
          ),
          const SizedBox(height: 16),

          TextField(
            controller: _guest,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Guest name'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),

          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Guest phone (optional)',
            ),
          ),
          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: DateField(
                  label: 'Check-in',
                  value: _checkIn,
                  onChanged: (d) => setState(() {
                    _checkIn = d;
                    if (!_checkIn.isBefore(_checkOut)) {
                      _checkOut = _checkIn.addDays(1);
                    }
                  }),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DateField(
                  label: 'Check-out',
                  value: _checkOut,
                  firstDate: _checkIn.addDays(1),
                  onChanged: (d) => setState(() {
                    _checkOut = d.isAfter(_checkIn) ? d : _checkIn.addDays(1);
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          TextField(
            controller: _rate,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Rate per night (${board.currency.symbol})',
              errorText: _rateError == null
                  ? null
                  : moneyErrorText(_rateError!, _rate.text.trim()),
            ),
            onChanged: _onRateChanged,
          ),
          const SizedBox(height: 16),

          TextField(
            controller: _note,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Note (optional)'),
          ),
          const SizedBox(height: 20),

          // Live quote
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Quote', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                if (total == null)
                  Text(
                    'Pick the dates and a rate to see the total.',
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                  )
                else
                  Text(
                    '${draft.nights} ${draft.nights == 1 ? 'night' : 'nights'} '
                    '× ${formatMoney(_rateMinor!, board.currency)} = '
                    '${formatMoney(total, board.currency)}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          FilledButton(
            onPressed: _save,
            child: Text(widget.isEdit ? 'Save changes' : 'Save booking'),
          ),
          if (problems.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...problems.map(
              (p) => Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 18,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        draftProblemText(p),
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
