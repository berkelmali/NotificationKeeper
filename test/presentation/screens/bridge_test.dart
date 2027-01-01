import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/data/repositories/bridge_repository.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/providers/app_list_provider.dart';
import 'package:app/presentation/providers/app_registry.dart';
import 'package:app/presentation/providers/notification_provider.dart';
import 'package:app/presentation/providers/settings_provider.dart';
import 'package:app/presentation/screens/bridge_apps_screen.dart';
import 'package:app/presentation/screens/bridge_screen.dart';
import 'package:app/presentation/theme/app_theme.dart';
import 'package:app/presentation/theme/app_tokens.dart';
import 'package:app/presentation/widgets/bridge_art.dart';
import 'package:app/presentation/widgets/code_digits.dart';

/// The Device Bridge screen, against a bridge that answers as BridgeChannel.kt does.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const archive = MethodChannel('com.example.notification_keeper/notifications');
  const permissions = MethodChannel('flutter.baseflow.com/permissions/methods');
  const tools = MethodChannel('com.example.notification_keeper/tools');
  final l10n = lookupAppLocalizations(const Locale('en'));

  late bool available;
  late Map<String, Object?> self;
  late Map<String, Object?> state;
  late Map<String, Object?> choice;
  late Map<String, bool> granted;
  late Completer<String> tested;
  String? error;
  String? choiceError;
  late List<(String, Object?)> calls;

  /// Set by a test that wants to answer a "state" itself.
  Completer<Map<String, Object?>>? held;

  Map<String, Object?> paired({Map<String, Object?> peer = const {}, Duration ago = const Duration(minutes: 3)}) => {
        'state': 'paired',
        'peer': {'name': 'Evdeki Cihaz', 'sends': true, 'receives': true, 'battery': 72, 'charging': false, 'at': 1, ...peer},
        'seen': DateTime.now().subtract(ago).millisecondsSinceEpoch,
      };

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    available = true;
    self = {'name': '', 'sends': true, 'receives': true};
    state = {'state': 'unpaired'};
    choice = {'sms': true, 'codesOnly': false, 'calls': true, 'onlyListed': true, 'apps': <String>[]};
    granted = {'SMS': true, 'CALLS': true, 'CONTACTS': true, 'BATTERY': true};
    error = null;
    choiceError = null;
    held = null;
    tested = Completer();
    calls = [];
    messenger.setMockMethodCallHandler(BridgeRepository.channel, (call) async {
      calls.add((call.method, call.arguments));
      final arguments = (call.arguments as Map?)?.cast<String, Object?>() ?? const <String, Object?>{};
      switch (call.method) {
        case 'available':
          return available;
        case 'permissions':
          return granted;
        case 'ask':
          return null;
        case 'test':
          return tested.future;
        case 'choice':
          if (choiceError != null) throw PlatformException(code: choiceError!);
          return choice;
        case 'choose':
          return choice = arguments;
      }
      if (error != null) throw PlatformException(code: error!);
      switch (call.method) {
        case 'state' when held != null:
          return {'self': self, ...await held!.future};
        case 'describe':
          self = arguments;
        case 'offer':
          state = {
            'state': 'waiting',
            'code': '042917',
            'until': DateTime.now().add(const Duration(minutes: 5)).millisecondsSinceEpoch,
          };
        case 'join':
          state = {'state': 'connecting'};
        case 'confirm':
          state = {'state': 'confirmed', 'number': '118203'};
        case 'leave':
          state = {'state': 'unpaired'};
      }
      return {'self': self, ...state};
    });
    messenger.setMockMethodCallHandler(archive, (call) async => switch (call.method) {
          'getAllNotifications' => <Object>[],
          'getMonitoredApps' => [
              for (final (app, kept) in const [('WhatsApp', true), ('Bank', true), ('Secret', true), ('Game', false)])
                {'packageName': 'com.example.${app.toLowerCase()}', 'appName': app, 'isMonitored': kept, 'notificationCount': 0},
            ],
          _ => null,
        });
    messenger.setMockMethodCallHandler(permissions, (call) async => call.method == 'checkPermissionStatus' ? 1 : null);
    messenger.setMockMethodCallHandler(tools, (call) async => call.method == 'hiddenApps' ? ['com.example.secret'] : null);
  });

  tearDown(() {
    for (final channel in [BridgeRepository.channel, archive, tools, permissions]) {
      messenger.setMockMethodCallHandler(channel, null);
    }
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final notifications = NotificationProvider();
    await notifications.loadHiddenApps();
    await notifications.fetchNotifications();
    final apps = AppListProvider();
    await apps.fetchApps();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: notifications),
        ChangeNotifierProvider.value(value: apps),
        ChangeNotifierProvider(create: (_) => AppRegistry()),
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const BridgeScreen(),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  /// Lets answers arrive. Not until everything is still: a pairing never is.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await settle(tester);
  }

  /// Until the screen has asked again.
  Future<void> poll(WidgetTester tester, [Duration after = const Duration(seconds: 2)]) async {
    await tester.pump(after);
    await settle(tester);
  }

  String digits(WidgetTester tester) => tester.widget<CodeDigits>(find.byType(CodeDigits)).digits;
  BridgeLight light(WidgetTester tester) => tester.widget<BridgeArt>(find.byType(BridgeArt)).light;

  Iterable<String> asked() => calls.map((c) => c.$1);
  Object? told(String method) => calls.lastWhere((c) => c.$1 == method).$2;

  testWidgets('a build without a server says that the bridge is off, and offers nothing', (tester) async {
    available = false;
    await open(tester);
    expect(find.text(l10n.bridgeNotSetUp), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(asked(), ['available']);
  });

  testWidgets('showing a code leads to the number, and with a yes on both phones to a pair', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), '  Home phone ');
    await tap(tester, l10n.bridgeRoleSends);
    expect(find.text(l10n.bridgeRoleSendsNote), findsOneWidget);
    await tap(tester, l10n.bridgeShowCode);
    expect(told('describe'), {'name': 'Home phone', 'sends': true, 'receives': false});
    expect(digits(tester), '042917');
    expect(light(tester), BridgeLight.calling);
    expect(find.textContaining('4:5'), findsOneWidget);

    state = {'state': 'comparing', 'number': '118203'};
    await poll(tester);
    expect(digits(tester), '118203');
    expect(light(tester), BridgeLight.comparing);
    expect(find.text(l10n.bridgeCompareTitle), findsOneWidget);

    await tap(tester, l10n.bridgeSame);
    expect(find.text(l10n.bridgeConfirmed), findsOneWidget);
    expect(find.text(l10n.bridgeSame), findsNothing);
    expect(light(tester), BridgeLight.confirmed);

    state = paired();
    await poll(tester);
    expect(find.text(l10n.bridgePairedWith('Evdeki Cihaz')), findsOneWidget);
    expect(find.textContaining(l10n.bridgeBattery(72)), findsOneWidget);
    expect(find.textContaining(l10n.minutesAgo(3)), findsOneWidget);
    expect(light(tester), BridgeLight.joined);
  });

  testWidgets('phones that were paired before are shown without the picture', (tester) async {
    state = paired();
    await open(tester);
    expect(find.byType(BridgeArt), findsNothing);
    await poll(tester, const Duration(seconds: 30));
    expect(find.byType(BridgeArt), findsNothing);
  });

  testWidgets('the picture and the digits go on as they were when the connection goes', (tester) async {
    await open(tester);
    await tap(tester, l10n.bridgeShowCode);
    final before = [for (final type in [BridgeArt, CodeDigits]) tester.state(find.byType(type))];
    error = 'OFFLINE';
    await poll(tester);
    expect(find.text(l10n.bridgeOffline), findsOneWidget);
    expect([for (final type in [BridgeArt, CodeDigits]) tester.state(find.byType(type))], before);
  });

  testWidgets('a number that was compared does not come in again after the yes', (tester) async {
    state = {'state': 'comparing', 'number': '118203'};
    await open(tester);
    final before = tester.state(find.byType(CodeDigits));
    await tap(tester, l10n.bridgeSame);
    expect(tester.state(find.byType(CodeDigits)), before);
  });

  testWidgets('the last minute of a code stands out', (tester) async {
    for (final (left, short) in [(200, false), (40, true)]) {
      state = {
        'state': 'waiting',
        'code': '042917',
        'until': DateTime.now().add(Duration(seconds: left)).millisecondsSinceEpoch,
      };
      await open(tester);
      final bar = tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator));
      expect(bar.value, closeTo(left / 300, .02));
      final theme = AppTheme.lightTheme;
      expect(bar.color, short ? theme.extension<AppTokens>()!.recalled : theme.colorScheme.primary);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a code is only sent once all six digits are there', (tester) async {
    await open(tester);
    await tap(tester, l10n.bridgeEnterCode);
    await tester.enterText(find.byType(TextField).last, '12a34');
    await tap(tester, l10n.bridgeConnect);
    expect(find.text(l10n.bridgeCodeIncomplete), findsOneWidget);
    expect(asked(), isNot(contains('join')));

    await tester.enterText(find.byType(TextField).last, '1234567');
    await tap(tester, l10n.bridgeConnect);
    expect(told('join'), {'code': '123456'});
    expect(find.text(l10n.bridgeConnecting), findsOneWidget);
    expect(light(tester), BridgeLight.finding);
  });

  testWidgets('numbers that differ end the pairing', (tester) async {
    state = {'state': 'comparing', 'number': '118203'};
    await open(tester);
    await tap(tester, l10n.bridgeDifferent);
    expect(asked(), contains('leave'));
    expect(asked(), isNot(contains('confirm')));
    expect(find.text(l10n.bridgeShowCode), findsOneWidget);
  });

  testWidgets('why it failed stays on the screen until it is started again', (tester) async {
    for (final (why, text) in [
      ('WRONG_CODE', l10n.bridgeWrongCode),
      ('TOO_MANY', l10n.bridgeTooMany),
      ('EXPIRED', l10n.bridgeExpired),
      ('ENDED', l10n.bridgeEnded),
      ('TAMPERED', l10n.bridgeTampered),
    ]) {
      state = {'state': 'failed', 'why': why};
      await open(tester);
      state = {'state': 'unpaired'};
      await poll(tester, const Duration(minutes: 1));
      expect(find.text(text), findsOneWidget, reason: why);
      await tap(tester, l10n.bridgeStartAgain);
      expect(find.text(l10n.bridgeShowCode), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('an answer from before the yes does not take it back', (tester) async {
    state = {'state': 'comparing', 'number': '118203'};
    await open(tester);
    held = Completer();
    await poll(tester);
    await tap(tester, l10n.bridgeSame);
    expect(find.text(l10n.bridgeConfirmed), findsOneWidget);
    held!.complete({'state': 'comparing', 'number': '118203'});
    held = null;
    await settle(tester);
    expect(find.text(l10n.bridgeConfirmed), findsOneWidget);
  });

  testWidgets('without a connection it says so, and tries again by itself', (tester) async {
    error = 'OFFLINE';
    await open(tester);
    expect(find.text(l10n.bridgeOffline), findsOneWidget);
    error = null;
    state = paired();
    await poll(tester, const Duration(seconds: 10));
    expect(find.text(l10n.bridgeOffline), findsNothing);
    expect(find.text(l10n.bridgePairedWith('Evdeki Cihaz')), findsOneWidget);

    // What it knew is still there when the connection goes.
    error = 'OFFLINE';
    await poll(tester, const Duration(seconds: 30));
    expect(find.text(l10n.bridgeOffline), findsOneWidget);
    expect(find.text(l10n.bridgePairedWith('Evdeki Cihaz')), findsOneWidget);
  });

  testWidgets('what was chosen is asked for again when it could not be read', (tester) async {
    choiceError = 'OFFLINE';
    state = paired();
    choice['calls'] = false;
    await open(tester);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text(l10n.bridgeOffline), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNothing, reason: 'a guess would be saved over what was chosen');
    // Out of sight and back: still no guess.
    for (final to in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(to);
    }
    await tester.pump();
    await tester.pump();
    expect(find.byType(SwitchListTile), findsNothing);
    choiceError = null;
    await poll(tester, const Duration(seconds: 10));
    expect(find.text(l10n.bridgeOffline), findsNothing);
    expect(find.text(l10n.bridgePairedWith('Evdeki Cihaz')), findsOneWidget);
    expect(calls.where((call) => call.$1 == 'choose'), isEmpty);
  });

  testWidgets('it asks no more once it is closed, or out of sight', (tester) async {
    state = {'state': 'comparing', 'number': '118203'};
    await open(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    calls.clear();
    await poll(tester, const Duration(minutes: 1));
    expect(asked(), isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(asked(), contains('state'));
    await tester.pumpWidget(const SizedBox());
    calls.clear();
    await poll(tester, const Duration(minutes: 1));
    expect(asked(), isEmpty);
  });

  testWidgets('a low battery and a long silence of the other phone stand out', (tester) async {
    state = paired(peer: {'battery': 9}, ago: const Duration(hours: 3));
    await open(tester);
    expect(find.byIcon(Icons.battery_alert_rounded), findsOneWidget);
    expect(find.textContaining(l10n.bridgeSilent), findsOneWidget);

    state = paired(peer: {'battery': 9, 'charging': true});
    await poll(tester, const Duration(seconds: 30));
    expect(find.byIcon(Icons.battery_alert_rounded), findsNothing);
    expect(find.textContaining(l10n.bridgeBatteryCharging(9)), findsOneWidget);
    expect(find.textContaining(l10n.bridgeSilent), findsNothing);
  });

  testWidgets('an iPhone, which tells no battery, is shown without one', (tester) async {
    state = paired(peer: {'name': 'iPhone', 'sends': false, 'battery': null}, ago: const Duration(days: 1));
    await open(tester);
    expect(find.text(l10n.bridgePairedWith('iPhone')), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    expect(find.textContaining(l10n.bridgeSilent), findsNothing, reason: 'it only wakes for what is sent to it');
  });

  testWidgets('what goes from here is chosen here, on a phone that sends', (tester) async {
    state = paired();
    await open(tester);
    await tap(tester, l10n.bridgeCodesOnly);
    expect(choice['codesOnly'], true);
    await tap(tester, l10n.bridgeSms);
    expect(choice['sms'], false);
    expect(find.text(l10n.bridgeCodesOnly), findsNothing);

    self = {'name': 'Mine', 'sends': false, 'receives': true};
    await poll(tester, const Duration(seconds: 30));
    expect(find.text(l10n.bridgeWhatGoes), findsNothing);
    expect(find.text(l10n.bridgeRoleReceivesNote), findsOneWidget);
  });

  testWidgets('a screen reader finds the row for the apps where it is', (tester) async {
    final handle = tester.ensureSemantics();
    state = paired();
    await open(tester);
    final row = find.ancestor(of: find.text(l10n.bridgeApps), matching: find.byType(ListTile)).first;
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    final node = tester.getSemantics(find.text(l10n.bridgeApps));
    expect(node.rect.height, lessThanOrEqualTo(tester.getSize(row).height), reason: 'not the whole card');
    handle.dispose();
  });

  testWidgets('a test is sent, waited for, and its outcome said', (tester) async {
    state = paired();
    await open(tester);
    expect(find.text(l10n.bridgeTestNote), findsOneWidget);
    for (final (outcome, said) in [
      ('ARRIVED', l10n.bridgeTestArrived),
      ('SENT', l10n.bridgeTestSent),
      ('OFFLINE', l10n.bridgeTestOffline),
    ]) {
      tested = Completer();
      await tap(tester, l10n.bridgeTest);
      expect(find.text(l10n.bridgeTesting), findsOneWidget);
      await tester.tap(find.text(l10n.bridgeTesting));
      tested.complete(outcome);
      await settle(tester);
      expect(find.text(said), findsOneWidget);
    }
    expect(asked().where((method) => method == 'test'), hasLength(3), reason: 'one at a time');

    tested = Completer();
    await tap(tester, l10n.bridgeTest);
    state = {'state': 'unpaired'};
    tested.complete('ENDED');
    await settle(tester);
    expect(find.text(l10n.bridgeEnded), findsOneWidget);
    expect(find.text(l10n.bridgeTest), findsNothing);
  });

  testWidgets('only a phone that sends, to one that shows, offers a test', (tester) async {
    self = {'name': 'Mine', 'sends': false, 'receives': true};
    state = paired();
    await open(tester);
    expect(find.text(l10n.bridgeTest), findsNothing);
    self = {'name': 'Mine', 'sends': true, 'receives': true};
    state = paired(peer: {'receives': false});
    await poll(tester, const Duration(seconds: 30));
    expect(find.text(l10n.bridgeTest), findsNothing);
  });

  testWidgets('two phones that both only send are told so', (tester) async {
    self = {'name': 'Mine', 'sends': true, 'receives': false};
    state = paired(peer: {'receives': false});
    await open(tester);
    expect(find.text(l10n.bridgeIdle), findsOneWidget);
    state = paired(peer: {'sends': false});
    await poll(tester, const Duration(seconds: 30));
    expect(find.text(l10n.bridgeIdle), findsNothing);
  });

  testWidgets('only kept apps can be picked, and a hidden one is not named', (tester) async {
    state = paired();
    choice['apps'] = ['com.example.secret'];
    await open(tester);
    expect(find.text(l10n.bridgeAppsNone), findsOneWidget);
    await tap(tester, l10n.bridgeApps);
    await settle(tester);
    expect(find.byType(BridgeAppsScreen), findsOneWidget);
    expect(find.text('Game'), findsNothing);
    expect(find.text('Secret'), findsNothing);
    expect(find.text(l10n.bridgeAppsHidden), findsOneWidget);

    await tap(tester, 'WhatsApp');
    expect(choice['apps'], ['com.example.secret', 'com.example.whatsapp'], reason: 'the hidden one stays as it was');

    // Turned round, the apps that were to go must not become the ones that stay.
    await tap(tester, l10n.bridgeAppsExcept);
    expect(choice, containsPair('onlyListed', false));
    expect(choice['apps'], isEmpty);
    await tap(tester, 'Bank');
    await tap(tester, l10n.bridgeAppsOnly);
    expect(choice['apps'], ['com.example.secret', 'com.example.whatsapp'], reason: 'going back brings them back');

    await tester.pageBack();
    await settle(tester);
    await settle(tester);
    expect(find.text(l10n.bridgeAppsCount(1)), findsOneWidget);
  });

  testWidgets('a permission that is missing is asked for, and gone from the list once given', (tester) async {
    granted = {'SMS': false, 'CALLS': false, 'CONTACTS': true, 'BATTERY': false};
    state = paired();
    choice['calls'] = false;
    await open(tester);
    expect(find.text(l10n.bridgeSmsPermission), findsOneWidget);
    expect(find.text(l10n.bridgeCallsPermission), findsNothing, reason: 'calls are not to go');
    expect(find.text(l10n.bridgeBatteryPermission), findsOneWidget);

    await tester.tap(find.text(l10n.alertsAllowAction).first);
    await settle(tester);
    expect(told('ask'), {'permission': 'SMS'});
    granted = {'SMS': true, 'CALLS': true, 'CONTACTS': true, 'BATTERY': true};
    for (final to in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(to);
    }
    await settle(tester);
    expect(find.text(l10n.bridgePermissions), findsNothing);
  });

  testWidgets('the name and the role can be changed later', (tester) async {
    self = {'name': 'Mine', 'sends': true, 'receives': true};
    state = paired();
    await open(tester);
    await tap(tester, 'Mine');
    await tester.enterText(find.byType(TextField), 'Pocket');
    await tap(tester, l10n.bridgeRoleReceives);
    await tap(tester, l10n.bridgeSave);
    expect(told('describe'), {'name': 'Pocket', 'sends': false, 'receives': true});
    expect(find.text('Pocket'), findsOneWidget);
  });

  testWidgets('unpairing is asked about first', (tester) async {
    state = paired();
    await open(tester);
    await tap(tester, l10n.bridgeUnpair);
    await tap(tester, l10n.cancelAction);
    expect(asked(), isNot(contains('leave')));
    await tap(tester, l10n.bridgeUnpair);
    await tester.tap(find.text(l10n.bridgeUnpair).last);
    await settle(tester);
    expect(asked(), contains('leave'));
    expect(find.text(l10n.bridgeShowCode), findsOneWidget);
  });

  testWidgets('a step that fails is said, and leaves the screen as it was', (tester) async {
    await open(tester);
    error = 'FAILED';
    await tap(tester, l10n.bridgeShowCode);
    expect(find.text(l10n.bridgeFailed), findsOneWidget);
    expect(tester.widget<ButtonStyleButton>(find.ancestor(of: find.text(l10n.bridgeShowCode), matching: find.byWidgetPredicate((w) => w is FilledButton))).enabled, isTrue);
  });
}
