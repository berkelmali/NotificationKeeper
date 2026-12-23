import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:app/domain/rules/rule.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/providers/app_registry.dart';
import 'package:app/presentation/providers/notification_provider.dart';
import 'package:app/presentation/screens/capture_log_screen.dart';
import 'package:app/presentation/screens/digest_screen.dart';
import 'package:app/presentation/screens/rules_screen.dart';
import 'package:app/presentation/theme/app_theme.dart';

/// Rules, what they held back, and why something was not kept.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const archive = MethodChannel('com.example.notification_keeper/notifications');
  const tools = MethodChannel('com.example.notification_keeper/tools');
  final l10n = lookupAppLocalizations(const Locale('en'));
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  var stored = '';
  var times = <int>[];

  Map<String, Object?> row(int id, String title, String text, {int? digestAt}) => {
        'id': id,
        'packageName': 'com.shop',
        'title': title,
        'content': text,
        'timestamp': DateTime(2026, 12, 23, 12, id).millisecondsSinceEpoch,
        'isGroupSummary': false,
        'digestAt': digestAt,
      };

  setUp(() {
    stored = '';
    times = [540, 1080];
    messenger.setMockMethodCallHandler(
      archive,
      (call) async => call.method != 'getAllNotifications'
          ? null
          : [
              row(1, 'Shop', 'Your delivery is on its way'),
              row(2, 'Shop', 'Deliveries are late today'),
              row(3, 'Shop', 'A discount for you', digestAt: 0),
              row(4, 'Shop', 'Yesterday\'s offer', digestAt: DateTime(2026, 12, 22, 18).millisecondsSinceEpoch),
            ],
    );
    messenger.setMockMethodCallHandler(tools, (call) async {
      switch (call.method) {
        case 'rules':
          return stored;
        case 'setRules':
          stored = (call.arguments as Map)['rules'] as String;
          return true;
        case 'digestTimes':
          return times;
        case 'setDigestTimes':
          times = ((call.arguments as Map)['times'] as List).cast<int>();
          return true;
        case 'captureLog':
          return [
            {'at': DateTime(2026, 12, 23, 12).millisecondsSinceEpoch, 'packageName': 'com.shop', 'outcome': 'KEPT'},
            {'at': DateTime(2026, 12, 23, 11).millisecondsSinceEpoch, 'packageName': 'com.call', 'outcome': 'ONGOING'},
          ];
      }
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(archive, null);
    messenger.setMockMethodCallHandler(tools, null);
  });

  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1080, 4200);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final provider = NotificationProvider();
    await provider.fetchNotifications();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: provider),
        ChangeNotifierProvider(create: (_) => AppRegistry()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('a template becomes a rule, which can be switched off, deleted and brought back', (tester) async {
    await pump(tester, const RulesScreen());
    expect(find.text(l10n.rulesEmpty), findsOneWidget);
    await tester.tap(find.text(l10n.ruleTemplateCargo));
    await tester.pumpAndSettle();
    // "deliver" is not among its words, but "delivery" is: one of the two fits.
    expect(find.text(l10n.ruleFits(1)), findsOneWidget);
    await tester.tap(find.text(l10n.ruleSave));
    await tester.pumpAndSettle();
    var rule = Rule.decode(stored).single;
    expect((rule.name, rule.action, rule.tag, rule.on), (l10n.ruleTemplateCargo, RuleAction.star, l10n.ruleTemplateCargoTag, true));

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(Rule.decode(stored).single.on, isFalse);

    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pumpAndSettle();
    expect(Rule.decode(stored), isEmpty);
    await tester.tap(find.text(l10n.undoAction));
    await tester.pumpAndSettle();
    expect(Rule.decode(stored).single.name, l10n.ruleTemplateCargo);
  });

  testWidgets('a rule can only be saved once it says when', (tester) async {
    await pump(tester, const RulesScreen());
    await tester.tap(find.text(l10n.ruleNew));
    await tester.pumpAndSettle();
    expect(find.text(l10n.ruleNeedsMore), findsOneWidget);
    expect(tester.widget<TextButton>(find.widgetWithText(TextButton, l10n.ruleSave)).onPressed, isNull);

    await tester.enterText(find.widgetWithText(TextField, l10n.ruleWordsHint), 'deliver');
    await tester.pumpAndSettle();
    expect(find.text(l10n.ruleFits(2)), findsOneWidget);
    await tester.tap(find.text(l10n.ruleActionSweep));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.ruleSave));
    await tester.pumpAndSettle();
    final rule = Rule.decode(stored).single;
    expect((rule.words.single, rule.action), ('deliver', RuleAction.sweep));
  });

  testWidgets('the digest lists what waits first, and its times can be changed', (tester) async {
    await pump(tester, const DigestScreen());
    final waiting = tester.getTopLeft(find.text(l10n.digestWaiting)).dy;
    expect(tester.getTopLeft(find.textContaining('A discount')).dy, greaterThan(waiting));
    expect(
      tester.getTopLeft(find.textContaining('Yesterday\'s offer')).dy,
      greaterThan(tester.getTopLeft(find.textContaining('A discount')).dy),
    );
    expect(find.textContaining('Your delivery'), findsNothing);
    expect(find.text('09:00'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();
    expect(times, [1080]);
  });

  testWidgets('the log says what became of a notification', (tester) async {
    await pump(tester, const CaptureLogScreen());
    expect(find.text(l10n.captureKept), findsOneWidget);
    expect(find.text(l10n.captureOngoing), findsOneWidget);
  });
}
