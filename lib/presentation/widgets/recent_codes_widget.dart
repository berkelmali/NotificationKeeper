import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../data/repositories/tools_repository.dart';
import '../../data/services/sensitive_clipboard.dart';
import '../../domain/cards/parcels.dart';
import '../../domain/models/notification_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';
import '../providers/notification_provider.dart';
import '../theme/app_tokens.dart';

/// Recently captured verification codes, in a row above the archive, so a code
/// that just arrived is one tap from the clipboard instead of a search away.
/// A copied code masks itself a few seconds later, so it does not stay legible
/// on screen once it has done its job; tapping a masked code shows it again.
class RecentCodesWidget extends StatelessWidget {
  final List<NotificationModel> notifications;

  /// How long the code shredder leaves a code; 0 while it is off.
  final int shredMinutes;

  const RecentCodesWidget({super.key, required this.notifications, this.shredMinutes = 0});

  Future<void> _shredAll(BuildContext context, List<NotificationModel> codes) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final provider = context.read<NotificationProvider>();
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.shredAllTitle(codes.length)),
        content: Text(l10n.shredAllBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancelAction)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: ctx.colors.error),
            child: Text(l10n.shredAllAction),
          ),
        ],
      ),
    );
    if (sure != true) return;
    // Those of hidden apps were not on the list that was agreed to.
    await const ToolsRepository().shredAllCodes(withHidden: provider.hiddenShown);
    await provider.fetchNotifications(silent: true);
    messenger.showSnackBar(SnackBar(content: Text(l10n.shredAllDone)));
  }

  @override
  Widget build(BuildContext context) {
    final codes = notifications.where((n) => n.codeToCopy?.isNotEmpty ?? false).toList();
    if (codes.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;

    return Padding(
      padding: const EdgeInsets.only(top: Space.sm, bottom: Space.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.page),
            child: Row(
              children: [
                Icon(Icons.key_rounded, size: 18, color: cs.primary),
                const SizedBox(width: Space.sm),
                Text(
                  l10n.recentCodesTitle,
                  style: context.text.titleSmall?.copyWith(color: cs.primary, fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: Space.md),
                // Longer in Turkish ("Kopyalamak için dokunun"): it gives way
                // rather than pushing the row off the screen.
                Expanded(
                  child: Text(
                    l10n.tapToCopy,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: context.text.labelMedium?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
                IconButton(
                  tooltip: l10n.shredAllAction,
                  icon: const Icon(Icons.local_fire_department_outlined),
                  onPressed: () => _shredAll(context, codes),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 72,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Space.page),
              itemCount: codes.length,
              separatorBuilder: (_, _) => const SizedBox(width: Space.sm),
              itemBuilder: (context, index) {
                final n = codes[index];
                return _CodeChip(
                  key: ValueKey('${n.id}_${n.extractedCode}'),
                  code: n.extractedCode!,
                  appLabel: context.appLabel(n.packageName),
                  device: n.sourceDevice,
                  minutesLeft: shredMinutes == 0 || hasDeliveryCode(n)
                      ? null
                      : DateTime.fromMillisecondsSinceEpoch(n.timestamp)
                          .add(Duration(minutes: shredMinutes))
                          .difference(DateTime.now())
                          .inMinutes,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CodeChip extends StatefulWidget {
  final String code;
  final String appLabel;

  /// The phone it came to, if that is not this one.
  final String? device;

  /// Until the shredder takes it, or null while that is off or leaves it.
  final int? minutesLeft;

  const _CodeChip({super.key, required this.code, required this.appLabel, this.device, this.minutesLeft});

  @override
  State<_CodeChip> createState() => _CodeChipState();
}

class _CodeChipState extends State<_CodeChip> {
  bool _masked = false;

  Future<void> _copy() async {
    await SensitiveClipboard.copy(widget.code);
    unawaited(HapticFeedback.selectionClick());
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.codeCopied), duration: const Duration(seconds: 1)),
      );
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) setState(() => _masked = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final shown = _masked ? '•' * widget.code.length : widget.code;
    return Material(
      color: cs.secondaryContainer,
      borderRadius: BorderRadius.circular(Radii.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.md),
        onTap: _masked ? () => setState(() => _masked = false) : _copy,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.md, vertical: Space.sm),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.device != null) ...[
                    Icon(Icons.phonelink_rounded, size: 14, color: cs.onSecondaryContainer),
                    const SizedBox(width: Space.xs),
                  ],
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 240),
                    child: Text(
                      [
                        ?widget.device,
                        widget.appLabel,
                        if (widget.minutesLeft case final left?)
                          AppLocalizations.of(context)!.codeMinutesLeft(left < 1 ? 1 : left),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelMedium?.copyWith(color: cs.onSecondaryContainer),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    shown,
                    style: context.text.titleLarge?.copyWith(
                      color: cs.onSecondaryContainer,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: Space.sm),
                  Icon(
                    _masked ? Icons.visibility_outlined : Icons.content_copy_rounded,
                    size: 18,
                    color: cs.onSecondaryContainer,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
