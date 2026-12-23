import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../domain/cards/parcels.dart';
import '../../l10n/generated/app_localizations.dart';
import '../theme/app_tokens.dart';
import 'app_card.dart';
import 'notification_detail_sheet.dart';

/// The parcels on their way, one row each, put together from what the carriers
/// wrote. A tap shows all of it.
class ParcelsCard extends StatefulWidget {
  final List<Parcel> parcels;

  const ParcelsCard({super.key, required this.parcels});

  /// More than these are folded away.
  static const shown = 3;

  @override
  State<ParcelsCard> createState() => _ParcelsCardState();
}

class _ParcelsCardState extends State<ParcelsCard> {
  bool _all = false;

  static String? _status(AppLocalizations l10n, ParcelStatus? status) => switch (status) {
        ParcelStatus.preparing => l10n.parcelPreparing,
        ParcelStatus.shipped => l10n.parcelShipped,
        ParcelStatus.outForDelivery => l10n.parcelOutForDelivery,
        ParcelStatus.notDelivered => l10n.parcelNotDelivered,
        ParcelStatus.delivered => l10n.parcelDelivered,
        null => null,
      };

  static IconData _icon(ParcelStatus? status) => switch (status) {
        ParcelStatus.outForDelivery => Icons.local_shipping_rounded,
        ParcelStatus.notDelivered => Icons.error_outline_rounded,
        ParcelStatus.delivered => Icons.check_circle_outline_rounded,
        _ => Icons.inventory_2_outlined,
      };

  void _open(Parcel parcel) {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final format = DateFormat.MMMd(Localizations.localeOf(context).toString()).add_Hm();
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
              ListTile(
                title: Text(parcel.carrier, style: ctx.text.titleLarge),
                subtitle: Text([?parcel.number, ?_status(l10n, parcel.status)].join(' · ')),
                trailing: parcel.number == null
                    ? null
                    : IconButton(
                        tooltip: l10n.parcelCopyNumber,
                        icon: const Icon(Icons.content_copy_rounded),
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: parcel.number!));
                          if (ctx.mounted) Navigator.pop(ctx);
                          messenger.showSnackBar(SnackBar(content: Text(l10n.copiedToClipboard)));
                        },
                      ),
              ),
              for (final n in parcel.updates.reversed)
                ListTile(
                  title: Text(n.content ?? n.title ?? ''),
                  subtitle: Text(format.format(DateTime.fromMillisecondsSinceEpoch(n.timestamp))),
                  onTap: () {
                    Navigator.pop(ctx);
                    NotificationDetailSheet.show(context, n);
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
    final parcels = widget.parcels;
    if (parcels.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.page, Space.sm, Space.page, Space.xs),
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: Space.xs),
        child: Column(
          children: [
            for (final parcel in _all ? parcels : parcels.take(ParcelsCard.shown))
              ListTile(
                leading: Icon(
                  _icon(parcel.status),
                  color: parcel.status == ParcelStatus.notDelivered ? cs.error : cs.primary,
                ),
                title: Text([parcel.carrier, ?_status(l10n, parcel.status)].join(' · ')),
                subtitle: Text(
                  [
                    if (parcel.deliveryCode case final code? when parcel.status != ParcelStatus.delivered)
                      l10n.parcelCode(code),
                    ?parcel.number,
                  ].join(' · ').ifEmpty(parcel.updates.last.content ?? ''),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _open(parcel),
              ),
            if (parcels.length > ParcelsCard.shown)
              TextButton(
                onPressed: () => setState(() => _all = !_all),
                child: Text(_all ? l10n.showLessAction : l10n.showAllCount(parcels.length)),
              ),
          ],
        ),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
