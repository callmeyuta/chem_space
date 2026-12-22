import 'package:web/web.dart' as web;

import 'practice_store.dart';

const _key = 'chemspace.practice';

/// Saves practice progress in this browser's localStorage. Storage can be blocked
/// (private mode, school browser policy): then nothing is kept, as before.
class _BrowserPracticeSaver implements PracticeSaver {
  @override
  String? load() {
    try {
      return web.window.localStorage.getItem(_key);
    } catch (_) {
      return null;
    }
  }

  @override
  void save(String data) {
    try {
      web.window.localStorage.setItem(_key, data);
    } catch (_) {}
  }

  @override
  void clear() {
    try {
      web.window.localStorage.removeItem(_key);
    } catch (_) {}
  }
}

PracticeSaver? browserPracticeSaver() => _BrowserPracticeSaver();
