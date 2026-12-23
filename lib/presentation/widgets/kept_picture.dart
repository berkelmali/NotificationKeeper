import 'dart:io';
import 'package:flutter/material.dart';
import '../../domain/models/notification_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../theme/app_tokens.dart';
import '../util/kept_media.dart';

/// A picture the photo vault kept, drawn the same way everywhere. A photo fills
/// its frame, cropped at the edges; a see-through picture - a sticker - is
/// shown whole, or its ears and feet would be cut off. A file that is no longer
/// there leaves a mark rather than an empty message.
class KeptPicture extends StatelessWidget {
  final NotificationModel notification;
  final double width;
  final double height;
  final int cacheWidth;

  const KeptPicture({
    super.key,
    required this.notification,
    this.width = double.infinity,
    required this.height,
    this.cacheWidth = 720,
  });

  @override
  Widget build(BuildContext context) {
    final whole = notification.hasSeeThroughImage;
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.md),
      child: Image.file(
        File(notification.imagePath!),
        width: whole ? null : width,
        height: height,
        fit: whole ? BoxFit.contain : BoxFit.cover,
        cacheWidth: cacheWidth,
        errorBuilder: (context, error, stackTrace) => Container(
          width: whole ? height : width,
          height: height,
          alignment: Alignment.center,
          color: context.colors.surfaceContainerHighest,
          child: Icon(Icons.broken_image_outlined, color: context.colors.onSurfaceVariant),
        ),
      ),
    );
  }
}

/// Over the picture of a video.
class PlayMark extends StatelessWidget {
  const PlayMark({super.key});

  @override
  Widget build(BuildContext context) => const Center(
        child: DecoratedBox(
          decoration: BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
          child: Padding(
            padding: EdgeInsets.all(Space.sm),
            child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 28),
          ),
        ),
      );
}

/// A [KeptPicture] that opens full screen when tapped, where it zooms, can be
/// shared, and says when the sender deleted the message. A video plays.
class KeptPictureButton extends StatelessWidget {
  final KeptPicture picture;

  /// What the picture flies to the full screen by. A second place that shows the
  /// same pictures needs tags of its own: the picture would fly there instead.
  final String? heroTag;

  const KeptPictureButton({super.key, required this.picture, this.heroTag});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final n = picture.notification;
    final tag = heroTag ?? 'photo-${n.id}';
    void open() => openKept(context, n, heroTag: tag);
    return Semantics(
      button: true,
      image: true,
      label: n.isVideo
          ? l10n.chatVideo
          : n.hasSeeThroughImage
              ? l10n.chatSticker
              : l10n.chatPhoto,
      onTap: open,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: open,
        child: n.isVideo
            ? Stack(alignment: Alignment.center, children: [picture, const PlayMark()])
            : Hero(tag: tag, child: picture),
      ),
    );
  }
}
