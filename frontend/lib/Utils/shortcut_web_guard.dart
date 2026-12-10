import 'shortcut_web_guard_stub.dart'
    if (dart.library.html) 'shortcut_web_guard_web.dart';

void enableShortcutWebGuard(Iterable<String> keys) {
  enableShortcutWebGuardImpl(keys);
}

void disableShortcutWebGuard(Iterable<String> keys) {
  disableShortcutWebGuardImpl(keys);
}
