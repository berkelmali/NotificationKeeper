import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../data/repositories/notification_repository.dart';
import '../../data/repositories/tools_repository.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/listener_status_provider.dart';
import '../theme/app_tokens.dart';
import 'app_card.dart';
import 'settings_tile.dart';

/// How well Android delivered over the last week, and a way to try it now.
/// Nothing at all where the phone cannot say.
class ListenerHealthCard extends StatefulWidget {
  const ListenerHealthCard({super.key});

  @override
  State<ListenerHealthCard> createState() => _ListenerHealthCardState();
}

class _ListenerHealthCardState extends State<ListenerHealthCard> {
  static const _tools = ToolsRepository();

  /// More would push the log itself off the screen.
  static const _shownGaps = 3;

  ListenerWeek? _week;
  SelfTest? _test;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final week = await _tools.listenerWeek();
    if (mounted) setState(() => _week = week);
  }

  Future<void> _try() async {
    setState(() {
      _testing = true;
      _test = null;
    });
    final test = await _tools.selfTest();
    if (!mounted) return;
    setState(() {
      _testing = false;
      _test = test;
    });
    // Asks Android to deliver again, and says so across the app if it does not.
    if (test?.outcome == SelfTestOutcome.lost) await context.read<ListenerStatusProvider?>()?.check();
    if (mounted) await _load();
  }

  /// Never more than it was: 99.97 % is not all of the time.
  static String _percent(double share, String locale) =>
      (NumberFormat.percentPattern(locale)..maximumFractionDigits = 1).format((share * 1000).floor() / 1000);

  static String _length(AppLocalizations l10n, Duration length) => length.inHours == 0
      ? l10n.durationMinutes(length.inMinutes)
      : l10n.healthHoursMinutes(length.inHours, length.inMinutes % 60);

  @override
  Widget build(BuildContext context) {
    final week = _week;
    if (week == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final moment = DateFormat.MMMd(locale).add_Hm();
    final small = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    final percent = _percent(week.upFor, locale);
    final isWhole = DateTime.now().difference(week.from) >= const Duration(days: 7);
    final more = week.gaps.length - _shownGaps;

    return AppCard(
      margin: const EdgeInsets.only(bottom: Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TileIcon(
                week.connected ? Icons.sensors_rounded : Icons.sensors_off_rounded,
                tone: !week.connected
                    ? TileTone.danger
                    : week.gaps.isEmpty
                        ? TileTone.active
                        : TileTone.warning,
              ),
              const SizedBox(width: Space.md),
              Expanded(
                child: Text(
                  !week.connected
                      ? l10n.listenerDownTitle
                      : isWhole
                          ? l10n.healthWeek(percent)
                          : l10n.healthSince(moment.format(week.from), percent),
                  style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.md),
          if (week.gaps.isNotEmpty) ...[
            Text(l10n.healthGaps, style: small),
            const SizedBox(height: Space.sm),
            for (final (i, gap) in week.gaps.take(_shownGaps).indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.xs),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        i == 0 && !week.connected
                            ? l10n.healthGapNow(moment.format(gap.from))
                            : '${moment.format(gap.from)} – '
                                '${(DateUtils.isSameDay(gap.from, gap.to) ? DateFormat.Hm(locale) : moment).format(gap.to)}',
                        style: context.text.bodyMedium,
                      ),
                    ),
                    const SizedBox(width: Space.sm),
                    Text(_length(l10n, gap.to.difference(gap.from)), style: context.text.labelMedium),
                  ],
                ),
              ),
            if (more > 0) Text(l10n.healthMoreGaps(more), style: small),
          ] else if (week.connected)
            Text(l10n.healthNoGaps, style: small),
          const SizedBox(height: Space.sm),
          FilledButton.tonalIcon(
            onPressed: _testing ? null : _try,
            icon: _testing
                ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send_rounded, size: 18),
            label: Text(l10n.selfTestAction),
          ),
          if (_test case final test?) _Result(test),
        ],
      ),
    );
  }
}

class _Result extends StatelessWidget {
  final SelfTest test;
  const _Result(this.test);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final arrived = test.outcome == SelfTestOutcome.arrived;
    final color = arrived ? context.tokens.success : context.colors.error;
    return Padding(
      padding: const EdgeInsets.only(top: Space.md),
      // Said when it comes: it is what the button was pressed for.
      child: Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(arrived ? Icons.check_circle_rounded : Icons.error_rounded, size: 20, color: color),
                const SizedBox(width: Space.sm),
                Expanded(
                  child: Text(
                    switch (test.outcome) {
                      SelfTestOutcome.arrived => l10n.selfTestArrived(
                          NumberFormat('0.0', locale).format((test.took ?? Duration.zero).inMilliseconds / 1000),
                        ),
                      SelfTestOutcome.lost => l10n.selfTestLost,
                      SelfTestOutcome.noAccess => l10n.selfTestNoAccess,
                      SelfTestOutcome.notAllowed => l10n.selfTestNotAllowed,
                    },
                    style: context.text.bodyMedium,
                  ),
                ),
              ],
            ),
            if (test.outcome == SelfTestOutcome.noAccess)
              TextButton(
                onPressed: NotificationRepository().openNotificationSettings,
                child: Text(l10n.notificationAccessTitle),
              ),
          ],
        ),
      ),
    );
  }
}
