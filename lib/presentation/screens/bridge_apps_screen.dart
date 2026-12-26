import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../domain/models/bridge_state.dart';
import '../../domain/text/text_folding.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_list_provider.dart';
import '../providers/notification_provider.dart';
import '../theme/app_tokens.dart';
import '../widgets/app_card.dart';
import '../widgets/app_icon_widget.dart';

/// Whose notifications go to the other phone: only the apps that are ticked,
/// or all but those.
class BridgeAppsScreen extends StatefulWidget {
  final BridgeChoice choice;
  final ValueChanged<BridgeChoice> onChanged;

  const BridgeAppsScreen({super.key, required this.choice, required this.onChanged});

  static Future<void> open(BuildContext context, BridgeChoice choice, ValueChanged<BridgeChoice> onChanged) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => BridgeAppsScreen(choice: choice, onChanged: onChanged)));

  @override
  State<BridgeAppsScreen> createState() => _BridgeAppsScreenState();
}

class _BridgeAppsScreenState extends State<BridgeAppsScreen> {
  late BridgeChoice _choice = widget.choice;

  /// What was ticked in the other way of choosing, should it be gone back to.
  Set<String> _otherWay = const {};

  void _set(BridgeChoice choice) {
    setState(() => _choice = choice);
    widget.onChanged(choice);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final archive = context.watch<NotificationProvider>();
    final hidden = archive.hiddenShown ? const <String>{} : archive.hiddenApps;
    // Only what is kept here can go. The list does not move while it is ticked.
    final apps = context.watch<AppListProvider>().allApps.where((a) => a.isMonitored && !hidden.contains(a.packageName)).toList()
      ..sort((a, b) => foldText(a.appName).compareTo(foldText(b.appName)));
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant, height: 1.5);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.bridgeApps)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(Space.page, Space.sm, Space.page, Space.xl + MediaQuery.paddingOf(context).bottom),
        children: [
          Text(l10n.bridgeAppsIntro, style: context.text.bodyLarge),
          const SizedBox(height: Space.lg),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: true, label: Text(l10n.bridgeAppsOnly)),
                ButtonSegment(value: false, label: Text(l10n.bridgeAppsExcept)),
              ],
              selected: {_choice.onlyListed},
              // What was to go must not turn into what is not to, nor the other way round.
              onSelectionChanged: (mode) {
                final apps = _otherWay;
                _otherWay = _choice.apps;
                _set(_choice.copyWith(onlyListed: mode.first, apps: apps));
              },
            ),
          ),
          const SizedBox(height: Space.lg),
          if (apps.isEmpty)
            Text(l10n.bridgeAppsEmpty, style: context.text.bodyMedium)
          else
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: Space.xs),
              child: Column(
                children: [
                  for (final app in apps)
                    CheckboxListTile(
                      secondary: AppIconWidget(packageName: app.packageName, appName: app.appName, size: 40),
                      title: Text(app.appName),
                      value: _choice.apps.contains(app.packageName),
                      onChanged: (ticked) => _set(_choice.copyWith(apps: {
                        for (final other in _choice.apps)
                          if (other != app.packageName) other,
                        if (ticked ?? false) app.packageName,
                      })),
                    ),
                ],
              ),
            ),
          // Said whether there are any or not: that is behind the PIN too.
          if (!archive.hiddenShown) ...[
            const SizedBox(height: Space.md),
            Text(l10n.bridgeAppsHidden, style: muted),
          ],
        ],
      ),
    );
  }
}
