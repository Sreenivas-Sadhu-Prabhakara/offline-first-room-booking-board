import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roombook/data/board_repository.dart';
import 'package:roombook/data/board_store.dart';
import 'package:roombook/domain/booking_draft.dart';
import 'package:roombook/main.dart';

/// Runs the real widget tree over a board held in memory, at a small phone
/// size and again at a larger text scale, so the smoke test catches an
/// overflow (trap 19) and proves the one rule that cannot be unit-tested: a
/// clashing booking is blocked in the real UI.
Future<BoardStore> pumpApp(
  WidgetTester tester, {
  BoardStore? store,
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final s = store ?? BoardStore(BoardRepository.unavailable());
  await tester.pumpWidget(RoomBookApp(store: s));
  await tester.pumpAndSettle();
  return s;
}

/// Scrolls the primary list until [f] is on screen, then taps it. The home and
/// form screens are taller than a phone, and a lazy [ListView] does not build
/// an off-screen child, so a plain tap would miss (trap 19 territory).
Future<void> scrollTap(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(
    f,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> scrollEnter(WidgetTester tester, Finder f, String text) async {
  await tester.scrollUntilVisible(
    f,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.enterText(f, text);
  await tester.pumpAndSettle();
}

Future<BoardStore> seeded() async {
  final s = BoardStore(BoardRepository.unavailable());
  final r = s.addRoom('Garden Room');
  s.addRoom('Loft');
  final today = s.today;
  await s.addBooking(
    BookingDraft(
      roomId: r.room!.id,
      guestName: 'Asha Rao',
      checkIn: today,
      checkOut: today.addDays(2),
      rateMinor: 180000,
    ),
  );
  return s;
}

void main() {
  testWidgets('an empty board invites the owner to add rooms', (tester) async {
    await pumpApp(tester);
    expect(find.text('Room board'), findsOneWidget);
    expect(find.textContaining('No rooms yet'), findsWidgets);
    expect(find.text('Add rooms'), findsOneWidget);
  });

  testWidgets('a clashing booking is blocked in the real UI', (tester) async {
    final store = await pumpApp(tester);

    // Add a room through the UI.
    await scrollTap(tester, find.text('Add rooms'));
    await scrollEnter(tester, find.byType(TextField).first, 'Garden Room');
    await scrollTap(tester, find.widgetWithText(FilledButton, 'Add room'));
    expect(store.board.rooms, hasLength(1));
    await tester.pageBack();
    await tester.pumpAndSettle();

    // First booking: guest + rate, dates default to one night.
    await scrollTap(tester, find.text('New booking'));
    await scrollEnter(tester, find.byType(TextField).at(0), 'Asha');
    await scrollEnter(tester, find.byType(TextField).at(2), '1800');
    await scrollTap(tester, find.widgetWithText(FilledButton, 'Save booking'));
    expect(store.board.bookings.where((b) => b.isActive), hasLength(1));
    expect(store.board.bookings.single.totalMinor, 180000);

    // Second booking, same room and dates: must be blocked, not written.
    await scrollTap(tester, find.text('New booking'));
    await scrollEnter(tester, find.byType(TextField).at(0), 'Someone else');
    await scrollEnter(tester, find.byType(TextField).at(2), '1000');
    await scrollTap(tester, find.widgetWithText(FilledButton, 'Save booking'));

    expect(find.text('Room is not free'), findsOneWidget);
    expect(store.board.bookings.where((b) => b.isActive), hasLength(1));
  });

  for (final scale in <double>[1.0, 1.3]) {
    testWidgets('every screen opens at 390px, text scale $scale', (
      tester,
    ) async {
      final store = await seeded();
      await pumpApp(tester, store: store, textScale: scale);

      // Home board renders.
      expect(find.text('Which dates?'), findsOneWidget);

      // Settings, then Rooms from within it.
      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOneWidget);
      await scrollTap(
        tester,
        find.widgetWithText(OutlinedButton, 'Manage rooms'),
      );
      expect(find.text('Rooms'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      // New booking form.
      await scrollTap(tester, find.text('New booking'));
      expect(find.text('Quote'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Booking detail (the upcoming tile), then its edit form.
      await scrollTap(tester, find.text('Asha Rao'));
      expect(find.text('Total'), findsOneWidget);
      await scrollTap(
        tester,
        find.widgetWithText(OutlinedButton, 'Edit booking'),
      );
      expect(find.text('Save changes'), findsOneWidget);
    });
  }
}
