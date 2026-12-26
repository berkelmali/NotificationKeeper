import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/domain/models/notification_model.dart';
import 'package:app/presentation/widgets/recent_codes_widget.dart';
import 'package:app/l10n/generated/app_localizations.dart';

/// Wraps [child] with the same localization setup main.dart uses in
/// production, since RecentCodesWidget reads AppLocalizations.of(context).
Widget _wrap(Widget child) {
  return MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
}

NotificationModel _notif({
  required int id,
  bool isOtp = false,
  String? extractedCode,
}) {
  return NotificationModel(
    id: id,
    packageName: 'com.whatsapp',
    timestamp: 1700000000000,
    isGroupSummary: false,
    isOtp: isOtp,
    extractedCode: extractedCode,
  );
}

void main() {
  group('RecentCodesWidget visibility', () {
    testWidgets('renders nothing when there are no notifications at all',
        (tester) async {
      await tester.pumpWidget(_wrap(const RecentCodesWidget(notifications: [])));
      expect(find.byType(RecentCodesWidget), findsOneWidget);
      expect(find.text('Recent codes'), findsNothing);
    });

    testWidgets('renders nothing when no notification is OTP-flagged',
        (tester) async {
      final notifications = [
        _notif(id: 1, isOtp: false),
        _notif(id: 2, isOtp: false),
      ];
      await tester.pumpWidget(_wrap(RecentCodesWidget(notifications: notifications)));
      expect(find.text('Recent codes'), findsNothing);
    });

    testWidgets(
        'renders nothing for a notification flagged isOtp=true but with a '
        'null/empty extractedCode (defensive: flag and code should travel together, '
        'but the UI must not crash or show a blank chip if they do not)',
        (tester) async {
      final notifications = [_notif(id: 1, isOtp: true, extractedCode: null)];
      await tester.pumpWidget(_wrap(RecentCodesWidget(notifications: notifications)));
      expect(find.text('Recent codes'), findsNothing);
    });

    testWidgets('shows the header and the code when an OTP notification is present',
        (tester) async {
      final notifications = [_notif(id: 1, isOtp: true, extractedCode: '482913')];
      await tester.pumpWidget(_wrap(RecentCodesWidget(notifications: notifications)));

      expect(find.text('Recent codes'), findsOneWidget);
      expect(find.text('482913'), findsOneWidget);
    });

    testWidgets('filters out non-OTP notifications while keeping OTP ones',
        (tester) async {
      final notifications = [
        _notif(id: 1, isOtp: false),
        _notif(id: 2, isOtp: true, extractedCode: '111111'),
        _notif(id: 3, isOtp: false),
      ];
      await tester.pumpWidget(_wrap(RecentCodesWidget(notifications: notifications)));

      expect(find.text('111111'), findsOneWidget);
    });
  });

  group('RecentCodesWidget tap-to-copy / auto-mask', () {
    const app = MethodChannel('com.example.notification_keeper/notifications');

    /// What reached the clipboard: marked as sensitive by the app itself, or
    /// through Flutter, which cannot mark it.
    late List<String> sensitive;
    late List<String> plain;
    late bool canMark;

    setUp(() {
      sensitive = [];
      plain = [];
      canMark = true;
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(app, (call) async {
        if (call.method != 'copySensitive' || !canMark) return null;
        sensitive.add(call.arguments['text'] as String);
        return true;
      });
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') plain.add(call.arguments['text'] as String);
        return null;
      });
    });

    tearDown(() {
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(app, null);
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    Future<void> tapCode(WidgetTester tester, String code) async {
      final notifications = [_notif(id: 1, isOtp: true, extractedCode: code)];
      await tester.pumpWidget(_wrap(RecentCodesWidget(notifications: notifications)));
      await tester.tap(find.text(code));
      await tester.pumpAndSettle();
    }

    testWidgets('tapping a code copies it, out of sight of the clipboard preview', (tester) async {
      await tapCode(tester, '999000');
      expect(sensitive, ['999000']);
      expect(plain, isEmpty);
      // The tap also starts the timer that masks the code.
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('a phone that cannot mark the copy still copies', (tester) async {
      canMark = false;
      await tapCode(tester, '999000');
      expect(plain, ['999000']);
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('the code auto-masks a few seconds after being copied',
        (tester) async {
      await tapCode(tester, '555555');

      // Not masked yet - the code masks itself a few seconds after copying,
      // not instantly.
      expect(find.text('555555'), findsOneWidget);

      await tester.pump(const Duration(seconds: 4));

      // Masked now: the digits are replaced with bullet characters, same length.
      expect(find.text('555555'), findsNothing);
      expect(find.text('•' * 6), findsOneWidget);
    });
  });

  testWidgets('a code from the other phone says which one it came to', (tester) async {
    await tester.pumpWidget(_wrap(RecentCodesWidget(notifications: [
      _notif(id: 1, isOtp: true, extractedCode: '482913').copyWith(sourceDevice: 'Evdeki Cihaz'),
    ])));
    expect(find.textContaining('Evdeki Cihaz'), findsOneWidget);
    expect(find.byIcon(Icons.phonelink_rounded), findsOneWidget);
  });
}
