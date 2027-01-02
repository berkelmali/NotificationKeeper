import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../data/repositories/tools_repository.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';
import '../providers/notification_provider.dart';
import '../theme/app_tokens.dart';
import '../widgets/app_icon_widget.dart';
import '../widgets/listener_health_card.dart';

/// "Why is this one not here?": whether Android delivers at all, and what
/// became of the last notifications.
class CaptureLogScreen extends StatefulWidget {
  const CaptureLogScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CaptureLogScreen()));

  @override
  State<CaptureLogScreen> createState() => _CaptureLogScreenState();
}

class _CaptureLogScreenState extends State<CaptureLogScreen> {
  List<CaptureLogEntry>? _entries;

  /// Pulling down looks at the connection again too.
  int _loads = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final entries = await const ToolsRepository().captureLog();
    if (!mounted) return;
    final archive = context.read<NotificationProvider>();
    setState(() {
      _entries = [for (final e in entries) if (!archive.isHidden(e.packageName)) e];
      _loads++;
    });
  }

  static String _reason(AppLocalizations l10n, String outcome) => switch (outcome) {
        'KEPT' => l10n.captureKept,
        'KNOWN' => l10n.captureKnown,
        'NOT_MONITORED' => l10n.captureNotMonitored,
        'PAUSED' => l10n.capturePaused,
        'ONGOING' => l10n.captureOngoing,
        'SUMMARY' => l10n.captureSummary,
        'PLAYER' => l10n.capturePlayer,
        'EMPTY' => l10n.captureEmpty,
        'DISCARDED' => l10n.captureDiscarded,
        'SWEPT' => l10n.captureSwept,
        _ => outcome,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final muted = context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant);
    final time = DateFormat.Hms(Localizations.localeOf(context).toString());
    final entries = _entries;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.captureLogTitle)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView.builder(
          padding: EdgeInsets.only(bottom: Space.lg + MediaQuery.paddingOf(context).bottom),
          itemCount: 1 + (entries?.length ?? 0),
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(Space.page, Space.sm, Space.page, Space.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListenerHealthCard(key: ValueKey(_loads)),
                    Text(l10n.captureLogIntro, style: muted),
                    if (entries != null && entries.isEmpty) ...[
                      const SizedBox(height: Space.xl),
                      Text(l10n.captureLogEmpty, style: context.text.bodyLarge),
                    ],
                  ],
                ),
              );
            }
            final entry = entries![i - 1];
            return ListTile(
              leading: AppIconWidget(packageName: entry.packageName, size: 40),
              title: Text(context.appLabel(entry.packageName)),
              subtitle: Text(_reason(l10n, entry.outcome)),
              trailing: Text(time.format(entry.at), style: context.text.labelMedium),
            );
          },
        ),
      ),
    );
  }
}
