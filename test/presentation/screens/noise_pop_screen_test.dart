import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/screens/noise_pop_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.example.notification_keeper/notifications');
  late List<MethodCall> calls;

  setUp(() {
    // A tap that lands beside a bubble must fail the test, not just warn: that
    // is how a collapsed arena once slipped through.
    WidgetController.hitTestWarningShouldBeFatal = true;
    calls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  const apps = [
    MapEntry('com.instagram.android', 612),
    MapEntry('com.whatsapp', 200),
    MapEntry('com.google.android.youtube', 40),
  ];

  Future<void> pumpGame(WidgetTester tester, List<MapEntry<String, int>> apps, {bool motion = false}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: !motion),
        child: child!,
      ),
      home: NoisePopScreen(apps: apps, seed: 7),
    ));
    await tester.pump();
  }

  Finder bubble(String packageName) => find.byKey(ValueKey('bubble-$packageName'));

  group('NoisePopScreen.pick', () {
    test('loudest first, silent apps left out, at most eight', () {
      final counts = {for (var i = 1; i <= 10; i++) 'app$i': i * 10, 'silent': 0};
      final picked = NoisePopScreen.pick(counts);
      expect(picked.length, NoisePopScreen.maxBubbles);
      expect(picked.first.key, 'app10');
      expect(picked.map((e) => e.key), isNot(contains('silent')));
      expect(picked.map((e) => e.value), orderedEquals([100, 90, 80, 70, 60, 50, 40, 30]));
    });
  });

  group('NoisePopScreen.radiusFor', () {
    test('the loudest app gets the biggest bubble, quieter ones shrink but stay tappable', () {
      expect(NoisePopScreen.radiusFor(612, 612), 68);
      expect(NoisePopScreen.radiusFor(40, 612), allOf(greaterThan(34), lessThan(NoisePopScreen.radiusFor(200, 612))));
      expect(NoisePopScreen.radiusFor(0, 612), 34);
      expect(NoisePopScreen.radiusFor(5, 0), 34);
    });
  });

  testWidgets('popping every bubble adds up the score and names the loudest app', (tester) async {
    await pumpGame(tester, apps);
    expect(find.text('Tap the bubbles'), findsOneWidget);

    await tester.tap(bubble('com.instagram.android'));
    await tester.pumpAndSettle();
    expect(find.text('612'), findsWidgets);
    expect(find.text('612 popped'), findsOneWidget);
    expect(bubble('com.instagram.android'), findsNothing);

    await tester.tap(bubble('com.whatsapp'));
    await tester.tap(bubble('com.google.android.youtube'));
    await tester.pumpAndSettle();

    expect(find.text('All quiet!'), findsOneWidget);
    expect(find.text('You popped 852 notifications.'), findsOneWidget);
    expect(find.text('Loudest: Instagram (612)'), findsOneWidget);
  });

  testWidgets('"Turn down" opens the loudest app\'s notification settings', (tester) async {
    await pumpGame(tester, apps);
    for (final app in apps) {
      await tester.tap(bubble(app.key));
    }
    await tester.pumpAndSettle();

    await tester.tap(find.text('Turn down Instagram'));
    await tester.pump();
    final call = calls.singleWhere((c) => c.method == 'openAppNotificationSettings');
    expect((call.arguments as Map)['packageName'], 'com.instagram.android');
  });

  testWidgets('play again brings every bubble back', (tester) async {
    await pumpGame(tester, apps);
    for (final app in apps) {
      await tester.tap(bubble(app.key));
    }
    await tester.pumpAndSettle();

    await tester.tap(find.text('Play again'));
    await tester.pumpAndSettle();
    for (final app in apps) {
      expect(bubble(app.key), findsOneWidget);
    }
    expect(find.text('Tap the bubbles'), findsOneWidget);
    expect(find.text('All quiet!'), findsNothing);
  });

  testWidgets('with reduced motion the bubbles sit still in a centred grid', (tester) async {
    await pumpGame(tester, apps);
    final first = tester.getCenter(bubble('com.instagram.android'));
    final second = tester.getCenter(bubble('com.whatsapp'));
    final third = tester.getCenter(bubble('com.google.android.youtube'));

    expect(first.dy, second.dy, reason: 'side by side in the first row');
    expect(third.dx, closeTo((first.dx + second.dx) / 2, 0.5), reason: 'a short last row is centred');
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getCenter(bubble('com.whatsapp')), second, reason: 'nothing drifts');
  });

  testWidgets('with nothing to pop it says so', (tester) async {
    await pumpGame(tester, const []);
    expect(find.textContaining('Nothing to pop yet'), findsOneWidget);
  });

  testWidgets('with motion on, bubbles drift, burst, and then stop asking for frames', (tester) async {
    await pumpGame(tester, const [MapEntry('com.whatsapp', 9)], motion: true);
    final before = tester.getCenter(bubble('com.whatsapp'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.getCenter(bubble('com.whatsapp')), isNot(before), reason: 'it floats');

    await tester.tap(bubble('com.whatsapp'));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('All quiet!'), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'the game is over, nothing animates');
  });
}
