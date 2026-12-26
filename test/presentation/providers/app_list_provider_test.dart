import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/presentation/providers/app_list_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.example.notification_keeper/notifications');
  late List<Map<Object?, Object?>> switches;
  late bool saves;

  Map<String, Object?> app(String packageName, String name, {bool monitored = false, int count = 0}) => {
        'packageName': packageName,
        'appName': name,
        'isMonitored': monitored,
        'notificationCount': count,
      };

  setUp(() {
    switches = [];
    saves = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'getMonitoredApps':
          return [
            app('com.whatsapp', 'WhatsApp', monitored: true, count: 5),
            app('com.sarj', 'Şarj'),
            app('com.isik', 'IŞIK'),
            app('com.zil', 'Zil'),
          ];
        case 'setAppsMonitored':
          switches.add(call.arguments as Map<Object?, Object?>);
          return saves;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  Future<AppListProvider> loaded() async {
    final provider = AppListProvider();
    await provider.fetchApps();
    return provider;
  }

  test('switching every app on is one call, not one per app', () async {
    final provider = await loaded();
    await provider.setAllMonitored(true);

    expect(switches, hasLength(1));
    expect(switches.single['packages'], unorderedEquals(['com.whatsapp', 'com.sarj', 'com.isik', 'com.zil']));
    expect(switches.single['isMonitored'], isTrue);
    expect(provider.monitoredCount, 4);
  });

  test('a change that could not be saved is taken back, and nothing else', () async {
    final provider = await loaded();
    saves = false;
    await provider.setAllMonitored(true);

    // WhatsApp was on before, so it stays on.
    expect(provider.allApps.where((a) => a.isMonitored).map((a) => a.packageName), ['com.whatsapp']);
  });

  test('one switch changes one app', () async {
    final provider = await loaded();
    await provider.toggleApp('com.sarj', true);

    expect(switches, [
      {'packages': ['com.sarj'], 'isMonitored': true},
    ]);
    expect(provider.monitoredCount, 2);
  });

  test('an app switched off stays where it is until the list is opened again', () async {
    final provider = await loaded();
    await provider.toggleApp('com.zil', true);
    await provider.toggleApp('com.whatsapp', false);
    expect(provider.apps.map((a) => a.appName), ['WhatsApp', 'IŞIK', 'Şarj', 'Zil']);
    expect(provider.apps.first.isMonitored, isFalse);

    provider.arrange({'com.whatsapp': 5});
    expect(provider.apps.map((a) => a.appName), ['Zil', 'IŞIK', 'Şarj', 'WhatsApp']);
  });

  test('also among only the kept apps, where it no longer belongs', () async {
    final provider = await loaded();
    provider.setViewMode('monitored');
    await provider.toggleApp('com.whatsapp', false);
    expect(provider.apps.map((a) => a.appName), ['WhatsApp']);
    expect(provider.monitoredCount, 0);

    provider.setViewMode('monitored');
    expect(provider.apps, isEmpty);
  });

  test('the busiest kept app comes first, by what the archive holds now', () async {
    final provider = await loaded();
    await provider.setAllMonitored(true);
    provider.arrange({'com.whatsapp': 5, 'com.zil': 9, 'com.sarj': 5});
    expect(provider.apps.map((a) => a.appName), ['Zil', 'Şarj', 'WhatsApp', 'IŞIK']);

    // Read from the phone again, the apps bring their own numbers.
    await provider.fetchApps();
    expect(provider.apps.first.appName, 'WhatsApp');
  });

  test('search and order read Turkish letters like their plain ones', () async {
    final provider = await loaded();
    // Kept apps first, then the alphabet: Ş belongs with S, not after Z.
    expect(provider.apps.map((a) => a.appName), ['WhatsApp', 'IŞIK', 'Şarj', 'Zil']);

    provider.search('sarj');
    expect(provider.apps.map((a) => a.appName), ['Şarj']);
    provider.search('ışık');
    expect(provider.apps.map((a) => a.appName), ['IŞIK']);
  });
}
