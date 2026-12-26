import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../data/repositories/tools_repository.dart';
import '../../domain/models/notification_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/notification_provider.dart';
import '../theme/app_tokens.dart';
import '../util/copy_notification.dart';
import '../widgets/date_header.dart';
import '../widgets/notification_card.dart';
import '../widgets/notification_detail_sheet.dart';
import 'rules_screen.dart';

/// What the rules held back, digest by digest, and when the next one comes.
class DigestScreen extends StatefulWidget {
  const DigestScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DigestScreen()));

  @override
  State<DigestScreen> createState() => _DigestScreenState();
}

class _DigestScreenState extends State<DigestScreen> {
  static const _tools = ToolsRepository();
  List<int>? _times;

  @override
  void initState() {
    super.initState();
    _tools.digestTimes().then((times) {
      if (mounted) setState(() => _times = times);
    });
  }

  Future<void> _setTimes(Set<int> times) async {
    final sorted = times.toList()..sort();
    setState(() => _times = sorted);
    await _tools.setDigestTimes(sorted);
  }

  Future<void> _addTime() async {
    final time = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 9, minute: 0));
    if (time != null) await _setTimes({...?_times, time.hour * 60 + time.minute});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final held = context.watch<NotificationProvider>().allNotifications.where((n) => n.digestAt != null).toList();
    final digests = <int, List<NotificationModel>>{};
    for (final n in held) {
      (digests[n.digestAt!] ??= []).add(n);
    }
    // What still waits (0) stands above the latest digest.
    final order = digests.keys.toList()..sort((a, b) => a == 0 ? -1 : b == 0 ? 1 : b.compareTo(a));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.digestTitle)),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Space.page, Space.sm, Space.page, Space.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.digestTimesTitle, style: context.text.titleSmall),
                  const SizedBox(height: Space.sm),
                  Wrap(
                    spacing: Space.sm,
                    children: [
                      for (final minutes in _times ?? const <int>[])
                        InputChip(
                          label: Text(minutesLabel(minutes)),
                          onDeleted: () => _setTimes({..._times!}..remove(minutes)),
                        ),
                      ActionChip(
                        avatar: const Icon(Icons.add_rounded),
                        label: Text(l10n.digestAddTime),
                        onPressed: _addTime,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (held.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(Space.xl),
                child: Column(
                  children: [
                    Icon(Icons.inbox_rounded, size: 48, color: context.colors.onSurfaceVariant),
                    const SizedBox(height: Space.lg),
                    Text(
                      l10n.digestEmpty,
                      textAlign: TextAlign.center,
                      style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                    const SizedBox(height: Space.lg),
                    FilledButton.tonal(
                      onPressed: () => RulesScreen.open(context),
                      child: Text(l10n.digestMakeRule),
                    ),
                  ],
                ),
              ),
            ),
          for (final at in order) ...[
            SliverToBoxAdapter(
              child: DateHeader(
                label: at == 0
                    ? l10n.digestWaiting
                    : DateFormat.MMMMEEEEd(locale).add_Hm().format(DateTime.fromMillisecondsSinceEpoch(at)),
              ),
            ),
            SliverList.builder(
              itemCount: digests[at]!.length,
              itemBuilder: (context, i) {
                final n = digests[at]![i];
                return NotificationCard(
                  notification: n,
                  onTap: () => NotificationDetailSheet.show(context, n),
                  onLongPress: () => copyNotification(context, n),
                );
              },
            ),
          ],
          SliverToBoxAdapter(child: SizedBox(height: Space.lg + MediaQuery.paddingOf(context).bottom)),
        ],
      ),
    );
  }
}
