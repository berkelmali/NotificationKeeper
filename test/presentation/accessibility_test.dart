import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/data/repositories/bridge_repository.dart';
import 'package:app/domain/models/bridge_state.dart';
import 'package:app/domain/models/chat_book.dart';
import 'package:app/domain/models/conversation.dart';
import 'package:app/domain/models/notification_model.dart';
import 'package:app/domain/rules/rule.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/providers/app_list_provider.dart';
import 'package:app/presentation/providers/app_registry.dart';
import 'package:app/presentation/providers/listener_status_provider.dart';
import 'package:app/presentation/providers/notification_provider.dart';
import 'package:app/presentation/providers/settings_provider.dart';
import 'package:app/presentation/providers/stats_provider.dart';
import 'package:app/presentation/providers/vault_provider.dart';
import 'package:app/presentation/screens/app_detail_screen.dart';
import 'package:app/presentation/screens/apps_screen.dart';
import 'package:app/presentation/screens/archive_screen.dart';
import 'package:app/presentation/screens/auto_backup_screen.dart';
import 'package:app/presentation/screens/bridge_apps_screen.dart';
import 'package:app/presentation/screens/bridge_screen.dart';
import 'package:app/presentation/screens/capture_log_screen.dart';
import 'package:app/presentation/screens/chat_photos_screen.dart';
import 'package:app/presentation/screens/conversation_screen.dart';
import 'package:app/presentation/screens/conversations_screen.dart';
import 'package:app/presentation/screens/digest_screen.dart';
import 'package:app/presentation/screens/downloaded_media_screen.dart';
import 'package:app/presentation/screens/gallery_screen.dart';
import 'package:app/presentation/screens/hidden_apps_screen.dart';
import 'package:app/presentation/screens/merge_chat_screen.dart';
import 'package:app/presentation/screens/rules_screen.dart';
import 'package:app/presentation/screens/settings_screen.dart';
import 'package:app/presentation/screens/statistics_screen.dart';
import 'package:app/presentation/theme/app_theme.dart';
import 'package:app/presentation/widgets/link_chips.dart';
import 'package:app/presentation/widgets/listener_down_banner.dart';
import 'package:app/presentation/widgets/notification_detail_sheet.dart';

