import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/providers/app_registry.dart';
import 'package:app/presentation/providers/notification_provider.dart';
import 'package:app/presentation/screens/downloaded_media_screen.dart';
import 'package:app/presentation/screens/gallery_screen.dart';
import 'package:app/presentation/theme/app_theme.dart';

/// What is kept besides text, shown in one place, and the switch that keeps it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const archive = MethodChannel('com.example.notification_keeper/notifications');
  const tools = MethodChannel('com.example.notification_keeper/tools');
  final l10n = lookupAppLocalizations(const Locale('en'));
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  var folders = <String, bool>{};

  Map<String, Object?> row(int id, String sender, {String? image, String? file, String? type, bool deleted = false}) => {
        'id': id,
        'packageName': 'com.whatsapp',
        'title': sender,
        'content': '🎤 Voice message',
        'timestamp': DateTime(2026, 12, 20, 12, id).millisecondsSinceEpoch,
        'category': 'msg',
        'isGroupSummary': false,
        'messagingUser': sender,
        'imagePath': image,
        'attachmentPath': file,
        'attachmentType': type,
        'attachmentName': file == null ? null : 'kept-$id',
        'recalledAt': deleted ? DateTime(2026, 12, 20, 13).millisecondsSinceEpoch : null,
      };

  var rows = <Map<String, Object?>>[];

  setUp(() {
    calls.clear();
    folders = {};
    rows = [
      row(1, 'Ayşe', image: '/none/a.jpg'),
      row(2, 'Mehmet', file: '/none/b.opus', type: 'audio/ogg', deleted: true),
      row(3, 'Can', image: '/none/c.jpg', file: '/none/c.mp4', type: 'video/mp4'),
      row(4, 'Zeynep'),
    ];
    messenger.setMockMethodCallHandler(archive, (call) async => call.method == 'getAllNotifications' ? rows : null);
    messenger.setMockMethodCallHandler(tools, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'mediaFolders':
          return folders;
        case 'linkMediaFolder':
          folders = {'com.whatsapp': true};
          return true;
        case 'unlinkMediaFolder':
          folders = {};
          return true;
        case 'play':
          return 4000;
        case 'deleteFiles':
          final ids = (call.arguments as Map)['ids'] as List;
          rows = [
            for (final r in rows)
              ids.contains(r['id']) ? {...r, 'imagePath': null, 'attachmentPath': null, 'attachmentType': null} : r,
          ];
          return true;
      }
      return true;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(archive, null);
    messenger.setMockMethodCallHandler(tools, null);
  });

  Future<void> pump(WidgetTester tester, Widget screen) async {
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

  Finder tile(String label) => find.bySemanticsLabel(label);

  testWidgets('shows what is kept, by kind', (tester) async {
    await pump(tester, const GalleryScreen());
    expect(tile('Photo, Ayşe'), findsOneWidget);
    expect(tile('Voice message, Mehmet, ${l10n.chatDeletedBySender}'), findsOneWidget);
    expect(tile('Video, Can'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Zeynep')), findsNothing);

    await tester.tap(find.text(l10n.galleryVideos));
    await tester.pumpAndSettle();
    expect(tile('Video, Can'), findsOneWidget);
    expect(tile('Photo, Ayşe'), findsNothing);

    await tester.ensureVisible(find.text(l10n.filterRecalled));
    await tester.pump();
    await tester.tap(find.text(l10n.filterRecalled));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('Mehmet')), findsOneWidget);
    expect(tile('Video, Can'), findsNothing);
  });

  testWidgets('a voice message plays and stops, a video opens elsewhere', (tester) async {
    await pump(tester, const GalleryScreen());
    final voice = find.bySemanticsLabel(RegExp('Mehmet'));
    await tester.tap(voice);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.stop_rounded), findsOneWidget);
    await tester.tap(voice);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.stop_rounded), findsNothing);
    await tester.tap(tile('Video, Can'));
    await tester.pumpAndSettle();
    expect(calls.map((c) => c.method), ['play', 'stopPlaying', 'openFile']);
    expect((calls.last.arguments as Map)['path'], '/none/c.mp4');
  });

  testWidgets('several are picked and deleted, and their messages stay', (tester) async {
    await pump(tester, const GalleryScreen());
    await tester.longPress(tile('Photo, Ayşe'));
    await tester.pumpAndSettle();
    await tester.tap(tile('Video, Can'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.selectedCount(2)), findsOneWidget);
    await tester.tap(find.byTooltip(l10n.deleteAction));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.deleteAction));
    await tester.pumpAndSettle();
    expect((calls.single.arguments as Map)['ids'], unorderedEquals([1, 3]));
    expect(tile('Photo, Ayşe'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Mehmet')), findsOneWidget);
    expect(find.text(l10n.galleryTitle), findsOneWidget);
  });

  testWidgets('a folder is picked and given back', (tester) async {
    await pump(tester, const DownloadedMediaScreen());
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(find.text(l10n.downloadedMediaOff), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text(l10n.downloadedMediaOn), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text(l10n.downloadedMediaOff), findsOneWidget);
  });

  testWidgets('a folder that can no longer be read says so', (tester) async {
    folders = {'com.whatsapp': false};
    await pump(tester, const DownloadedMediaScreen());
    expect(find.text(l10n.downloadedMediaLost), findsOneWidget);
  });
}
