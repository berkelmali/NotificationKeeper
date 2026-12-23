import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/data/repositories/tools_repository.dart';
import 'package:app/domain/models/notification_model.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/providers/app_registry.dart';
import 'package:app/presentation/providers/notification_provider.dart';
import 'package:app/presentation/theme/app_theme.dart';
import 'package:app/presentation/widgets/missing_media_hint.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.example.notification_keeper/notifications');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Map<String, bool> folders;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    folders = {};
    messenger.setMockMethodCallHandler(channel, (call) async => call.method == 'getAllNotifications' ? <Object?>[] : null);
    messenger.setMockMethodCallHandler(ToolsRepository.channel, (call) async {
      if (call.method == 'mediaFolders') return folders;
      if (call.method == 'linkMediaFolder') {
        folders = {call.arguments['packageName'] as String: true};
        return true;
      }
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(ToolsRepository.channel, null);
  });

  NotificationModel message(String text, {String? image, Duration ago = Duration.zero}) => NotificationModel.fromMap({
        'id': 1,
        'packageName': 'com.whatsapp',
        'title': 'Efe',
        'content': text,
        'timestamp': DateTime.now().subtract(ago).millisecondsSinceEpoch,
        'imagePath': image,
      });

  Future<void> pump(WidgetTester tester, List<NotificationModel> messages, {String app = 'com.whatsapp'}) async {
    await tester.pumpWidget(MultiProvider(
      key: UniqueKey(),
      providers: [
        ChangeNotifierProvider(create: (_) => NotificationProvider()),
        ChangeNotifierProvider(create: (_) => AppRegistry()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: MissingMediaHint(packageName: app, messages: messages)),
      ),
    ));
    await tester.pumpAndSettle();
  }

  final pick = find.text('Pick the folder');

  testWidgets('a picture that is only named leads to the folder, and picking it ends that', (tester) async {
    await pump(tester, [message('💟 Bir çıkartma gönderdi')]);
    expect(pick, findsOneWidget);
    await tester.tap(pick);
    await tester.pumpAndSettle();
    expect(folders, {'com.whatsapp': true});
    expect(pick, findsNothing);
    await pump(tester, [message('💟 Bir çıkartma gönderdi')]);
    expect(pick, findsNothing);
  });

  testWidgets('nothing is said where nothing is missing, or can be had', (tester) async {
    await pump(tester, [message('📷 Fotoğraf', image: '/a.jpg'), message('Merhaba')]);
    expect(pick, findsNothing);
    await pump(tester, [message('📷 Fotoğraf', ago: const Duration(days: 3))]);
    expect(pick, findsNothing);
    await pump(tester, [message('📷 Fotoğraf')], app: 'org.thoughtcrime.securesms');
    expect(pick, findsNothing);
  });

  testWidgets('waved away, it stays away', (tester) async {
    await pump(tester, [message('📷 Fotoğraf')]);
    await tester.tap(find.text('No thanks'));
    await tester.pumpAndSettle();
    await pump(tester, [message('📷 Fotoğraf')]);
    expect(pick, findsNothing);
  });
}
