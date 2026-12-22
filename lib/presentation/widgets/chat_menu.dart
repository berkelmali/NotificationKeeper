import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../domain/models/conversation.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';
import '../screens/chat_photos_screen.dart';
import '../util/chat_transcript.dart';
import '../util/open_app.dart';
import 'app_icon_widget.dart';

/// What can be done with a whole chat: see its photos, share it as text, and go
/// to the app it is from.
class ChatMenu extends StatelessWidget {
  final Conversation chat;

  const ChatMenu({super.key, required this.chat});

  /// Shares the chat as a text file. The file only exists to be passed on and
  /// is cleaned up afterwards (ExportCleanup.kt).
  Future<void> _shareAsText(BuildContext context, String app) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final text = chatTranscript(
      chat,
      app: app,
      l10n: l10n,
      locale: Localizations.localeOf(context).toString(),
    );
    try {
      final folder = Directory('${(await getTemporaryDirectory()).path}/exports');
      await folder.create(recursive: true);
      final file = File('${folder.path}/${chatFileName(chat.title)}');
      await file.writeAsString(text);
      await Share.shareXFiles([XFile(file.path, mimeType: 'text/plain')], subject: chat.title);
    } catch (e) {
      debugPrint('Sharing a chat failed: $e');
      messenger.showSnackBar(SnackBar(content: Text(l10n.chatShareFailed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final app = context.appLabel(chat.packageName);
    final photos = chat.photoCount;
    return PopupMenuButton<VoidCallback>(
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        if (photos > 0)
          PopupMenuItem(
            value: () => ChatPhotosScreen.open(context, chat),
            child: ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(l10n.chatPhotoCount(photos)),
            ),
          ),
        PopupMenuItem(
          value: () => _shareAsText(context, app),
          child: ListTile(leading: const Icon(Icons.description_outlined), title: Text(l10n.chatShareAction)),
        ),
        PopupMenuItem(
          value: () => openApp(context, chat.packageName),
          child: ListTile(
            leading: AppIconWidget(packageName: chat.packageName, size: 24),
            title: Text(l10n.openAppAction(app)),
          ),
        ),
      ],
    );
  }
}
