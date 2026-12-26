import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../data/repositories/tools_repository.dart';
import '../../domain/models/notification_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';
import '../providers/notification_provider.dart';
import '../theme/app_tokens.dart';
import '../util/kept_media.dart';
import '../widgets/date_header.dart';
import '../widgets/kept_file_tile.dart';
import '../widgets/kept_picture.dart';

enum _Kind { all, photos, videos, files, deleted }

/// Every photo, video, voice message and document kept, from every app, by
/// month. A long press picks several, to save, share or delete them at once.
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const GalleryScreen()));

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  var _kind = _Kind.all;
  final _picked = <int>{};

  bool _fits(NotificationModel n) => switch (_kind) {
        _Kind.all => true,
        _Kind.photos => n.hasImage && !n.isVideo,
        _Kind.videos => n.isVideo,
        _Kind.files => n.hasFile && !n.isVideo,
        _Kind.deleted => n.isRecalled,
      };

  void _tap(NotificationModel n) {
    if (_picked.isEmpty) {
      openKept(context, n, heroTag: 'gallery-${n.id}');
    } else {
      _toggle(n);
    }
  }

  void _toggle(NotificationModel n) => setState(() => _picked.remove(n.id) || _picked.add(n.id));

  Future<void> _delete(NotificationProvider provider, List<NotificationModel> picked) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.galleryDeleteTitle(picked.length)),
        content: Text(l10n.galleryDeleteBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancelAction)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: ctx.colors.error),
            child: Text(l10n.deleteAction),
          ),
        ],
      ),
    );
    if (sure != true) return;
    await const ToolsRepository().deleteFiles(picked.map((n) => n.id));
    await provider.fetchNotifications(silent: true);
    if (mounted) setState(_picked.clear);
    messenger.showSnackBar(SnackBar(content: Text(l10n.galleryDeleted(picked.length))));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    final provider = context.watch<NotificationProvider>();
    final all = provider.allNotifications.where((n) => n.hasImage || n.hasFile).toList();
    final shown = all.where(_fits).toList();
    final picked = all.where((n) => _picked.contains(n.id)).toList();
    final month = DateFormat.yMMMM(Localizations.localeOf(context).toString());

    final months = <String, List<NotificationModel>>{};
    for (final n in shown) {
      (months[month.format(DateTime.fromMillisecondsSinceEpoch(n.timestamp))] ??= []).add(n);
    }

    return PopScope(
      canPop: _picked.isEmpty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(_picked.clear);
      },
      child: Scaffold(
        appBar: picked.isEmpty
            ? AppBar(title: Text(l10n.galleryTitle))
            : AppBar(
                backgroundColor: cs.secondaryContainer,
                foregroundColor: cs.onSecondaryContainer,
                leading: IconButton(
                  tooltip: l10n.closeAction,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => setState(_picked.clear),
                ),
                title: Text(l10n.selectedCount(picked.length)),
                actions: [
                  IconButton(
                    tooltip: l10n.fileSaveAction,
                    icon: const Icon(Icons.download_rounded),
                    onPressed: () => saveKept(context, picked),
                  ),
                  IconButton(
                    tooltip: l10n.shareAction,
                    icon: const Icon(Icons.share_rounded),
                    onPressed: () => shareKept(picked),
                  ),
                  IconButton(
                    tooltip: l10n.deleteAction,
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () => _delete(provider, picked),
                  ),
                ],
              ),
        body: Column(
          children: [
            SizedBox(
              height: 64,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: Space.page, vertical: Space.sm),
                children: [
                  for (final (kind, label) in [
                    (_Kind.all, l10n.filterAll),
                    (_Kind.photos, l10n.filterPhotos),
                    (_Kind.videos, l10n.galleryVideos),
                    (_Kind.files, l10n.galleryFiles),
                    (_Kind.deleted, l10n.filterRecalled),
                  ]) ...[
                    ChoiceChip(
                      label: Text(label),
                      selected: _kind == kind,
                      onSelected: (_) => setState(() => _kind = kind),
                    ),
                    const SizedBox(width: Space.sm),
                  ],
                ],
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(Space.xxl),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.photo_library_outlined, size: 48, color: cs.onSurfaceVariant),
                            const SizedBox(height: Space.lg),
                            Text(
                              l10n.galleryEmpty,
                              textAlign: TextAlign.center,
                              style: context.text.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    )
                  : CustomScrollView(
                      slivers: [
                        for (final MapEntry(key: name, value: items) in months.entries) ...[
                          SliverToBoxAdapter(child: DateHeader(label: name)),
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: Space.md),
                            sliver: SliverGrid.builder(
                              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 140,
                                mainAxisSpacing: Space.sm,
                                crossAxisSpacing: Space.sm,
                              ),
                              itemCount: items.length,
                              itemBuilder: (context, i) => _Tile(
                                notification: items[i],
                                picked: _picked.contains(items[i].id),
                                onTap: () => _tap(items[i]),
                                onLongPress: () => _toggle(items[i]),
                              ),
                            ),
                          ),
                        ],
                        SliverToBoxAdapter(
                          child: SizedBox(height: Space.lg + MediaQuery.paddingOf(context).bottom),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final NotificationModel notification;
  final bool picked;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _Tile({required this.notification, required this.picked, required this.onTap, required this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    final what = n.hasFile
        ? KeptFileTile.labelOf(n, l10n)
        : n.hasSeeThroughImage
            ? l10n.chatSticker
            : l10n.chatPhoto;
    final who = n.messagingUser ?? n.title ?? context.appLabel(n.packageName);

    return Semantics(
      button: true,
      selected: picked,
      label: '$what, $who${n.isRecalled ? ', ${l10n.chatDeletedBySender}' : ''}',
      onTap: onTap,
      onLongPress: onLongPress,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (n.hasImage)
              Hero(
                tag: 'gallery-${n.id}',
                child: KeptPicture(notification: n, height: double.infinity, cacheWidth: 420),
              )
            else
              ListenableBuilder(
                listenable: KeptSound.instance,
                builder: (context, _) => Container(
                  padding: const EdgeInsets.all(Space.sm),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(Radii.md),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        KeptSound.instance.isPlaying(n.attachmentPath!) ? Icons.stop_rounded : KeptFileTile.iconOf(n),
                        color: cs.primary,
                        size: 32,
                      ),
                      const SizedBox(height: Space.xs),
                      Flexible(
                        child: Text(
                          n.isSound ? who : what,
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.labelMedium?.copyWith(color: cs.onSurface),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (n.isVideo && n.hasImage) const PlayMark(),
            if (n.isRecalled)
              PositionedDirectional(
                end: Space.xs,
                bottom: Space.xs,
                child: Container(
                  padding: const EdgeInsets.all(Space.xs),
                  decoration: BoxDecoration(color: context.tokens.recalledContainer, shape: BoxShape.circle),
                  child: Icon(Icons.undo_rounded, size: 16, color: context.tokens.onRecalledContainer),
                ),
              ),
            if (picked)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.32),
                  border: Border.all(color: cs.primary, width: 3),
                  borderRadius: BorderRadius.circular(Radii.md),
                ),
                child: Align(
                  alignment: AlignmentDirectional.topStart,
                  child: Padding(
                    padding: const EdgeInsets.all(Space.xs),
                    child: Icon(Icons.check_circle_rounded, color: cs.primaryContainer),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
