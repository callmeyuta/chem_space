import 'package:web/web.dart' as web;

const _key = 'chemspace.language';

String? loadSavedLanguage() {
  try {
    return web.window.localStorage.getItem(_key);
  } catch (_) {
    return null; // storage blocked (private mode, school browser policy)
  }
}

void saveLanguage(String code) {
  try {
    web.window.localStorage.setItem(_key, code);
  } catch (_) {}
}
