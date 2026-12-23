import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../domain/models/conversation.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/notification_provider.dart';
import '../theme/app_tokens.dart';
import '../widgets/kept_picture.dart';

/// Every photo and sticker kept from one chat, the latest first. One whose
/// message was deleted by its sender is marked.
class ChatPhotosScreen extends StatelessWidget {
  final String packageName;
  final String title;

  const ChatPhotosScreen({super.key, required this.packageName, required this.title});

  static Future<void> open(BuildContext context, Conversation chat) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatPhotosScreen(packageName: chat.packageName, title: chat.title),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final chat = context.watch<NotificationProvider>().chatCalled(packageName, title);
    final photos = [...?chat?.messages.where((m) => m.hasImage)].reversed.toList();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              chat?.name ?? title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.titleMedium,
            ),
            Text(
              l10n.chatPhotoCount(photos.length),
              style: context.text.labelMedium?.copyWith(color: context.colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
      body: GridView.builder(
        padding: EdgeInsets.fromLTRB(
          Space.md,
          Space.sm,
          Space.md,
          Space.lg + MediaQuery.paddingOf(context).bottom,
        ),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 140,
          mainAxisSpacing: Space.sm,
          crossAxisSpacing: Space.sm,
        ),
        itemCount: photos.length,
        itemBuilder: (context, i) => Stack(
          fit: StackFit.expand,
          children: [
            KeptPictureButton(
              // The bubble in the chat underneath has the same picture: with one
              // tag for both, every photo would fly over when this opens.
              heroTag: 'photos-${photos[i].id}',
              picture: KeptPicture(notification: photos[i], height: double.infinity, cacheWidth: 420),
            ),
            if (photos[i].isRecalled)
              PositionedDirectional(
                end: Space.xs,
                bottom: Space.xs,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.all(Space.xs),
                    decoration: BoxDecoration(color: context.tokens.recalledContainer, shape: BoxShape.circle),
                    child: Icon(Icons.undo_rounded, size: 16, color: context.tokens.onRecalledContainer),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
