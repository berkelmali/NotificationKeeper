import 'package:flutter/material.dart';
import '../theme/app_tokens.dart';

/// The heading above a group of settings.
class SectionHeader extends StatelessWidget {
  final String title;
  const SectionHeader({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.xs, Space.xl, Space.xs, Space.sm),
        child: Text(
          title,
          style: context.text.titleSmall?.copyWith(color: context.colors.primary, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// A settings row that leads somewhere.
class SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  /// Deletes something: the icon and the title turn to the error colour.
  final bool destructive;

  const SettingsTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    // A node of its own: the only such row in a card of switches would
    // otherwise be told to a screen reader as the whole card.
    return MergeSemantics(
      child: ListTile(
        leading: TileIcon(icon, tone: destructive ? TileTone.danger : TileTone.neutral),
        title: Text(title, style: destructive ? TextStyle(color: context.colors.error) : null),
        subtitle: Text(subtitle),
        trailing: Icon(Icons.chevron_right_rounded, color: context.colors.onSurfaceVariant),
        onTap: onTap,
      ),
    );
  }
}

/// What a settings row's icon says about its setting.
enum TileTone { neutral, active, warning, danger }

/// The leading icon of every settings row: one size and shape everywhere, and
/// a tone - off, on, on-with-a-catch (quiet hours) or destructive. The pairs
/// are the theme's container colours, so the icon is legible in both themes.
class TileIcon extends StatelessWidget {
  final IconData icon;
  final TileTone tone;

  const TileIcon(this.icon, {super.key, this.tone = TileTone.neutral});

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tokens = context.tokens;
    final (background, foreground) = switch (tone) {
      TileTone.neutral => (cs.surfaceContainerHighest, cs.onSurfaceVariant),
      TileTone.active => (cs.primaryContainer, cs.onPrimaryContainer),
      TileTone.warning => (tokens.recalledContainer, tokens.onRecalledContainer),
      TileTone.danger => (cs.errorContainer, cs.onErrorContainer),
    };
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(Radii.md)),
      child: Icon(icon, size: 22, color: foreground),
    );
  }
}
