import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:app/domain/models/notification_model.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/providers/app_registry.dart';
import 'package:app/presentation/providers/notification_provider.dart';
import 'package:app/presentation/screens/conversation_screen.dart';
import 'package:app/presentation/screens/conversations_screen.dart';
import 'package:app/presentation/theme/app_theme.dart';
import 'package:app/presentation/widgets/notification_card.dart';
import 'package:app/presentation/widgets/recent_codes_widget.dart';

/// Messages whose sender changed them, and what the phone's owner answered
/// from the notification.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.example.notification_keeper/notifications');
  final l10n = lookupAppLocalizations(const Locale('tr'));

  Map<String, Object?> row(int id, String text, {bool own = false, String? earlier, String? code}) => {
        'id': id,
        'packageName': 'com.whatsapp',
        'title': 'Ayşe',
        'content': text,
        'timestamp': 1700000000000 + 60000 * id,
        'category': 'msg',
        'isGroupSummary': false,
        'messagingUser': own ? 'Siz' : 'Ayşe',
        'isRead': true,
        'isStarred': false,
        'isOtp': code != null,
        'extractedCode': code,
        'isOwn': own,
        'earlierText': earlier,
      };

  late List<Map<String, Object?>> stored;

  setUp(() {
    stored = [
      row(1, 'Saat dokuzda', earlier: 'Saat yedide\u001ESaat sekizde'),
      row(2, 'Tamam, kodum 482913', own: true, code: '482913'),
    ];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'getAllNotifications' ? stored : null,
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  Future<void> pump(WidgetTester tester, Widget screen) async {
    final notifications = NotificationProvider();
    await notifications.fetchNotifications();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: notifications),
        ChangeNotifierProvider(create: (_) => AppRegistry()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    ));
    await tester.pumpAndSettle();
  }

  const chat = ConversationScreen(packageName: 'com.whatsapp', title: 'Ayşe');

  testWidgets('an edited message says so, and a tap shows all it said', (tester) async {
    await pump(tester, chat);
    expect(find.text(l10n.chatEdited), findsOneWidget);
    expect(find.text('Saat yedide'), findsNothing);
    await tester.tap(find.text(l10n.chatEdited));
    await tester.pumpAndSettle();
    final now = tester.getTopLeft(find.text('Saat dokuzda').last).dy;
    final original = tester.getTopLeft(find.text('Saat yedide')).dy;
    final between = tester.getTopLeft(find.text('Saat sekizde')).dy;
    expect(find.text(l10n.editedOriginal), findsOneWidget);
    expect(find.text(l10n.editedVersion(1)), findsOneWidget);
    expect(now, lessThan(original));
    expect(original, lessThan(between));
  });

  testWidgets('a search finds what a message said before, and shows it', (tester) async {
    await pump(tester, const ConversationsScreen());
    await tester.enterText(find.byType(TextField), 'yedi');
    await tester.pumpAndSettle();
    expect(find.text('${l10n.editedBefore}: Saat yedide'), findsOneWidget);
    await tester.tap(find.text('Ayşe'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(l10n.chatSearchAction));
    await tester.pumpAndSettle();
    expect(find.text(l10n.chatSearchCount(1)), findsOneWidget);
    expect(find.text('Saat yedide'), findsOneWidget);
    expect(find.text('Saat dokuzda'), findsWidgets, reason: 'next to what it says now');
    // A tap leads to its place in the chat, not to the original.
    expect(find.text(l10n.editedBadge).hitTestable(), findsOneWidget);
    expect(find.text(l10n.chatEdited).hitTestable(), findsNothing);
  });

  testWidgets('an answer stands on the right and offers no code to copy', (tester) async {
    await pump(tester, chat);
    final middle = tester.getSize(find.byType(MaterialApp)).width / 2;
    expect(tester.getTopRight(find.text('Tamam, kodum 482913')).dx, greaterThan(middle));
    expect(tester.getTopLeft(find.text('Saat dokuzda')).dx, lessThan(middle));
    expect(find.text('482913'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Sen, ')), findsOneWidget);
  });

  testWidgets('an answer is told apart in the lists, and is no recent code', (tester) async {
    await pump(tester, const ConversationsScreen());
    expect(find.text('Sen: Tamam, kodum 482913'), findsOneWidget);
    final answer = NotificationModel.fromMap(stored.last);
    await pump(tester, Scaffold(body: NotificationCard(notification: answer)));
    expect(find.text('Sen: Tamam, kodum 482913'), findsOneWidget);
    expect(find.text('482913'), findsNothing);
    await pump(tester, Scaffold(body: RecentCodesWidget(notifications: [answer])));
    expect(find.text(l10n.recentCodesTitle), findsNothing);
  });
}
