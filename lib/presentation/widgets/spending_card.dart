import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/cards/spending.dart';
import '../../l10n/generated/app_localizations.dart';
import '../theme/app_tokens.dart';
import 'app_card.dart';
import 'notification_detail_sheet.dart';

/// What the banks' notifications say was spent this month, next to last month.
class SpendingCard extends StatelessWidget {
  final List<Payment> payments;
  final DateTime now;

  const SpendingCard({super.key, required this.payments, required this.now});

  static String money(String locale, double amount, String currency) =>
      NumberFormat.simpleCurrency(locale: locale, name: currency).format(amount);

  List<Payment> _in(int month) {
    final start = DateTime(now.year, month).millisecondsSinceEpoch;
    final end = DateTime(now.year, month + 1).millisecondsSinceEpoch;
    return [
      for (final p in payments)
        if (p.notification.timestamp >= start && p.notification.timestamp < end) p,
    ];
  }

  void _open(BuildContext context, List<Payment> payments) {
    final locale = Localizations.localeOf(context).toString();
    final l10n = AppLocalizations.of(context)!;
    final format = DateFormat.MMMd(locale).add_Hm();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.75),
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final p in payments)
                ListTile(
                  title: Text(p.place ?? p.notification.title ?? l10n.spendingTitle),
                  subtitle: Text(format.format(DateTime.fromMillisecondsSinceEpoch(p.notification.timestamp))),
                  trailing: Text(money(locale, p.amount, p.currency), style: ctx.text.titleMedium),
                  onTap: () {
                    Navigator.pop(ctx);
                    NotificationDetailSheet.show(context, p.notification);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final muted = context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant);
    final month = _in(now.month);
    final spent = totals(month);
    final before = totals(_in(now.month - 1));

    return AppCard(
      onTap: month.isEmpty ? null : () => _open(context, month),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (month.isEmpty)
            Text(l10n.spendingNone, style: context.text.bodyLarge)
          else ...[
            for (final MapEntry(key: currency, value: sum) in spent.entries)
              Text(
                money(locale, sum, currency),
                style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            Text(l10n.spendingCount(month.length), style: muted),
          ],
          if (before.isNotEmpty)
            Text(
              l10n.spendingLastMonth([for (final e in before.entries) money(locale, e.value, e.key)].join(' + ')),
              style: muted,
            ),
          const SizedBox(height: Space.md),
          Text(l10n.spendingNote, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
        ],
      ),
    );
  }
}
