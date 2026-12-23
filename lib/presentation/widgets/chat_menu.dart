import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../domain/models/conversation.dart';
import '../../domain/models/notification_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';
import '../screens/chat_photos_screen.dart';
import '../util/chat_transcript.dart';
import '../util/open_app.dart';
import 'app_icon_widget.dart';
import 'chat_arrange_sheet.dart';

/// Messages of a chat that can be seen on their own.
enum ChatExcerpt {
  deleted(Icons.undo_rounded),
  links(Icons.link_rounded);

  final IconData icon;

  const ChatExcerpt(this.icon);

  bool has(NotificationModel m) => switch (this) {
        deleted => m.isRecalled,
        links => m.hasLink,
      };

  String label(AppLocalizations l10n) => switch (this) {
        deleted => l10n.chatDeletedMessages,
        links => l10n.chatLinks,
      };
}

/// What can be done with a whole chat: see its photos, what was deleted in it
/// or its links, name or merge it, share it as text, and go to the apps it is
/// from.
class ChatMenu extends StatelessWidget {
  final Conversation chat;
  final ValueChanged<ChatExcerpt> onExcerpt;

  const ChatMenu({super.key, required this.chat, required this.onExcerpt});

  /// Shares the chat as a text file. The file only exists to be passed on and
  /// is cleaned up afterwards (ExportCleanup.kt).
  Future<void> _shareAsText(BuildContext context, String apps) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final text = chatTranscript(
      chat,
      apps: apps,
      l10n: l10n,
      locale: Localizations.localeOf(context).toString(),
    );
    try {
      final folder = Directory('${(await getTemporaryDirectory()).path}/exports');
      await folder.create(recursive: true);
      final file = File('${folder.path}/${chatFileName(chat.name)}');
      await file.writeAsString(text);
      await Share.shareXFiles([XFile(file.path, mimeType: 'text/plain')], subject: chat.name);
    } catch (e) {
      debugPrint('Sharing a chat failed: $e');
      messenger.showSnackBar(SnackBar(content: Text(l10n.chatShareFailed)));
    }
  }

  /// Somebody who looks for a deleted message and finds none may have opened the
  /// chat before it was deleted.
  static Future<void> _sayWhenSeen(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.chatNoneDeletedTitle),
        content: Text(l10n.chatNoneDeletedBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final apps = {for (final p in chat.packages) p: context.appLabel(p)};

    PopupMenuItem<VoidCallback> item(Widget icon, String label, VoidCallback action) =>
        PopupMenuItem(value: action, child: ListTile(leading: icon, title: Text(label)));

    return PopupMenuButton<VoidCallback>(
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        if (chat.photoCount case final photos when photos > 0)
          item(
            const Icon(Icons.photo_library_outlined),
            l10n.chatPhotoCount(photos),
            () => ChatPhotosScreen.open(context, chat),
          ),
        for (final excerpt in ChatExcerpt.values)
          if (chat.messages.where(excerpt.has).length case final count when count > 0)
            item(Icon(excerpt.icon), '${excerpt.label(l10n)} ($count)', () => onExcerpt(excerpt))
          else if (excerpt == ChatExcerpt.deleted)
            item(Icon(excerpt.icon), '${excerpt.label(l10n)} (0)', () => _sayWhenSeen(context)),
        item(const Icon(Icons.tune_rounded), l10n.chatArrangeAction, () => ChatArrangeSheet.show(context, chat)),
        item(
          const Icon(Icons.description_outlined),
          l10n.chatShareAction,
          () => _shareAsText(context, apps.values.join(', ')),
        ),
        for (final MapEntry(key: package, value: app) in apps.entries)
          item(
            AppIconWidget(packageName: package, size: 24),
            l10n.openAppAction(app),
            () => openApp(context, package),
          ),
      ],
    );
  }
}
