import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/data/services/device_quirks.dart';
import 'package:app/domain/models/notification_model.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/theme/app_theme.dart';
import 'package:app/presentation/widgets/reply_bar.dart';
import 'package:app/presentation/widgets/weekly_heatmap.dart';

/// The smaller tools: the answer bar, the week at a glance, phone makers and
/// the themes the user can choose.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const tools = MethodChannel('com.example.notification_keeper/tools');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(tools, null));

  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: child),
      ));

  NotificationModel at(DateTime time, {int id = 1}) =>
      NotificationModel(id: id, packageName: 'a', timestamp: time.millisecondsSinceEpoch, isGroupSummary: false);

  group('answering', () {
    final message = at(DateTime(2026, 12, 23));
    late bool there;
    late List<String> sent;

    setUp(() {
      there = true;
      sent = [];
      messenger.setMockMethodCallHandler(tools, (call) async {
        if (call.method == 'canReply') return there;
        if (call.method == 'reply' && there) sent.add(call.arguments['text'] as String);
        return there;
      });
    });

    testWidgets('goes out through the notification', (tester) async {
      await pump(tester, ReplyBar(message: message));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '  Geliyorum ');
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(sent, ['Geliyorum']);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    });

    testWidgets('is not offered without one', (tester) async {
      there = false;
      await pump(tester, ReplyBar(message: message));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('keeps what was typed when the notification goes meanwhile', (tester) async {
      await pump(tester, ReplyBar(message: message));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Geliyorum');
      there = false;
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(sent, isEmpty);
      expect(find.text('Geliyorum'), findsOneWidget);
      expect(find.textContaining('Not sent'), findsOneWidget);
    });
  });

  testWidgets('the week says when it is busiest', (tester) async {
    final now = DateTime(2026, 12, 23, 18);
    final counts = WeeklyHeatmap.countsOf([
      at(DateTime(2026, 12, 21, 9)),
      at(DateTime(2026, 12, 14, 9, 30)),
      at(DateTime(2026, 12, 22, 20)),
      at(DateTime(2026, 11, 2, 9)), // Longer ago than the last 30 days.
    ], now);
    expect(counts[0][9], 2);
    expect(counts[1][20], 1);
    expect(counts.expand((d) => d).reduce((a, b) => a + b), 3);
    await pump(tester, WeeklyHeatmap(counts: counts));
    await tester.pumpAndSettle();
    expect(find.textContaining('Busiest: Monday'), findsOneWidget);
  });

  test('phone makers are known by their brands', () {
    expect(PhoneMaker.of('Xiaomi', 'POCO'), PhoneMaker.xiaomi);
    expect(PhoneMaker.of('samsung', 'samsung'), PhoneMaker.samsung);
    expect(PhoneMaker.of('OnePlus', 'OnePlus'), PhoneMaker.oppo);
    expect(PhoneMaker.of('HONOR', 'HONOR'), PhoneMaker.huawei);
    expect(PhoneMaker.of('Google', 'google'), isNull);
  });

  test('text stays readable in black, and in any colour a wallpaper has', () {
    double contrast(Color a, Color b) {
      final (x, y) = (a.computeLuminance(), b.computeLuminance());
      return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
    }

    for (final brightness in Brightness.values) {
      for (final seed in [null, 0xFFE53935, 0xFFFDD835, 0xFF43A047, 0xFF1E88E5, 0xFF000000, 0xFFFFFFFF]) {
        for (final black in [false, true]) {
          final cs = AppTheme.themeFor(brightness, seed: seed, black: black).colorScheme;
          if (black && brightness == Brightness.dark) expect(cs.surface, Colors.black);
          for (final (on, under) in [
            (cs.onSurface, cs.surface),
            (cs.onSurfaceVariant, cs.surface),
            (cs.onSurface, cs.surfaceContainerHigh),
            (cs.onSurfaceVariant, cs.surfaceContainerLow),
            (cs.primary, cs.surface),
            (cs.onPrimary, cs.primary),
            (cs.onSecondaryContainer, cs.secondaryContainer),
            (cs.error, cs.surface),
          ]) {
            expect(contrast(on, under), greaterThanOrEqualTo(4.5), reason: '$brightness $seed black=$black $on on $under');
          }
        }
      }
    }
  });
}
