import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/repositories/tools_repository.dart';
import '../../domain/apps/media_apps.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';
import '../providers/notification_provider.dart';
import '../theme/app_tokens.dart';
import '../widgets/app_card.dart';
import '../widgets/app_icon_widget.dart';

/// Where the user lets this app take copies of what a chat app downloads:
/// videos, voice messages and documents are in no notification.
class DownloadedMediaScreen extends StatefulWidget {
  const DownloadedMediaScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DownloadedMediaScreen()));

  @override
  State<DownloadedMediaScreen> createState() => _DownloadedMediaScreenState();
}

class _DownloadedMediaScreenState extends State<DownloadedMediaScreen> {
  final _tools = const ToolsRepository();
  Map<String, bool>? _folders;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final folders = await _tools.mediaFolders();
    if (mounted) setState(() => _folders = folders);
  }

  Future<void> _set(String packageName, bool on) async {
    final notifications = context.read<NotificationProvider>();
    if (on) {
      if (await _tools.linkMediaFolder(packageName)) await notifications.fetchNotifications(silent: true);
    } else {
      await _tools.unlinkMediaFolder(packageName);
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    final registry = context.watch<AppRegistry>();
    registry.ensureAll(mediaApps);
    final folders = _folders;
    final seen = context.read<NotificationProvider>().allNotifications.map((n) => n.packageName).toSet();
    final apps = [
      for (final app in mediaApps)
        if ((registry.identityOf(app)?.installed ?? false) || seen.contains(app) || (folders?.containsKey(app) ?? false))
          app,
    ];

    Widget step(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: Space.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: cs.primary),
              const SizedBox(width: Space.md),
              Expanded(child: Text(text, style: context.text.bodyMedium)),
            ],
          ),
        );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.downloadedMediaTitle)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          Space.page,
          Space.sm,
          Space.page,
          Space.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Text(l10n.downloadedMediaIntro, style: context.text.bodyLarge),
          const SizedBox(height: Space.lg),
          if (folders != null)
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: Space.xs),
              child: apps.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(Space.lg),
                      child: Text(l10n.downloadedMediaNoApps, style: context.text.bodyMedium),
                    )
                  : Column(
                      children: [
                        for (final app in apps)
                          SwitchListTile(
                            secondary: AppIconWidget(packageName: app, size: 40),
                            title: Text(context.appLabel(app)),
                            subtitle: Text(
                              switch (folders[app]) {
                                null => l10n.downloadedMediaOff,
                                true => l10n.downloadedMediaOn,
                                false => l10n.downloadedMediaLost,
                              },
                              style: folders[app] == false ? TextStyle(color: cs.error) : null,
                            ),
                            value: folders[app] ?? false,
                            onChanged: (on) => _set(app, on),
                          ),
                      ],
                    ),
            ),
          const SizedBox(height: Space.sm),
          step(Icons.folder_open_rounded, l10n.downloadedMediaStepFolder),
          step(Icons.download_for_offline_outlined, l10n.downloadedMediaStepAuto),
          step(Icons.schedule_rounded, l10n.downloadedMediaStepTime),
          step(Icons.lock_outline_rounded, l10n.downloadedMediaStepPrivate),
        ],
      ),
    );
  }
}
