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
  late Map<String, Object?> search;
  late List<MethodCall> calls;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    folders = {};
    calls = [];
    search = {'state': 'on', 'folder': 'Android/media/com.whatsapp', 'files': <Object?>[]};
    messenger.setMockMethodCallHandler(channel, (call) async => call.method == 'getAllNotifications' ? <Object?>[] : null);
    messenger.setMockMethodCallHandler(ToolsRepository.channel, (call) async {
      calls.add(call);
      if (call.method == 'mediaFolders') return folders;
      if (call.method == 'findMedia') return search;
      if (call.method == 'chooseMedia') return true;
      if (call.method == 'pickMedia') return false;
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
  });

  final searchAction = find.text('Find the picture or file');

  testWidgets('with the folder picked it leads to looking for the picture', (tester) async {
    folders = {'com.whatsapp': true};
    search['files'] = [
      {'id': 'a/IMG-1.jpg', 'name': 'IMG-1.jpg', 'at': 1790000000000},
    ];
    await pump(tester, [message('📷 Fotoğraf')]);
    expect(pick, findsNothing);
    await tester.tap(searchAction);
    await tester.pumpAndSettle();
    expect(find.textContaining('Which of these'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.insert_drive_file_outlined));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'chooseMedia');
    expect(calls.last.arguments, {'id': 1, 'file': 'a/IMG-1.jpg', 'name': 'IMG-1.jpg'});
    expect(find.textContaining('Which of these'), findsNothing);
  });

  testWidgets('where nothing was downloaded it says so, and a file of the phone will do', (tester) async {
    folders = {'com.whatsapp': true};
    await pump(tester, [message('📷 Fotoğraf')]);
    await tester.tap(searchAction);
    await tester.pumpAndSettle();
    expect(find.textContaining('has saved nothing for this message'), findsOneWidget);
    expect(find.text('Folder: Android/media/com.whatsapp'), findsOneWidget);
    await tester.ensureVisible(find.text('Choose from the phone'));
    await tester.tap(find.text('Choose from the phone'));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'pickMedia');
    expect(find.textContaining('could not be read'), findsOneWidget);
  });

  testWidgets('a folder that can no longer be read is to be picked again', (tester) async {
    folders = {'com.whatsapp': false};
    await pump(tester, [message('📷 Fotoğraf')]);
    expect(pick, findsOneWidget);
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
