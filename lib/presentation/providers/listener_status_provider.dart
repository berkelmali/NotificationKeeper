import 'package:flutter/foundation.dart';
import '../../data/repositories/notification_repository.dart';

/// Whether notifications are actually reaching the app - not just whether
/// notification access is switched on.
///
/// The two can differ: some phones (Xiaomi above all) keep access on but stop
/// delivering when they stop the app in the background. Nothing is kept from
/// then on and, before this, nothing said so. This asks Android to bind the
/// listener again when it is down, and reports when that did not help.
class ListenerStatusProvider extends ChangeNotifier {
  ListenerStatusProvider({NotificationRepository? repository, this.settle = const Duration(seconds: 5)})
      : _repository = repository ?? NotificationRepository();

  final NotificationRepository _repository;

  /// How long Android gets to bind the listener after being asked.
  final Duration settle;

  bool _down = false;
  bool _checking = false;

  /// Access is on, but even after asking Android to bind the listener again
  /// nothing is being delivered.
  bool get needsAttention => _down;

  /// Re-reads the state; when access is on but nothing is delivered, asks
  /// Android to bind the listener again and gives it [settle] to do so.
  Future<void> check() async {
    if (_checking) return;
    _checking = true;
    try {
      var state = await _repository.getListenerState();
      if (state.enabled && !state.connected) {
        await _repository.requestListenerRebind();
        await Future<void>.delayed(settle);
        state = await _repository.getListenerState();
      }
      _set(state.enabled && !state.connected);
    } finally {
      _checking = false;
    }
  }

  /// The listener was bound or dropped while the app is open: a bind clears
  /// the warning at once, a drop goes through [check] (ask, wait, re-read).
  Future<void> refresh() async {
    final state = await _repository.getListenerState();
    if (state.connected || !state.enabled) {
      _set(false);
    } else {
      await check();
    }
  }

  void _set(bool down) {
    if (down == _down) return;
    _down = down;
    notifyListeners();
  }
}
