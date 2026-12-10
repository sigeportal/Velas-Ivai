import 'dart:async';
import 'dart:html' as html;

final Map<String, int> _guardedKeys = <String, int>{};
StreamSubscription<html.KeyboardEvent>? _keyDownSubscription;
StreamSubscription<html.KeyboardEvent>? _keyUpSubscription;

void enableShortcutWebGuardImpl(Iterable<String> keys) {
  for (final key in keys) {
    final normalized = key.trim().toUpperCase();
    if (normalized.isEmpty) continue;
    _guardedKeys.update(normalized, (value) => value + 1, ifAbsent: () => 1);
  }

  _keyDownSubscription ??= html.window.onKeyDown.listen(_handleKeyboardEvent);
  _keyUpSubscription ??= html.window.onKeyUp.listen(_handleKeyboardEvent);
}

void disableShortcutWebGuardImpl(Iterable<String> keys) {
  for (final key in keys) {
    final normalized = key.trim().toUpperCase();
    if (normalized.isEmpty) continue;

    final currentCount = _guardedKeys[normalized];
    if (currentCount == null) continue;

    if (currentCount <= 1) {
      _guardedKeys.remove(normalized);
    } else {
      _guardedKeys[normalized] = currentCount - 1;
    }
  }

  if (_guardedKeys.isEmpty) {
    _keyDownSubscription?.cancel();
    _keyUpSubscription?.cancel();
    _keyDownSubscription = null;
    _keyUpSubscription = null;
  }
}

void _handleKeyboardEvent(html.KeyboardEvent event) {
  final key = event.key?.trim().toUpperCase();
  if (key == null || !_guardedKeys.containsKey(key)) {
    return;
  }

  event.preventDefault();
  event.stopPropagation();
}
