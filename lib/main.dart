import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/board_repository.dart';
import 'data/board_store.dart';
import 'ui/app_scope.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // If the phone will not give the app storage, the board still opens and
  // still prevents clashes for this session — it just cannot be kept, and the
  // home screen says so, rather than the app refusing to start.
  BoardRepository repository;
  try {
    repository = BoardRepository(await SharedPreferences.getInstance());
  } on Exception {
    repository = BoardRepository.unavailable();
  }

  runApp(RoomBookApp(store: BoardStore(repository)));
}

class RoomBookApp extends StatefulWidget {
  const RoomBookApp({required this.store, super.key});

  final BoardStore store;

  @override
  State<RoomBookApp> createState() => _RoomBookAppState();
}

class _RoomBookAppState extends State<RoomBookApp> {
  @override
  void dispose() {
    widget.store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BoardScope(
      notifier: widget.store,
      child: MaterialApp(
        title: 'Room Board',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: const HomeScreen(),
      ),
    );
  }
}
