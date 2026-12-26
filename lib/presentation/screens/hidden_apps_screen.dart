import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_list_provider.dart';
import '../providers/app_registry.dart';
import '../providers/notification_provider.dart';
import '../providers/stats_provider.dart';
import '../theme/app_tokens.dart';
import '../widgets/app_card.dart';
import '../widgets/app_icon_widget.dart';

/// Which apps are shown nowhere until the PIN is entered for them. Whoever
/// opens this has just entered it.
class HiddenAppsScreen extends StatefulWidget {
  const HiddenAppsScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const HiddenAppsScreen()));

  @override
  State<HiddenAppsScreen> createState() => _HiddenAppsScreenState();
}

class _HiddenAppsScreenState extends State<HiddenAppsScreen> {
  /// Worked out once: a row must not jump away from the finger that taps it.
  late final List<String> _apps = _choices();

  List<String> _choices() {
    final archive = context.read<NotificationProvider>();
    final hidden = archive.hiddenApps;
    final registry = context.read<AppRegistry>();
    final apps = {
      ...hidden,
      ...archive.countByApp.keys,
      for (final app in context.read<AppListProvider>().allApps)
        if (app.isMonitored) app.packageName,
    }.toList();
    int first(String app) => hidden.contains(app) ? 0 : 1;
    return apps
      ..sort((a, b) {
        final byHidden = first(a).compareTo(first(b));
        return byHidden != 0
            ? byHidden
            : registry.labelFor(a).toLowerCase().compareTo(registry.labelFor(b).toLowerCase());
      });
  }

  Future<void> _set(String app, bool hide) async {
    final stats = context.read<StatsProvider>();
    final archive = context.read<NotificationProvider>();
    await archive.setHiddenApps({
      for (final a in archive.hiddenApps)
        if (a != app) a,
      if (hide) app,
    });
    await stats.fetchStats();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final archive = context.watch<NotificationProvider>();
    context.watch<AppRegistry>().ensureAll(_apps);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.hiddenAppsTitle)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(Space.page, Space.sm, Space.page, Space.xl + MediaQuery.paddingOf(context).bottom),
        children: [
          Text(l10n.hiddenAppsIntro, style: context.text.bodyLarge),
          const SizedBox(height: Space.lg),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: Space.xs),
            child: SwitchListTile(
              title: Text(l10n.hiddenAppsShow),
              subtitle: Text(l10n.hiddenAppsShowSubtitle),
              value: archive.hiddenShown,
              onChanged: archive.hiddenApps.isEmpty ? null : archive.showHidden,
            ),
          ),
          const SizedBox(height: Space.md),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: Space.xs),
            child: Column(
              children: [
                for (final app in _apps)
                  CheckboxListTile(
                    secondary: AppIconWidget(packageName: app, size: 40),
                    title: Text(context.appLabel(app)),
                    value: archive.hiddenApps.contains(app),
                    onChanged: (hide) => _set(app, hide ?? false),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Space.md),
          Text(l10n.hiddenAppsLimits, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
        ],
      ),
    );
  }
}
