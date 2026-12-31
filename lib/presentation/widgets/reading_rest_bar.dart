import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/notification_provider.dart';

/// A thin line, as a sliver, while older notifications are still being read:
/// what is on the screen is not everything yet.
class ReadingRestBar extends StatelessWidget {
  const ReadingRestBar({super.key});

  @override
  Widget build(BuildContext context) {
    final reading = context.select<NotificationProvider, bool>((archive) => archive.isReadingRest);
    return SliverToBoxAdapter(
      child: reading
          ? LinearProgressIndicator(minHeight: 2, semanticsLabel: AppLocalizations.of(context)!.readingRest)
          : null,
    );
  }
}
