import '../models/notification_model.dart';
import '../text/text_folding.dart';

/// Where a parcel is, as far as its notifications say.
enum ParcelStatus { preparing, shipped, outForDelivery, notDelivered, delivered }

/// One parcel, put together from what the carrier said about it.
class Parcel {
  final String carrier;
  final String? number;

  /// Every notification about it, the oldest first.
  final List<NotificationModel> updates;
  final ParcelStatus? status;

  /// What the courier asks for at the door.
  final String? deliveryCode;

  const Parcel({required this.carrier, required this.updates, this.number, this.status, this.deliveryCode});

  DateTime get updatedAt => DateTime.fromMillisecondsSinceEpoch(updates.last.timestamp);
}

/// Names in a folded text, and what the carrier is called.
const _carriers = {
  'yurtici kargo': 'Yurtiçi Kargo',
  'aras kargo': 'Aras Kargo',
  'mng kargo': 'MNG Kargo',
  'dhl ecommerce': 'DHL eCommerce',
  'surat kargo': 'Sürat Kargo',
  'ptt': 'PTT Kargo',
  'trendyol express': 'Trendyol Express',
  'hepsijet': 'hepsiJET',
  'kolay gelsin': 'Kolay Gelsin',
  'ups': 'UPS',
  'dhl': 'DHL',
  'fedex': 'FedEx',
  'dpd': 'DPD',
  'gls': 'GLS',
};

// In this order: "teslim edilemedi" is not delivered, and what is out for
// delivery today says "teslim edilecek".
final _statuses = [
  (ParcelStatus.notDelivered, RegExp(r'teslim edileme|adres(?:te|inizde) bulunama|sizi bulama|could not be delivered|delivery failed')),
  // Handed to the courier is not delivered yet, nor is handed to the carrier.
  (ParcelStatus.outForDelivery, RegExp(r'(?:dagiticiya|kuryeye|kuryemize) (?:teslim edil|veril)')),
  (ParcelStatus.shipped, RegExp(r'(?:kargoya|subeye|subemize) teslim edil')),
  (ParcelStatus.delivered, RegExp(r'teslim edildi|teslim edilmistir|teslimat[a-z]* (?:gerceklesti|tamamlandi)|teslim alindi|(?:has been|was) delivered|^delivered')),
  (ParcelStatus.outForDelivery, RegExp(r'dagitim(?:a|da)|bugun kapi|kurye(?:de|miz)|bugun teslim|teslimata cikti|out for delivery')),
  (ParcelStatus.shipped, RegExp(r'kargoya (?:verildi|verilmistir|teslim)|yola cikti|teslim almistir|subemize ulas|shipped|on its way|in transit')),
  (ParcelStatus.preparing, RegExp(r'hazirlaniyor|hazirlanmaktadir|being prepared|preparing')),
];

final _number = RegExp(
  // "1029384756 nolu gönderiniz", and what post offices everywhere write: "RR123456789TR".
  r'\b(?:([a-z]{2}\d{9}[a-z]{2})\b|(\d{8,22}) (?:nolu|numarali|barkodlu|takip))|'
  r'(?:takip|gonderi|kargo|barkod|tracking)\s*(?:no|num|numara[a-z]*|kod[a-z]*|number|id)?\s*[:.#-]?\s*([a-z0-9]{8,22})\b',
);
final _deliveryCode = RegExp(
  r'(?:teslimat|teslim|dogrulama|delivery)\s*(?:kod[a-z]*|sifre[a-z]*|pin[a-z]*|code)\s*[:.-]?\s*(\d{4,8})\b',
);

/// The code shredder leaves these for three days, whatever its window: the
/// courier asks for them at the door (see CodeShredWorker.kt).
bool hasDeliveryCode(NotificationModel n) =>
    RegExp(r'(?:teslimat|teslim|delivery) ?(?:kod|sifre|pin|code)').hasMatch(foldText(n.content ?? ''));

/// The parcels [notifications] tell of, the one heard of last first. One that
/// was delivered goes after three days, any other after a month without news.
List<Parcel> parcelsIn(Iterable<NotificationModel> notifications, DateTime now) {
  final monthAgo = now.subtract(const Duration(days: 30)).millisecondsSinceEpoch;
  final open = <_Building>[];
  final inOrder = notifications.where((n) => !n.isOwn && !n.isGroupSummary && n.timestamp >= monthAgo).toList()
    ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

  for (final n in inOrder) {
    final title = foldText(n.title ?? '');
    final text = '$title\n${foldText(n.content ?? '')}';
    final MapEntry(key: name, value: carrier) = _carriers.entries.firstWhere(
      (c) => _hasWord(text, c.key),
      orElse: () => const MapEntry('', ''),
    );
    if (name.isEmpty) continue;
    final number = [
      for (final m in _number.allMatches(text))
        if (m[1] ?? m[2] ?? m[3] case final number? when RegExp(r'\d').allMatches(number).length >= 6) number.toUpperCase(),
    ].firstOrNull;
    final status = _statuses.where((s) => s.$2.hasMatch(text)).firstOrNull?.$1;
    // A friend asking whether the parcel came names the carrier as well.
    if (number == null && (status == null || !_hasWord(title, name))) continue;

    // Without a number it is about the last one of that carrier still on its way.
    var parcel = open.where((p) => p.carrier == carrier && (number == null ? p.isUnderWay : p.number == number)).lastOrNull;
    parcel ??= number == null
        ? null
        : open.where((p) => p.carrier == carrier && p.number == null && p.isUnderWay).lastOrNull;
    if (parcel == null) open.add(parcel = _Building(carrier));
    parcel
      ..number ??= number
      ..status = status ?? parcel.status
      ..code = _deliveryCode.firstMatch(text)?[1] ?? parcel.code
      ..updates.add(n);
  }

  final threeDaysAgo = now.subtract(const Duration(days: 3)).millisecondsSinceEpoch;
  return [
    for (final p in open)
      if (p.status != ParcelStatus.delivered || p.updates.last.timestamp >= threeDaysAgo)
        Parcel(carrier: p.carrier, number: p.number, updates: p.updates, status: p.status, deliveryCode: p.code),
  ]..sort((a, b) => b.updates.last.timestamp.compareTo(a.updates.last.timestamp));
}

/// As the sender of a text message a name is often in one piece: "ARASKARGO".
bool _hasWord(String text, String word) => RegExp('(?<![a-z0-9])${word.replaceAll(' ', ' ?')}').hasMatch(text);

class _Building {
  final String carrier;
  final updates = <NotificationModel>[];
  String? number;
  ParcelStatus? status;
  String? code;

  _Building(this.carrier);

  bool get isUnderWay => status != ParcelStatus.delivered;
}
