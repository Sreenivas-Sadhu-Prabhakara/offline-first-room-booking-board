import 'package:flutter/widgets.dart';

import '../data/board_store.dart';

/// Hands the board down the widget tree and rebuilds the screens above it when
/// it changes.
///
/// One small [InheritedNotifier] instead of a state-management package: the
/// app has exactly one piece of shared state.
class BoardScope extends InheritedNotifier<BoardStore> {
  const BoardScope({
    required BoardStore super.notifier,
    required super.child,
    super.key,
  });

  static BoardStore of(BuildContext context) {
    final store = context
        .dependOnInheritedWidgetOfExactType<BoardScope>()
        ?.notifier;
    assert(store != null, 'No BoardScope above this widget');
    return store!;
  }

  static BoardStore read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<BoardScope>();
    assert(scope?.notifier != null, 'No BoardScope above this widget');
    return scope!.notifier!;
  }
}
