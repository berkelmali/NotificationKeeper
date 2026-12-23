import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/repositories/tools_repository.dart';
import '../../domain/apps/media_apps.dart';
import '../../domain/models/notification_model.dart';
import '../../domain/text/message_text.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';
import '../providers/notification_provider.dart';
import '../theme/app_tokens.dart';

/// Above a chat in which a photo, a sticker or a file is only named: the chat
/// app left it out of its notification. Where that can be had from the folder it
/// downloads to, this leads there. Said until it is done or waved away, once for
/// each app.
class MissingMediaHint extends StatefulWidget {
  final String packageName;
  final List<NotificationModel> messages;

  const MissingMediaHint({super.key, required this.packageName, required this.messages});

  @override
  State<MissingMediaHint> createState() => _MissingMediaHintState();
}

class _MissingMediaHintState extends State<MissingMediaHint> {
  static const _prefix = 'missingMediaHintDone_';

  /// What came in the last day is still looked for once the folder is picked.
  static const _lookBack = Duration(days: 1);

  final _tools = const ToolsRepository();
  bool _offer = false;
  bool _photosKept = true;

  @override
  void initState() {
    super.initState();
    if (mediaApps.contains(widget.packageName)) _ask();
  }

  Future<void> _ask() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('$_prefix${widget.packageName}') ?? false) return;
    _photosKept = prefs.getBool('capturePhotos') ?? true;
    final linked = (await _tools.mediaFolders()).containsKey(widget.packageName);
    if (mounted && !linked) setState(() => _offer = true);
  }

  Future<void> _pick() async {
    final notifications = context.read<NotificationProvider>();
    if (!await _tools.linkMediaFolder(widget.packageName)) return;
    if (mounted) setState(() => _offer = false);
    await notifications.fetchNotifications(silent: true);
  }

  Future<void> _dismiss() async {
    setState(() => _offer = false);
    await (await SharedPreferences.getInstance()).setBool('$_prefix${widget.packageName}', true);
  }

  bool get _isMissing {
    final since = DateTime.now().subtract(_lookBack).millisecondsSinceEpoch;
    return widget.messages.any(
      (m) =>
          m.timestamp >= since &&
          !m.isOwn &&
          !m.hasImage &&
          !m.hasFile &&
          announcesMedia(m.content ?? '') &&
          (_photosKept || !announcesPicture(m.content ?? '')),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_offer || !_isMissing) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    return Material(
      color: cs.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.lg, Space.md, Space.sm, Space.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.image_search_rounded, color: cs.onSecondaryContainer),
                const SizedBox(width: Space.md),
                Expanded(
                  child: Text(
                    l10n.missingMediaBody(context.appLabel(widget.packageName)),
                    style: context.text.bodyMedium?.copyWith(color: cs.onSecondaryContainer),
                  ),
                ),
              ],
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Wrap(
                spacing: Space.xs,
                children: [
                  TextButton(onPressed: _dismiss, child: Text(l10n.missingMediaDismiss)),
                  FilledButton(onPressed: _pick, child: Text(l10n.missingMediaPick)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
