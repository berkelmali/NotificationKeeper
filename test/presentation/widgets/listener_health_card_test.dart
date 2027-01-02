import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:app/data/repositories/tools_repository.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/l10n/generated/app_localizations_en.dart';
import 'package:app/presentation/theme/app_theme.dart';
import 'package:app/presentation/widgets/listener_health_card.dart';

/// Whether Android delivers: the last week of it, and a try.
void main() {
  final l10n = AppLocalizationsEn();
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  final now = DateTime.now();
  final weekAgo = now.subtract(const Duration(days: 7));
  Map<String, Object?>? week;
  Map<String, Object?>? test;
  var asked = <String>[];

  List<int> gap(Duration ago, Duration length) {
    final from = now.subtract(ago);
    return [from.millisecondsSinceEpoch, from.add(length).millisecondsSinceEpoch];
  }

  Map<String, Object?> weekOf(double upFor, {List<List<int>> gaps = const [], bool connected = true, DateTime? from}) =>
      {'connected': connected, 'from': (from ?? weekAgo).millisecondsSinceEpoch, 'upFor': upFor, 'gaps': gaps};

  setUpAll(initializeDateFormatting);

  setUp(() {
    asked = [];
    test = null;
    messenger.setMockMethodCallHandler(ToolsRepository.channel, (call) async {
      asked.add(call.method);
      return switch (call.method) { 'listenerWeek' => week, 'selfTest' => test, _ => null };
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(ToolsRepository.channel, null));

  Future<void> pump(WidgetTester tester, {Locale locale = const Locale('en')}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: SingleChildScrollView(child: ListenerHealthCard())),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a week without an interruption', (tester) async {
    week = weekOf(1);
    await pump(tester);
    expect(find.text('Connection over the last 7 days: 100%'), findsOneWidget);
    expect(find.text(l10n.healthNoGaps), findsOneWidget);
  });

  testWidgets('a short one is not rounded away, and is told with its length', (tester) async {
    week = weekOf(0.99964, gaps: [gap(const Duration(days: 2), const Duration(minutes: 4))]);
    await pump(tester);
    expect(find.text('Connection over the last 7 days: 99.9%'), findsOneWidget);
    expect(find.text('4 min'), findsOneWidget);
    expect(find.text(l10n.healthNoGaps), findsNothing);
    await pump(tester, locale: const Locale('tr'));
    expect(find.text('Son 7 günde bağlantı: %99,9'), findsOneWidget);
  });

  testWidgets('of many, the latest are listed and the rest counted', (tester) async {
    week = weekOf(0.8, gaps: [for (var i = 1; i < 6; i++) gap(Duration(days: i), const Duration(hours: 2, minutes: 5))]);
    await pump(tester);
    expect(find.text('2 h 5 min'), findsNWidgets(3));
    expect(find.text('and 2 earlier ones'), findsOneWidget);
  });

  testWidgets('it does not speak of a week before there was one', (tester) async {
    week = weekOf(1, from: now.subtract(const Duration(days: 2)));
    await pump(tester);
    expect(find.textContaining('last 7 days'), findsNothing);
    expect(find.textContaining('Connection since'), findsOneWidget);
  });

  testWidgets('while nothing is delivered it says that, not a percentage', (tester) async {
    week = weekOf(1, connected: false, gaps: [gap(const Duration(hours: 3), const Duration(hours: 3))]);
    await pump(tester);
    expect(find.text(l10n.listenerDownTitle), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    expect(find.textContaining('– now'), findsOneWidget);
  });

  testWidgets('a phone that cannot say shows nothing', (tester) async {
    week = null;
    await pump(tester);
    expect(find.byType(FilledButton), findsNothing);
  });

  for (final (name, answer, says) in [
    ('arrives', {'outcome': 'ARRIVED', 'tookMs': 340}, l10n.selfTestArrived('0.3')),
    ('is lost', {'outcome': 'LOST', 'tookMs': null}, l10n.selfTestLost),
    ('cannot come without access', {'outcome': 'NO_ACCESS', 'tookMs': null}, l10n.selfTestNoAccess),
    ('may not be sent', {'outcome': 'NOT_ALLOWED', 'tookMs': null}, l10n.selfTestNotAllowed),
  ]) {
    testWidgets('a test notification that $name', (tester) async {
      week = weekOf(1);
      test = answer;
      await pump(tester);
      await tester.tap(find.text(l10n.selfTestAction));
      await tester.pumpAndSettle();
      expect(find.text(says), findsOneWidget);
      expect(asked, ['listenerWeek', 'selfTest', 'listenerWeek'], reason: 'the connection may have changed with it');
      expect(find.text(l10n.notificationAccessTitle), name.contains('access') ? findsOneWidget : findsNothing);
    });
  }
}
