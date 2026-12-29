import 'package:shared_preferences/shared_preferences.dart';

import '../domain/board.dart';

/// Reads and writes the whole board to the phone's own storage.
///
/// One JSON document under one key. A small property's board is a few hundred
/// bookings at most, so there is nothing to gain from a database engine.
///
/// There is no server and no sync. Nothing in this class opens a socket.
class BoardRepository {
  BoardRepository(SharedPreferences prefs) : _prefs = prefs;

  /// For a phone that would not hand over storage at all. The board still runs
  /// and still prevents clashes; it just cannot be kept, and the app says so.
  BoardRepository.unavailable() : _prefs = null;

  /// The storage key. Versioned, so a future format change can migrate.
  static const String storageKey = 'roombook.board.v1';

  final SharedPreferences? _prefs;

  /// Whether this phone gave the app somewhere to keep the board.
  bool get isPersistent => _prefs != null;

  /// Opens the stored board, keeping the distinction between a never-used
  /// store (a fresh board) and a present-but-unreadable one. A damaged store
  /// is **not** opened as an empty board: an empty board reads as "every room
  /// free", which is the worst way this tool could mislead (trap 23).
  BoardLoad load() => Board.decode(_prefs?.getString(storageKey));

  /// Writes the board. Returns false if the platform refused to store it.
  Future<bool> save(Board board) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    return prefs.setString(storageKey, board.encode());
  }

  /// Forgets everything. Used by "delete all data" in settings.
  Future<bool> clear() async => await _prefs?.remove(storageKey) ?? true;
}
