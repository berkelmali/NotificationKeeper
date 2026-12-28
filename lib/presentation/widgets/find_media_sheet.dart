import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../data/repositories/tools_repository.dart';
import '../../domain/apps/media_apps.dart';
import '../../domain/models/notification_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';
import '../providers/notification_provider.dart';
import '../theme/app_tokens.dart';
import '../util/open_app.dart';

/// Looks for the photo, sticker or file a message only names. It says what
/// stands in the way, lets the user point at the right one, and as a last resort
/// takes any file from the phone.
class FindMediaSheet extends StatefulWidget {
  final NotificationModel message;

  const FindMediaSheet({super.key, required this.message});

  static Future<void> show(BuildContext context, NotificationModel message) {
    final provider = context.read<NotificationProvider>();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => ChangeNotifierProvider.value(value: provider, child: FindMediaSheet(message: message)),
    );
  }

  @override
  State<FindMediaSheet> createState() => _FindMediaSheetState();
}

class _FindMediaSheetState extends State<FindMediaSheet> {
  final _tools = const ToolsRepository();
  final _previews = <String, Future<Uint8List?>>{};
  MediaSearch? _search;
  bool _busy = true;
  bool _failed = false;

  NotificationModel get _message => widget.message;

  @override
  void initState() {
    super.initState();
    _look();
  }

  Future<void> _look() async {
    if (!_busy) setState(() => _busy = true);
    final search = await _tools.findMedia(_message.id);
    if (!mounted) return;
    if (search?.state == MediaSearchState.found) return _done();
    setState(() {
      _search = search;
      _busy = false;
    });
  }

  Future<void> _done() async {
    final navigator = Navigator.of(context);
    await context.read<NotificationProvider>().fetchNotifications(silent: true);
    if (mounted) navigator.pop();
  }

  /// [keep] says whether the file is kept now, or null when none was chosen.
  Future<void> _take(Future<bool?> Function() keep) async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    final kept = await keep();
    if (!mounted) return;
    if (kept ?? false) return _done();
    setState(() {
      _busy = false;
      _failed = kept == false;
    });
  }

  Future<void> _pickFolder() async {
    if (await _tools.linkMediaFolder(_message.packageName) && mounted) await _look();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    final app = context.appLabel(_message.packageName);
    final search = _search;
    final files = search?.files ?? const <MediaCandidate>[];
    final hasFolder = mediaApps.contains(_message.packageName);
    final isOn = search?.state == MediaSearchState.on;

    final text = !hasFolder || search == null
        ? l10n.findMediaNoFolder(app)
        : switch (search.state) {
            MediaSearchState.lost => l10n.downloadedMediaLost,
            MediaSearchState.on when files.isEmpty => l10n.findMediaNothing(app),
            MediaSearchState.on => l10n.findMediaChoose,
            _ => l10n.missingMediaBody(app),
          };

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.xl + MediaQuery.paddingOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.findMediaAction, style: context.text.titleLarge),
          const SizedBox(height: Space.md),
          if (_busy)
            const Padding(
              padding: EdgeInsets.all(Space.xl),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            Text(text, style: context.text.bodyLarge),
            if (isOn && search?.folder != null) ...[
              const SizedBox(height: Space.sm),
              Text(
                l10n.findMediaFolder(search!.folder!),
                style: context.text.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
            if (_failed) ...[
              const SizedBox(height: Space.sm),
              Text(l10n.findMediaFailed, style: context.text.bodyMedium?.copyWith(color: cs.error)),
            ],
            const SizedBox(height: Space.lg),
            if (files.isNotEmpty) ...[
              GridView.extent(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                maxCrossAxisExtent: 130,
                mainAxisSpacing: Space.sm,
                crossAxisSpacing: Space.sm,
                childAspectRatio: 0.8,
                children: [for (final file in files) _candidate(file)],
              ),
              const SizedBox(height: Space.lg),
            ],
            if (hasFolder && isOn && files.isEmpty) ...[
              FilledButton.icon(
                onPressed: () => openApp(context, _message.packageName),
                icon: const Icon(Icons.open_in_new_rounded),
                label: Text(l10n.openAppAction(app)),
              ),
              const SizedBox(height: Space.sm),
            ],
            if (hasFolder && isOn) ...[
              OutlinedButton.icon(
                onPressed: _look,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(l10n.findMediaAgain),
              ),
              const SizedBox(height: Space.sm),
            ],
            if (hasFolder) ...[
              if (isOn)
                TextButton(onPressed: _pickFolder, child: Text(l10n.findMediaOtherFolder))
              else
                FilledButton(onPressed: _pickFolder, child: Text(l10n.missingMediaPick)),
              const SizedBox(height: Space.sm),
            ],
            OutlinedButton.icon(
              onPressed: () => _take(() => _tools.pickMedia(_message.id)),
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(l10n.findMediaFromPhone),
            ),
          ],
        ],
      ),
    );
  }

  Widget _candidate(MediaCandidate file) {
    final cs = context.colors;
    final at = DateFormat.MMMd(Localizations.localeOf(context).toString()).add_Hm().format(file.at);
    void choose() => _take(() => _tools.chooseMedia(_message.id, file));
    return Semantics(
      button: true,
      onTap: choose,
      label: '$at, ${file.name}',
      excludeSemantics: true,
      child: Material(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(Radii.md),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: choose,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: FutureBuilder(
                  future: _previews[file.id] ??= _tools.mediaPreview(_message.packageName, file.id),
                  builder: (_, preview) => preview.data == null
                      ? Icon(Icons.insert_drive_file_outlined, color: cs.onSurfaceVariant)
                      : Image.memory(preview.data!, fit: BoxFit.cover),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(Space.xs),
                child: Text(
                  at,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: context.text.labelMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