/// The design audit, run on the rendered screens rather than on a stylesheet:
/// every main screen, in both themes, against Flutter's own accessibility
/// guidelines - text contrast (WCAG AA), Android's 48 dp touch target, and a
/// label on everything that can be tapped. Filled with realistic data, so the
/// badges, codes and deleted-message states are on screen too.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.example.notification_keeper/notifications');
  const tools = MethodChannel('com.example.notification_keeper/tools');
  const rules = [
    Rule(id: '1', name: 'Kargo', words: ['kargo', 'kurye'], action: RuleAction.star, tag: 'kargo'),
    Rule(id: '2', name: 'Geceler', on: false, from: 1380, to: 420, action: RuleAction.digest),
  ];
  final now = DateTime.now();
  int ago(Duration d) => now.subtract(d).millisecondsSinceEpoch;

  Map<String, Object?> row(
    int id,
    String pkg,
    String title,
    String content, {
    required Duration age,
    bool message = true,
    String? sender,
    String? image,
    bool read = false,
    bool starred = false,
    String? code,
    Duration? recalledAfter,
    String? tags,
    bool own = false,
    String? earlier,
    String? file,
    String? type,
  }) =>
      {
        'id': id,
        'packageName': pkg,
        'title': title,
        'content': content,
        'timestamp': ago(age),
        'category': message ? 'msg' : null,
        'isGroupSummary': false,
        'messagingUser': message ? sender ?? title : null,
        'imagePath': image,
        'isRead': read,
        'isStarred': starred,
        'tags': tags,
        'isOtp': code != null,
        'extractedCode': code,
        'recalledAt': recalledAfter == null ? null : ago(age - recalledAfter),
        'isOwn': own,
        'earlierText': earlier,
        'attachmentPath': file,
        'attachmentType': type,
      };

  final notifications = [
    row(1, 'com.whatsapp', 'Ayşe Yılmaz', 'Akşam sekizde buluşuyor muyuz?', age: const Duration(minutes: 5)),
    row(2, 'com.whatsapp', 'Mehmet', 'Toplantı yarına ertelendi', age: const Duration(hours: 1),
        recalledAfter: const Duration(seconds: 2)),
    row(3, 'com.google.android.apps.messaging', '444-0101', 'Doğrulama kodunuz 731905', age: const Duration(hours: 2),
        read: true, code: '731905'),
    row(4, 'com.android.shell', 'Yedekleme tamamlandı', 'Fotoğraflarınız yüklendi', age: const Duration(hours: 3),
        message: false, read: true, starred: true, tags: 'iş'),
    row(5, 'com.android.shell', 'Pil %15', 'Güç tasarrufu önerilir', age: const Duration(days: 1), message: false),
    row(6, 'com.whatsapp', 'Aile: Annem', 'Neredesiniz?', age: const Duration(minutes: 9), sender: 'Annem'),
    row(7, 'com.whatsapp', 'Aile (2 mesaj): Babam', '😂', age: const Duration(minutes: 8), sender: 'Babam',
        recalledAfter: const Duration(seconds: 14)),
    row(8, 'com.whatsapp', 'Aile: Annem', '📷 Çok güzel çıktı!', age: const Duration(minutes: 7), sender: 'Annem',
        image: '/none/photo.jpg'),
    row(9, 'com.whatsapp', 'Can', 'Dokuzda gelirim', age: const Duration(minutes: 20), earlier: 'Sekizde gelirim'),
    row(10, 'com.whatsapp', 'Can', 'Tamam, bekliyorum', age: const Duration(minutes: 19), sender: 'Siz', own: true,
        read: true),
    row(11, 'com.whatsapp', 'Aile: Babam', '🎤 Sesli mesaj (0:05)', age: const Duration(minutes: 6), sender: 'Babam',
        file: '/none/voice.opus', type: 'audio/ogg', recalledAfter: const Duration(seconds: 40)),
    {...row(12, 'com.android.shell', 'Kampanya', 'Bugüne özel indirim', age: const Duration(hours: 4), message: false), 'digestAt': 0},
    {
      ...row(13, 'com.android.shell', 'Fatura', 'Son ödeme günü yarın', age: const Duration(hours: 5), message: false),
      'remindAt': now.add(const Duration(days: 1)).millisecondsSinceEpoch,
    },
    row(14, 'com.android.shell', 'Aras Kargo', 'Gönderiniz dağıtıma çıktı. Teslimat kodu: 4821', age: const Duration(hours: 6),
        message: false),
    row(15, 'com.android.shell', 'MNG Kargo', 'Adresinizde bulunamadınız, teslim edilemedi', age: const Duration(hours: 7),
        message: false),
    row(16, 'com.garanti.cepsubesi', 'Garanti BBVA', 'MIGROS işyerinde 1.250,75 TL harcama yapıldı', age: Duration.zero,
        message: false),
    row(17, 'com.android.shell', 'Randevu', 'Bilgi: https://example.com/randevu, 0212 555 10 20', age: const Duration(hours: 8),
        message: false),
  ];

  // One that came from the other phone, whose name is as long as they get.
  notifications.insert(notifications.length - 1, {
    ...row(18, 'com.google.android.apps.messaging', 'Banka', 'Tek kullanımlık şifreniz: 482913', age: const Duration(hours: 9)),
    'isOtp': true,
    'extractedCode': '482913',
    'sourceDevice': 'Salondaki eski telefon, şarjda duran ola',
  });

  var backup = const <String, Object?>{};
  var bridge = const <String, Object?>{};

  setUp(() {
    SharedPreferences.setMockInitialValues({'appPickerDone': true, 'parcelsCard': true, 'spendingCard': true});
    backup = const {};
    bridge = const {'state': 'unpaired'};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      BridgeRepository.channel,
      (call) async => switch (call.method) {
        'available' => true,
        'choice' => {'apps': ['com.whatsapp']},
        'permissions' => {'SMS': false, 'CALLS': false, 'CONTACTS': false, 'BATTERY': false},
        _ => bridge,
      },
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      tools,
      (call) async => switch (call.method) {
        'mediaFolders' => {'com.whatsapp': true},
        'mediaLimit' => 0,
        'canReply' => true,
        'hiddenApps' => ['com.example.secret'],
        'autoBackup' => backup,
        'rules' => Rule.encode(rules),
        'digestTimes' => [540, 1080],
        'captureLog' => [
            {'at': ago(Duration.zero), 'packageName': 'com.whatsapp', 'outcome': 'KEPT'},
            {'at': ago(const Duration(minutes: 1)), 'packageName': 'com.android.shell', 'outcome': 'NOT_MONITORED'},
          ],
        'listenerWeek' => {
            'connected': true,
            'from': ago(const Duration(days: 7)),
            'upFor': 0.9871,
            'gaps': [
              for (var day = 1; day < 6; day++) [ago(Duration(days: day, hours: 3)), ago(Duration(days: day))],
            ],
          },
        _ => null,
      },
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'getAllNotifications':
          return notifications;
        case 'getStats':
          return {
            'totalCount': 5,
            'todayCount': 4,
            'weekCount': 5,
            'appCounts': {'com.android.shell': 2, 'com.whatsapp': 2, 'com.google.android.apps.messaging': 1},
            'dailyCounts': [
              {'date': ago(const Duration(days: 1)), 'count': 1},
              {'date': ago(Duration.zero), 'count': 4},
            ],
            'hourlyCounts': {9: 1, 14: 3},
          };
        case 'getMonitoredApps':
          return [
            {'packageName': 'com.whatsapp', 'appName': 'WhatsApp', 'isMonitored': true, 'notificationCount': 2},
            {'packageName': 'com.android.shell', 'appName': 'Shell', 'isMonitored': true, 'notificationCount': 2},
            {'packageName': 'com.android.chrome', 'appName': 'Chrome', 'isMonitored': false, 'notificationCount': 0},
          ];
        case 'getPhotoStorageStats':
          return {'count': 0, 'bytes': 0};
        case 'shredExpiredCodesNow':
          return 0;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(tools, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(BridgeRepository.channel, null);
  });

  Future<void> pumpScreen(
    WidgetTester tester,
    Widget screen,
    Brightness brightness, {
    ChatBook book = const ChatBook(),
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    final notificationProvider = NotificationProvider();
    final stats = StatsProvider();
    final apps = AppListProvider();
    final settings = SettingsProvider();
    final vault = VaultProvider();
    await notificationProvider.arrangeChats(book);
    await notificationProvider.fetchNotifications();
    await stats.fetchStats();
    await apps.fetchApps();
    await settings.loadSettings();
    await vault.load();

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: notificationProvider),
        ChangeNotifierProvider.value(value: stats),
        ChangeNotifierProvider.value(value: apps),
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: vault),
        ChangeNotifierProvider(create: (_) => AppRegistry()),
        ChangeNotifierProvider(create: (_) => ListenerStatusProvider()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> meetsAllGuidelines(WidgetTester tester) async {
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  }

  /// The guidelines only judge what is on screen. A check of the first
  /// screenful once passed a Settings page with an unreadable button further
  /// down, and scrolling instead leaves rows half under the pinned app bar,
  /// where they measure too small. So after the phone-sized check the window
  /// grows until the whole page fits, and everything is judged at once.
  Future<void> audit(WidgetTester tester) async {
    final handle = tester.ensureSemantics();
    await meetsAllGuidelines(tester);

    final page = find.byWidgetPredicate(
      (w) => w is Scrollable && axisDirectionToAxis(w.axisDirection) == Axis.vertical,
    );
    for (var grow = 0; grow < 3 && page.evaluate().isNotEmpty; grow++) {
      final hidden = tester.state<ScrollableState>(page.first).position.maxScrollExtent;
      if (hidden <= 0) break;
      final size = tester.view.physicalSize;
      tester.view.physicalSize = Size(size.width, size.height + (hidden + 1) * tester.view.devicePixelRatio);
      await tester.pumpAndSettle();
    }
    await meetsAllGuidelines(tester);
    handle.dispose();
  }

  final screens = <String, Widget Function()>{
    'Chats': () => const ConversationsScreen(),
    'A chat with a deleted message': () => const ConversationScreen(packageName: 'com.whatsapp', title: 'Mehmet'),
    'A group with an emoji, a deletion and a photo': () =>
        const ConversationScreen(packageName: 'com.whatsapp', title: 'Aile'),
    'A chat with an edited message and an answer': () =>
        const ConversationScreen(packageName: 'com.whatsapp', title: 'Can'),
    'A chat opened at the owner\'s answer': () =>
        const ConversationScreen(packageName: 'com.whatsapp', title: 'Can', messageId: 10),
    'A chat opened at one message': () =>
        const ConversationScreen(packageName: 'com.whatsapp', title: 'Mehmet', messageId: 2),
    'The photos of a chat': () => const ChatPhotosScreen(packageName: 'com.whatsapp', title: 'Aile'),
    'The gallery': () => const GalleryScreen(),
    'Downloaded media': () => const DownloadedMediaScreen(),
    'Rules': () => const RulesScreen(),
    'A rule': () => RuleEditorScreen(rule: rules.first, isNew: false),
    'A timed rule': () => RuleEditorScreen(rule: rules.last, isNew: false),
    'The digest': () => const DigestScreen(),
    'Why it was not kept': () => const CaptureLogScreen(),
    'Hidden apps': () => const HiddenAppsScreen(),
    'The automatic backup, off': () => const AutoBackupScreen(),
    'One app': () => const AppDetailScreen(packageName: 'com.whatsapp', appName: 'WhatsApp'),
    'What the bridge sends': () => BridgeAppsScreen(choice: const BridgeChoice(apps: {'com.whatsapp'}), onChanged: (_) {}),
    'A chat with a message from the other phone': () =>
        const ConversationScreen(packageName: 'com.google.android.apps.messaging', title: 'Banka'),
    'Notifications': () => const ArchiveScreen(),
    'Apps': () => const AppsScreen(),
    'Statistics': () => const StatisticsScreen(),
    'Settings': () => const SettingsScreen(),
    'The notifications-not-arriving banner': () => const Scaffold(
          body: Column(children: [ListenerDownBanner(), Expanded(child: SizedBox.expand())]),
        ),
  };

  final l10n = lookupAppLocalizations(const Locale('tr'));

  // Mehmet also writes from another number and is pinned, Can is out of sight.
  final mehmet = Conversation.keyFor('com.whatsapp', 'Mehmet');
  final arranged = const ChatBook()
      .merged(mehmet, Conversation.keyFor('com.google.android.apps.messaging', '444-0101'))
      .named(mehmet, 'Mehmet Usta')
      .withPinned(mehmet, true)
      .withHidden(Conversation.keyFor('com.whatsapp', 'Can'), true);

  for (final brightness in Brightness.values) {
    group('${brightness.name} theme', () {
      testWidgets('Arranged chats, and all that arranges them, pass the same checks', (tester) async {
        await pumpScreen(tester, const ConversationsScreen(), brightness, book: arranged);
        await tester.tap(find.text(l10n.chatsHiddenCount(1)));
        await tester.pumpAndSettle();
        expect(find.text('Can'), findsOneWidget);
        await audit(tester);

        await tester.longPress(find.text('Mehmet Usta'));
        await tester.pumpAndSettle();
        expect(find.text(l10n.chatSeparateAction), findsOneWidget);
        await meetsAllGuidelines(tester);
        await tester.tap(find.text(l10n.chatRenameAction));
        await tester.pumpAndSettle();
        expect(find.text(l10n.chatRenameHint('Mehmet')), findsOneWidget);
        await meetsAllGuidelines(tester);
        await tester.tap(find.text(l10n.cancelAction));
        await tester.pumpAndSettle();

        await tester.longPress(find.text('Mehmet Usta'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(l10n.chatMergeAction));
        await tester.pumpAndSettle();
        expect(find.byType(MergeChatScreen), findsOneWidget);
        await meetsAllGuidelines(tester);
      });

      testWidgets('A chat from two apps, and what was deleted in it, pass the same checks', (tester) async {
        await pumpScreen(
          tester,
          const ConversationScreen(packageName: 'com.whatsapp', title: 'Mehmet'),
          brightness,
          book: arranged,
        );
        await audit(tester);
        await tester.tap(find.byType(PopupMenuButton<VoidCallback>));
        await tester.pumpAndSettle();
        await meetsAllGuidelines(tester);
        await tester.tap(find.text('${l10n.chatDeletedMessages} (1)'));
        await tester.pumpAndSettle();
        await audit(tester);
      });

      testWidgets('What a search in a chat found passes the same checks', (tester) async {
        await pumpScreen(tester, const ConversationScreen(packageName: 'com.whatsapp', title: 'Aile'), brightness);
        await tester.tap(find.byTooltip(l10n.chatSearchAction));
        await tester.pumpAndSettle();
        await tester.enterText(find.descendant(of: find.byType(AppBar), matching: find.byType(TextField)), 'an');
        await tester.pumpAndSettle();
        expect(find.text(l10n.chatSearchCount(2)), findsOneWidget);
        await audit(tester);
      });

      testWidgets('What a search in the chat list found passes the same checks', (tester) async {
        await pumpScreen(tester, const ConversationsScreen(), brightness);
        await tester.enterText(find.byType(TextField), 'me');
        await tester.pumpAndSettle();
        await audit(tester);
      });

      testWidgets('The details of an edited message pass the same checks', (tester) async {
        await pumpScreen(tester, const ConversationScreen(packageName: 'com.whatsapp', title: 'Can'), brightness);
        await tester.tap(find.text('Dokuzda gelirim'));
        await tester.pumpAndSettle();
        expect(find.text('Sekizde gelirim'), findsOneWidget);
        await meetsAllGuidelines(tester);
      });

      testWidgets('What a search found in an edited message passes the same checks', (tester) async {
        await pumpScreen(tester, const ConversationScreen(packageName: 'com.whatsapp', title: 'Can'), brightness);
        await tester.tap(find.byTooltip(l10n.chatSearchAction));
        await tester.pumpAndSettle();
        await tester.enterText(find.descendant(of: find.byType(AppBar), matching: find.byType(TextField)), 'sekiz');
        await tester.pumpAndSettle();
        expect(find.text(l10n.editedBefore), findsOneWidget);
        await audit(tester);
      });

      testWidgets('The automatic backup, on and failed, passes the same checks', (tester) async {
        for (final failed in [false, true]) {
          backup = {'on': true, 'days': 7, 'folder': 'Yedekler', 'last': ago(Duration.zero), 'size': 48000, 'failed': failed};
          await pumpScreen(tester, AutoBackupScreen(key: UniqueKey()), brightness);
          expect(find.text(failed ? l10n.autoBackupFailed : l10n.autoBackupOn), findsOneWidget);
          await audit(tester);
        }
      });

      for (final (stage, state) in [
        ('not paired', {'state': 'unpaired', 'self': {'name': 'Evdeki Cihaz'}}),
        ('showing a code', {'state': 'waiting', 'code': '042917', 'until': ago(const Duration(minutes: -4))}),
        ('comparing', {'state': 'comparing', 'number': '118203'}),
        ('failed', {'state': 'failed', 'why': 'TAMPERED'}),
        ('paired', {
          'state': 'paired',
          'self': {'name': 'Cebimdeki'},
          'peer': {'name': 'Evdeki Cihaz', 'receives': false, 'battery': 9},
          'seen': ago(const Duration(hours: 3)),
        }),
      ]) {
        testWidgets('The Device Bridge, $stage, passes the same checks', (tester) async {
          bridge = state;
          // The light never rests: it stands still where the phone asks for no motion.
          tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
          addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
          await pumpScreen(tester, const BridgeScreen(), brightness);
          expect(find.byType(CircularProgressIndicator), findsNothing);
          await audit(tester);
          await tester.pumpWidget(const SizedBox());
        });
      }

      testWidgets('Picked notifications, a parcel and links pass the same checks', (tester) async {
        await pumpScreen(tester, const ArchiveScreen(), brightness);
        await tester.tap(find.textContaining(l10n.parcelNotDelivered));
        await tester.pumpAndSettle();
        await meetsAllGuidelines(tester);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.longPress(find.text('Akşam sekizde buluşuyor muyuz?'));
        await tester.pumpAndSettle();
        await meetsAllGuidelines(tester);
      });

      testWidgets('The links in a notification pass the same checks', (tester) async {
        await pumpScreen(
          tester,
          Scaffold(body: SingleChildScrollView(child: NotificationDetailSheet(notification: NotificationModel.fromMap(notifications.last)))),
          brightness,
        );
        expect(find.descendant(of: find.byType(LinkChips), matching: find.byType(ActionChip)), findsNWidgets(2));
        await audit(tester);
      });

      testWidgets('The details of a message pass the same checks', (tester) async {
        await pumpScreen(tester, const ArchiveScreen(), brightness);
        await tester.tap(find.text('Akşam sekizde buluşuyor muyuz?'));
        await tester.pumpAndSettle();
        expect(find.text(l10n.showInChatAction), findsOneWidget);
        await meetsAllGuidelines(tester);
      });

      for (final entry in screens.entries) {
        testWidgets('${entry.key} passes contrast, touch-target and label checks', (tester) async {
          await pumpScreen(tester, entry.value(), brightness);
          await audit(tester);
        });
      }
    });
  }
}
