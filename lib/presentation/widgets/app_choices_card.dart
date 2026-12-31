import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/repositories/tools_repository.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/settings_provider.dart';
import '../theme/app_tokens.dart';
import 'app_card.dart';
import 'settings_tile.dart';

/// What is kept of one app alone, and for how long.
class AppChoicesCard extends StatefulWidget {
  final String packageName;

  const AppChoicesCard({super.key, required this.packageName});

  @override
  State<AppChoicesCard> createState() => _AppChoicesCardState();
}

class _AppChoicesCardState extends State<AppChoicesCard> {
  static const _tools = ToolsRepository();
  AppChoice _choice = const AppChoice();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final choices = await _tools.appChoices();
    if (mounted) setState(() => _choice = choices[widget.packageName] ?? const AppChoice());
  }

  /// Shown at once, and as it really is if it could not be saved.
  Future<void> _set(AppChoice choice, Future<bool> Function() save) async {
    setState(() => _choice = choice);
    if (!await save()) await _load();
  }

  static String _period(AppLocalizations l10n, int days) => days == 0 ? l10n.keepForever : l10n.keepDays(days);

  Future<void> _pickPeriod(int forAll) async {
    final l10n = AppLocalizations.of(context)!;
    final picked = await showDialog<(int?,)>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.appRetentionTitle),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, Space.sm),
            child: Text(l10n.appRetentionExplained, style: ctx.text.bodyMedium),
          ),
          for (final days in const [null, 1, 7, 30, 90, 0])
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: Text(days == null ? l10n.appRetentionLikeAll(_period(l10n, forAll)) : _period(l10n, days)),
              selected: days == _choice.retentionDays,
              trailing: days == _choice.retentionDays ? const Icon(Icons.check_rounded) : null,
              onTap: () => Navigator.pop(ctx, (days,)),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    final (days,) = picked;
    await _set(
      AppChoice(titleOnly: _choice.titleOnly, retentionDays: days),
      () => _tools.setAppRetention(widget.packageName, days),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final forAll = context.select<SettingsProvider, int>((settings) => settings.retentionDays);
    final own = _choice.retentionDays;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: Space.xs),
      child: Column(
        children: [
          SwitchListTile(
            secondary: TileIcon(
              Icons.short_text_rounded,
              tone: _choice.titleOnly ? TileTone.active : TileTone.neutral,
            ),
            title: Text(l10n.titleOnlyTitle),
            subtitle: Text(l10n.titleOnlySubtitle, style: context.text.bodySmall),
            value: _choice.titleOnly,
            onChanged: (on) => _set(
              AppChoice(titleOnly: on, retentionDays: own),
              () => _tools.setTitleOnly(widget.packageName, on),
            ),
          ),
          SettingsTile(
            icon: Icons.auto_delete_outlined,
            title: l10n.appRetentionTitle,
            subtitle: own == null ? l10n.appRetentionLikeAll(_period(l10n, forAll)) : _period(l10n, own),
            onTap: () => _pickPeriod(forAll),
          ),
        ],
      ),
    );
  }
}
