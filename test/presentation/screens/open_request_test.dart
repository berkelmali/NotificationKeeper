import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/data/services/vault_service.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/providers/app_list_provider.dart';
import 'package:app/presentation/providers/app_registry.dart';
import 'package:app/presentation/providers/listener_status_provider.dart';
import 'package:app/presentation/providers/notification_provider.dart';
import 'package:app/presentation/providers/settings_provider.dart';
import 'package:app/presentation/providers/stats_provider.dart';
import 'package:app/presentation/providers/vault_provider.dart';
import 'package:app/presentation/screens/conversation_screen.dart';
import 'package:app/presentation/screens/digest_screen.dart';
import 'package:app/presentation/screens/home_screen.dart';
import 'package:app/presentation/screens/vault_lock_screen.dart';
import 'package:app/presentation/theme/app_theme.dart';
import 'package:app/presentation/widgets/art.dart';
import 'package:app/presentation/widgets/notification_detail_sheet.dart';

/// Tapping an alert or a widget row opens what it was about.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.example.notification_keeper/notifications');
  const tools = MethodChannel('com.example.notification_keeper/tools');

  late int? requested;
  late String? place;
  late List<Map<String, Object?>> stored;
  late List<Object?> markedRead;
  var loads = 0;
  var access = true;

  Map<String, Object?> row(int id, String title, String text, {bool message = true}) => {
        'id': id,
        'packageName': message ? 'com.whatsapp' : 'com.android.shell',
        'title': title,
        'content': text,
        'timestamp': 1700000000000 + id,
        'category': message ? 'msg' : null,
        'isGroupSummary': false,
        'messagingUser': message ? title : null,
        'isRead': false,
        'isStarred': false,
      };

  setUp(() {
    SharedPreferences.setMockInitialValues({'appPickerDone': true, 'alertPermissionAsked': true});
    requested = null;
    place = null;
    markedRead = [];
    loads = 0;
    access = true;
    stored = [
      for (var id = 1; id <= 60; id++) row(id, 'Ayşe', 'Mesaj $id'),
      row(61, 'Yedekleme', 'Fotoğraflarınız yüklendi', message: false),
    ];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'isServiceEnabled':
          return access;
        case 'getAllNotifications':
          loads++;
          return stored;
        case 'getNotifications':
          return [for (final row in stored) if ((call.arguments['ids'] as List).contains(row['id'])) row];
        case 'getMonitoredApps':
          return <Object?>[];
        case 'takeOpenRequest':
          final id = requested;
          requested = null;
          return id;
        case 'setRead':
          markedRead.addAll(call.arguments['ids'] as List<Object?>);
          return true;
      }
      return null;
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(tools, (call) async {
      if (call.method != 'takeOpenPlace') return null;
      final asked = place;
      place = null;
      return asked;
    });
  });

  tearDown(() {
    for (final c in [channel, tools]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(c, null);
    }
  });

  Future<void> pumpApp(WidgetTester tester, {VaultProvider? vault}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final settings = SettingsProvider();
    await settings.loadSettings();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => NotificationProvider()),
        ChangeNotifierProvider(create: (_) => StatsProvider()),
        ChangeNotifierProvider(create: (_) => AppListProvider()),
        ChangeNotifierProvider(create: (_) => AppRegistry()),
        ChangeNotifierProvider(create: (_) => ListenerStatusProvider()),
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider<VaultProvider>.value(value: vault ?? _FakeVault(on: false)),
      ],
      child: MaterialApp(
        navigatorKey: navigator,
        theme: AppTheme.lightTheme,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (_, app) => VaultLockScreen(navigatorKey: navigator, child: app!),
        home: const MainScreen(),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> comeBack(WidgetTester tester) async {
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  }

  Future<void> enterPin(WidgetTester tester) async {
    for (final digit in '1234'.split('')) {
      await tester.tap(find.text(digit));
      await tester.pump();
    }
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
  }

  /// The rest of the PIN, and one frame.
  Future<void> enterPinTail(WidgetTester tester) async {
    await tester.pump();
    for (final digit in '234'.split('')) {
      await tester.tap(find.text(digit));
      await tester.pump();
    }
    await tester.tap(find.text('Unlock'));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('a message is shown in its chat, when the app starts with it', (tester) async {
    requested = 20;
    await pumpApp(tester);
    expect(find.byType(ConversationScreen), findsOneWidget);
    final at = tester.getCenter(find.text('Mesaj 20')).dy / (2400 / 2.75);
    expect(at, inInclusiveRange(0.35, 0.7));
    expect(loads, 1, reason: 'the first reading of the archive has it');
    expect(markedRead, contains(20));
    expect(markedRead, isNot(contains(60)), reason: 'nobody has seen the end of the chat yet');
  });

  testWidgets('and when the app comes back to it, over what was open', (tester) async {
    await pumpApp(tester);
    expect(find.byType(ConversationScreen), findsNothing);

    // Kept while the app was away, so the list does not have it yet.
    stored = [...stored, row(62, 'Mehmet', 'Toplantı iptal')];
    requested = 62;
    await comeBack(tester);
    expect(find.byType(ConversationScreen), findsOneWidget);
    expect(find.text('Toplantı iptal'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ConversationScreen), findsNothing);
    await comeBack(tester);
    expect(find.byType(ConversationScreen), findsNothing, reason: 'it was asked for once');
  });

  testWidgets('one alert after the other leaves only the last one open', (tester) async {
    await pumpApp(tester);
    for (final id in [20, 61, 30, 20, 61, 40]) {
      requested = id;
      await comeBack(tester);
    }
    expect(find.text('Mesaj 40'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ConversationScreen, skipOffstage: false), findsNothing);
    expect(find.byType(NotificationDetailSheet, skipOffstage: false), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('the digest opens over the tabs, once', (tester) async {
    place = 'digest';
    await pumpApp(tester);
    expect(find.byType(DigestScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await comeBack(tester);
    expect(find.byType(DigestScreen), findsNothing);
  });

  testWidgets('anything else is shown in its details', (tester) async {
    requested = 61;
    await pumpApp(tester);
    expect(find.byType(NotificationDetailSheet), findsOneWidget);
    expect(find.byType(ConversationScreen), findsNothing);
  });

  testWidgets('one that has been deleted since opens nothing', (tester) async {
    requested = 999;
    await pumpApp(tester);
    expect(find.byType(NotificationDetailSheet), findsNothing);
    expect(find.byType(ConversationScreen), findsNothing);
    expect(loads, lessThanOrEqualTo(2));
  });

  testWidgets('the tab counts what is unread in the chats on show', (tester) async {
    await pumpApp(tester);
    final badge = find.descendant(of: find.byType(NavigationBar), matching: find.byType(Badge));
    int count() => int.parse(((tester.widget<Badge>(badge.first).label!) as Text).data!);
    final archive = tester.element(find.byType(MainScreen)).read<NotificationProvider>();
    final before = count();
    final chat = archive.conversations.first;
    expect(before, greaterThan(chat.unreadCount - 1));
    await archive.arrangeChats(archive.book.withHidden(chat.key, true));
    await tester.pumpAndSettle();
    expect(tester.widget<Badge>(badge.first).isLabelVisible ? count() : 0, before - chat.unreadCount);
  });

  testWidgets('the padlock opens over an app that can be used already', (tester) async {
    final vault = _FakeVault(on: true);
    await pumpApp(tester, vault: vault);
    for (final digit in '1234'.split('')) {
      await tester.tap(find.text(digit));
      await tester.pump();
    }
    await tester.tap(find.text('Unlock'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(LockArt), findsOneWidget, reason: 'it is on its way out');
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Apps')));
    await tester.pumpAndSettle();
    expect(find.byType(LockArt), findsNothing);
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 2);

    // Locked again halfway out: shut, whole, and without the digits of before.
    vault.lockNow();
    await tester.pumpAndSettle();
    await tester.tap(find.text('1'));
    await enterPinTail(tester);
    await tester.pump(const Duration(milliseconds: 100));
    vault.lockNow();
    await tester.pump();
    expect(tester.widget<LockArt>(find.byType(LockArt)).opening.value, 0);
    await enterPin(tester);
    expect(find.byType(LockArt), findsNothing);
  });

  testWidgets('with animations off, the lock is gone at once', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(tester, vault: _FakeVault(on: true));
    await tester.tap(find.text('1'));
    await enterPinTail(tester);
    expect(find.byType(LockArt), findsNothing);
  });

  testWidgets('after "forgot PIN", the new PIN comes first', (tester) async {
    requested = 20;
    final vault = _FakeVault(on: true);
    await pumpApp(tester, vault: vault);
    await tester.tap(find.text('Forgot PIN?'));
    await tester.pumpAndSettle();
    expect(find.text('Vault locked'), findsNothing);
    expect(find.text('Choose a new PIN'), findsOneWidget);
    expect(find.byType(ConversationScreen, skipOffstage: false), findsNothing);

    // Also when the vault locks meanwhile, and the old PIN comes back to mind.
    vault.lockNow();
    await tester.pumpAndSettle();
    await enterPin(tester);
    expect(find.text('Vault locked'), findsNothing);
    expect(find.text('Choose a new PIN'), findsOneWidget);
    expect(find.byType(ConversationScreen, skipOffstage: false), findsNothing);

    // Or does not, a second time.
    vault.lockNow();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Forgot PIN?'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a new PIN', skipOffstage: false), findsOneWidget);

    // Leaving it as it was is fine too.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Choose a new PIN'), findsNothing);
    expect(find.text('Mesaj 20'), findsOneWidget);
  });

  testWidgets('what arrives while the app is open is read alone, and shown', (tester) async {
    const events = EventChannel('com.example.notification_keeper/events');
    late MockStreamHandlerEventSink told;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockStreamHandler(events, MockStreamHandler.inline(onListen: (_, sink) {
      told = sink;
    }));
    addTearDown(() => messenger.setMockStreamHandler(events, null));
    await pumpApp(tester);
    loads = 0;

    stored.add(row(62, 'Mehmet', 'Yoldayım'));
    told.success({'event': 'posted', 'ids': [62]});
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.text('Mehmet'), findsWidgets);
    expect(loads, 0);

    stored.removeLast();
    told.success({'event': 'updated', 'ids': null});
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.text('Mehmet'), findsNothing);
    expect(loads, 1);
  });

  testWidgets('what was kept before the app knew that it has access again is shown', (tester) async {
    await pumpApp(tester);
    access = false;
    await comeBack(tester);

    // Given back in Android's settings: the listener takes what is in the shade.
    access = true;
    stored = [...stored, row(62, 'Mehmet', 'Yoldayım')];
    await comeBack(tester);
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.text('Mehmet'), findsWidgets);
  });

  testWidgets('with the vault locked it waits for the PIN, unread', (tester) async {
    requested = 20;
    await pumpApp(tester, vault: _FakeVault(on: true));
    expect(find.text('Vault locked'), findsOneWidget);
    expect(requested, 20);
    expect(markedRead, isEmpty);

    await enterPin(tester);
    expect(find.text('Vault locked'), findsNothing);
    expect(find.text('Mesaj 20'), findsOneWidget);
    expect(markedRead, contains(20));
  });
}

/// A vault that any PIN opens.
class _FakeVault extends VaultProvider {
  _FakeVault({required this.on});

  final bool on;

  @override
  bool get hasPin => on;

  @override
  bool get biometricEnabled => false;

  @override
  Future<Duration?> lockoutRemaining() async => null;

  @override
  Future<PinCheck> verifyPin(String candidate) async => const PinCheck(PinCheckResult.ok);

  @override
  Future<ScreenLockResult> confirmScreenLock({required String title}) async => ScreenLockResult.ok;

  @override
  Future<void> syncVaultState(bool on) async {}
}
