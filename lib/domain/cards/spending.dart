import '../apps/known_apps.dart';
import '../models/notification_model.dart';
import '../text/text_folding.dart';

/// One payment a bank wrote about.
class Payment {
  final double amount;

  /// TRY, USD, EUR or GBP.
  final String currency;

  /// Where it was, if the bank said so in a way that can be told.
  final String? place;
  final NotificationModel notification;

  const Payment({required this.amount, required this.currency, required this.notification, this.place});
}

const _symbols = {'₺': 'TRY', 'tl': 'TRY', 'try': 'TRY', r'$': 'USD', 'usd': 'USD', '€': 'EUR', 'eur': 'EUR', '£': 'GBP', 'gbp': 'GBP'};
const _sign = r'(₺|\$|€|£|(?<![a-z])(?:tl|try|usd|eur|gbp)(?![a-z]))';
const _figure = r'(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{2})?|\d+(?:[.,]\d{1,2})?)';
final _amount = RegExp('$_sign\\s?$_figure(?![\\d%])|$_figure\\s?$_sign', caseSensitive: false);

// Folded, like the text they are looked for in.
final _spent = RegExp(
  r'harcama|harcad|alisveris|islem yapil|cekil(?:di|mis)|para cekme|nakit cekim|oden(?:di|mis)|odedin|odeme(?:niz)? (?:yapildi|gerceklesti|alindi|basarili)|odemeniz|tutar(?:inda|li) (?:bir )?(?:islem|odeme|alis)|satin al|purchase|spent|you paid|payment (?:of|to)|charged',
);
final _notSpent = RegExp(
  // The code that a payment asks for comes before the payment.
  r'sifre|onay kod|dogrulama kod|tek kullanimlik|one-time|taksite bol|taksitlendir|\bhavale|\beft\b|\bfast\b|maas|'
  r'iade|iptal|reddedildi|onaylanmadi|yetersiz|basarisiz|gerceklestirilemedi|yatirildi|yatti|hesabiniza|size gonder|son odeme|asgari|ekstre|kredi teklif|refund|declined|cancell?ed|failed|statement|received|offer',
);

/// An offer, unless the message also says that something was paid: points come
/// with a payment, too.
final _offer = RegExp(r'kampanya|kazan|firsat|varan|indirim|puan|bonus|ozel');
final _paid = RegExp(
  r'(?:harcama|alisveris|odeme|islem)(?:niz|iniz)? (?:yapil|yapti(?!k|gi)|gerceklesti(?!r)|gerceklesmis|alindi|alinmis|onaylan(?!ma))|harcad|cekil(?:di|mis)|oden(?:di|mis)|odedin|spent|you paid|charged',
);

/// An amount after one of these is what is left, not what was spent.
final _left = RegExp(r'(?:bakiye|limit|puan|balance|available)[^\d₺$€£]{0,30}$');

final _places = [
  // Only what is written like a name: "kartınızla MIGROS TICARET işyerinde".
  RegExp(r"((?:[\p{Lu}\d][\p{L}\d.&*/'-]*\s){1,5})\s*(?:iş\s?yeri|üye iş\s?yeri|firması|mağazası|isyeri)", unicode: true),
  RegExp(r"([\p{Lu}\d][\p{Lu}\d .&*/-]{2,40}?)['’](?:d[ae]n?|t[ae]n?|[ıiuü]|y[ae]|[ae])\b", unicode: true),
  RegExp(r"\bat ([\p{Lu}\d][\p{L}\d .&*/'-]{1,40}?)(?=\s+(?:on|with|using|for)\b|[.,;!]|$)", unicode: true),
];

/// What banks wrote about spending in [notifications], the latest first. Only
/// banks' own apps are listened to, and text messages that name themselves
/// after a bank: a friend who owes money is not a payment.
///
/// The app and the text message of the same bank tell of the same payment
/// twice; within ten minutes the same amount from the other counts once.
List<Payment> paymentsIn(Iterable<NotificationModel> notifications) {
  final found = <Payment>[];
  final toldTwice = <Payment>{};
  final inOrder = notifications.where((n) => !n.isOwn && !n.isGroupSummary && _isFromBank(n)).toList()
    ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
  for (final n in inOrder) {
    final payment = _paymentIn(n);
    if (payment == null) continue;
    final same = found.reversed
        .takeWhile((p) => n.timestamp - p.notification.timestamp < const Duration(minutes: 10).inMilliseconds)
        .where((p) =>
            p.amount == payment.amount &&
            p.currency == payment.currency &&
            p.notification.packageName != n.packageName &&
            !toldTwice.contains(p))
        .firstOrNull;
    same == null ? found.add(payment) : toldTwice.add(same);
  }
  return found.reversed.toList();
}

/// What was spent in each currency, the most first.
Map<String, double> totals(Iterable<Payment> payments) {
  final sums = <String, double>{};
  for (final p in payments) {
    sums.update(p.currency, (sum) => sum + p.amount, ifAbsent: () => p.amount);
  }
  return Map.fromEntries(sums.entries.toList()..sort((a, b) => b.value.compareTo(a.value)));
}

const _smsApps = {'com.google.android.apps.messaging', 'com.android.mms', 'com.samsung.android.messaging', 'com.miui.smsextra'};
final _bankName = RegExp(
  r'\b(?:garanti|yapi ?kredi|akbank|is ?bank|ziraat|vakif ?bank|vakifbank|qnb|finansbank|enpara|ing|deniz ?bank|halk ?bank|teb|papara|kuveyt ?turk|albaraka|fibabanka|odeabank|sekerbank|hsbc|bank)',
);

bool _isFromBank(NotificationModel n) =>
    KnownApps.table[n.packageName]?.category == AppCategory.banking ||
    (_smsApps.contains(n.packageName) && _bankName.hasMatch(foldText(n.title ?? '')));

Payment? _paymentIn(NotificationModel n) {
  final text = n.content ?? '';
  final folded = foldText('${n.title ?? ''}\n$text');
  if (!_spent.hasMatch(folded) || _notSpent.hasMatch(folded)) return null;
  if (_offer.hasMatch(folded) && !_paid.hasMatch(folded)) return null;
  for (final m in _amount.allMatches(text)) {
    if (_left.hasMatch(foldText(text.substring(0, m.start)))) continue;
    final amount = parseAmount(m[2] ?? m[3]!);
    if (amount == null || amount <= 0) continue;
    return Payment(
      amount: amount,
      currency: _symbols[(m[1] ?? m[4]!).toLowerCase()]!,
      place: [for (final place in _places) place.firstMatch(text)?[1]?.trim()].nonNulls.firstOrNull,
      notification: n,
    );
  }
  return null;
}

/// "1.250,00" and "1,250.00" are the same: what stands before the last two
/// digits is the decimal mark, whichever it is.
double? parseAmount(String figure) {
  final decimals = RegExp(r'[.,](\d{1,2})$').firstMatch(figure);
  final whole = (decimals == null ? figure : figure.substring(0, decimals.start)).replaceAll(RegExp(r'[.,]'), '');
  return double.tryParse('$whole.${decimals?[1] ?? '0'}');
}
