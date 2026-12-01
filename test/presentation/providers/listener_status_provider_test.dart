import 'package:flutter_test/flutter_test.dart';
import 'package:app/data/repositories/notification_repository.dart';
import 'package:app/presentation/providers/listener_status_provider.dart';

/// Android, scripted: [states] is what each read returns (the last one
/// repeats), and every rebind request is counted.
class FakeAndroid extends NotificationRepository {
  FakeAndroid(this.states);

  final List<ListenerState> states;
  int reads = 0;
  int rebinds = 0;

  @override
  Future<ListenerState> getListenerState() async {
    final state = states[reads < states.length ? reads : states.length - 1];
    reads++;
    return state;
  }

  @override
  Future<bool> requestListenerRebind() async {
    rebinds++;
    return true;
  }
}

const delivering = ListenerState(enabled: true, connected: true);
const dropped = ListenerState(enabled: true, connected: false);
const accessOff = ListenerState(enabled: false, connected: false);

void main() {
  ListenerStatusProvider provider(FakeAndroid android) =>
      ListenerStatusProvider(repository: android, settle: Duration.zero);

  test('nothing to do while Android is delivering', () async {
    final android = FakeAndroid([delivering]);
    final status = provider(android);

    await status.check();

    expect(status.needsAttention, false);
    expect(android.rebinds, 0);
  });

  test('a dropped listener is bound again, and no warning shows when that works', () async {
    final android = FakeAndroid([dropped, delivering]);
    final status = provider(android);

    await status.check();

    expect(android.rebinds, 1);
    expect(status.needsAttention, false);
  });

  test('when binding again does not help, the app says so', () async {
    final android = FakeAndroid([dropped]);
    final status = provider(android);
    var notified = 0;
    status.addListener(() => notified++);

    await status.check();

    expect(android.rebinds, 1);
    expect(status.needsAttention, true);
    expect(notified, 1);
  });

  test('with access switched off it stays out of the way (the access screen handles that)', () async {
    final android = FakeAndroid([accessOff]);
    final status = provider(android);

    await status.check();

    expect(android.rebinds, 0);
    expect(status.needsAttention, false);
  });

  test('Android binding the listener later clears the warning at once', () async {
    final android = FakeAndroid([dropped]);
    final status = provider(android);
    await status.check();
    expect(status.needsAttention, true);

    android.states
      ..clear()
      ..add(delivering);
    await status.refresh();

    expect(status.needsAttention, false);
  });

  test('a drop while the app is open is bound again before anything is shown', () async {
    // The event's read and check's own read both see the drop; then Android binds.
    final android = FakeAndroid([dropped, dropped, delivering]);
    final status = provider(android);

    await status.refresh();

    expect(android.rebinds, 1);
    expect(status.needsAttention, false);
  });
}
