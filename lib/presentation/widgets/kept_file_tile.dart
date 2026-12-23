import 'package:flutter/material.dart';
import '../../domain/models/notification_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../theme/app_tokens.dart';
import '../util/kept_media.dart';

/// A voice message to play, or a document to open. A video without a picture of
/// it looks like a document.
class KeptFileTile extends StatelessWidget {
  final NotificationModel notification;

  const KeptFileTile({super.key, required this.notification});

  static IconData iconOf(NotificationModel n) => n.isSound
      ? Icons.play_arrow_rounded
      : n.isVideo
          ? Icons.play_circle_outline_rounded
          : Icons.description_outlined;

  static String labelOf(NotificationModel n, AppLocalizations l10n) =>
      n.isSound ? l10n.fileVoice : n.isVideo ? l10n.chatVideo : n.attachmentName ?? l10n.fileDocument;

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    final sound = KeptSound.instance;
    return ListenableBuilder(
      listenable: sound,
      builder: (context, _) {
        final playing = n.isSound && sound.isPlaying(n.attachmentPath!);
        return Semantics(
          button: true,
          child: Material(
            color: cs.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(Radii.md),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => openKept(context, n, heroTag: ''),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48, minWidth: 180),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.md, vertical: Space.sm),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(playing ? Icons.stop_rounded : iconOf(n), color: cs.primary),
                      const SizedBox(width: Space.sm),
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              playing ? l10n.filePlaying : labelOf(n, l10n),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.bodyMedium?.copyWith(color: cs.onSurface),
                            ),
                            if (playing)
                              Padding(
                                padding: const EdgeInsets.only(top: Space.xs),
                                child: TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0, end: 1),
                                  duration: sound.length,
                                  builder: (_, value, _) => LinearProgressIndicator(value: value),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
