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
import 'find_media_sheet.dart';

/// Above a chat in which a photo, a sticker or a file is only named: the chat
/// app left it out of its notification. Where that can be had from the folder it
/// downloads to, this leads there. With the folder picked and a picture still
/// missing, it leads to looking for it. Each is said until waved away, once for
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
  static const _searchPrefix = 'missingMediaSearchDone_';

  /// What came in the last day is still looked for once the folder is picked.
  static const _lookBack = Duration(days: 1);

  final _tools = const ToolsRepository();
  bool _offer = false;
  bool _linked = false;
  bool _photosKept = true;

  @override
  void initState() {
    super.initState();
    if (mediaApps.contains(widget.packageName)) _ask();
  }

  Future<void> _ask() async {
    final prefs = await SharedPreferences.getInstance();
    _photosKept = prefs.getBool('capturePhotos') ?? true;
    // A folder that can no longer be read has to be picked again.
    final linked = (await _tools.mediaFolders())[widget.packageName] ?? false;
    final waved = prefs.getBool(_key(linked)) ?? false;
    if (!mounted) return;
    setState(() {
      _linked = linked;
      _offer = !waved;
    });
  }

  String _key(bool linked) => '${linked ? _searchPrefix : _prefix}${widget.packageName}';

  Future<void> _find() async {
    final missing = _missing;
    if (missing != null) await FindMediaSheet.show(context, missing);
  }

  Future<void> _pick() async {
    final notifications = context.read<NotificationProvider>();
    if (!await _tools.linkMediaFolder(widget.packageName)) return;
    await notifications.fetchNotifications(silent: true);
    await _ask();
  }

  Future<void> _dismiss() async {
    setState(() => _offer = false);
    await (await SharedPreferences.getInstance()).setBool(_key(_linked), true);
  }

  /// The newest message without what it brought.
  NotificationModel? get _missing {
    final since = DateTime.now().subtract(_lookBack).millisecondsSinceEpoch;
    return widget.messages.where(
      (m) =>
          m.timestamp >= since &&
          !m.isOwn &&
          // Its file is on the other phone.
          m.sourceDevice == null &&
          !m.hasImage &&
          !m.hasFile &&
          announcesMedia(m.content ?? '') &&
          (_photosKept || !announcesPicture(m.content ?? '')),
    ).fold(null, (newest, m) => newest == null || m.timestamp > newest.timestamp ? m : newest);
  }

  @override
  Widget build(BuildContext context) {
    if (!_offer || _missing == null) return const SizedBox.shrink();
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
                    _linked ? l10n.findMediaHint : l10n.missingMediaBody(context.appLabel(widget.packageName)),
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
                  FilledButton(
                    onPressed: _linked ? _find : _pick,
                    child: Text(_linked ? l10n.findMediaAction : l10n.missingMediaPick),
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
