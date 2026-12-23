import 'package:app/domain/cards/parcels.dart';
import 'package:app/domain/cards/spending.dart';
import 'package:app/domain/models/notification_model.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 12, 23, 18);
var _id = 0;

NotificationModel _said(String title, String text, {Duration ago = Duration.zero, String app = 'com.google.android.apps.messaging', bool own = false}) =>
    NotificationModel(
      id: ++_id,
      packageName: app,
      title: title,
      content: text,
      timestamp: _now.subtract(ago).millisecondsSinceEpoch,
      isGroupSummary: false,
      isRead: false,
      isOwn: own,
    );

void main() {
  group('parcels', () {
    test('what a carrier says about one parcel is put together', () {
      final parcel = parcelsIn([
        _said('ARAS KARGO', '1234567890123 takip numarali gonderiniz kargoya verildi. Takip No: 1234567890123', ago: const Duration(days: 2)),
        _said('ARAS KARGO', 'Gönderiniz dağıtıma çıktı. Teslimat kodu: 4821', ago: const Duration(hours: 3)),
      ], _now).single;
      expect(parcel.carrier, 'Aras Kargo');
      expect(parcel.number, '1234567890123');
      expect(parcel.status, ParcelStatus.outForDelivery);
      expect(parcel.deliveryCode, '4821');
      expect(parcel.updates, hasLength(2));
    });

    test('a name in one piece, as text messages have it', () {
      expect(parcelsIn([_said('ARASKARGO', 'Gonderiniz dagitima cikti')], _now).single.carrier, 'Aras Kargo');
      expect(parcelsIn([_said('MNGKARGO', 'Kargoya verildi')], _now).single.carrier, 'MNG Kargo');
      expect(parcelsIn([_said('Groups', 'Shipped')], _now), isEmpty);
    });

    test('a delivery code is told from a one-time password', () {
      expect(hasDeliveryCode(_said('ArasKargo', 'TESLİMAT KODU: 4821')), isTrue);
      expect(hasDeliveryCode(_said('UPS', 'Your delivery code is 4821')), isTrue);
      expect(hasDeliveryCode(_said('Banka', 'Doğrulama kodunuz 482913')), isFalse);
    });

    test('two parcels of one carrier stay two', () {
      final parcels = parcelsIn([
        _said('Yurtiçi Kargo', 'Takip no 111122223333 teslim edildi', ago: const Duration(hours: 5)),
        _said('Yurtiçi Kargo', 'Takip no 444455556666 yola çıktı', ago: const Duration(hours: 4)),
        _said('Yurtiçi Kargo', 'Gönderiniz bugün teslim edilecek', ago: const Duration(hours: 1)),
      ], _now);
      expect([for (final p in parcels) (p.number, p.status)], [
        ('444455556666', ParcelStatus.outForDelivery),
        ('111122223333', ParcelStatus.delivered),
      ]);
    });

    test('not delivered is not delivered', () {
      expect(parcelsIn([_said('MNG Kargo', 'Adresinizde bulunamadınız, teslim edilemedi')], _now).single.status, ParcelStatus.notDelivered);
    });

    test('a delivered one goes after three days, and a friend is no carrier', () {
      expect(parcelsIn([_said('PTT Kargo', 'Teslim edildi', ago: const Duration(days: 4))], _now), isEmpty);
      expect(parcelsIn([_said('Ayşe', 'Aras kargo teslim edildi mi?')], _now), isEmpty);
      expect(parcelsIn([_said('ARAS KARGO', 'Teslim edildi', own: true)], _now), isEmpty);
    });
  });

  group('spending', () {
    Payment? one(String text, {String title = 'GARANTI BBVA'}) => paymentsIn([_said(title, text)]).firstOrNull;

    test('amounts, however they are written', () {
      expect(parseAmount('1.250,00'), 1250);
      expect(parseAmount('1,250.50'), 1250.5);
      expect(parseAmount('1.250'), 1250);
      expect(parseAmount('99,9'), 99.9);
      expect(parseAmount('450'), 450);
    });

    test('a currency right next to the figure', () {
      for (final text in ['150,00TL harcama yapıldı', 'TL150,00 harcama yapıldı', '150,00 TL\'lik harcama yapıldı']) {
        expect(one(text)?.amount, 150, reason: text);
      }
      expect(one('USD25.50 spent')?.currency, 'USD');
      expect(one('Kartınla 3 tlx harcama yapıldı'), isNull);
    });

    test('what was spent and where', () {
      final tr = one('1234 ile biten kartınızla MIGROS TICARET işyerinde 1.250,75 TL harcama yapıldı. Kalan limit: 9.000,00 TL')!;
      expect((tr.amount, tr.currency, tr.place), (1250.75, 'TRY', 'MIGROS TICARET'));
      final en = one('You paid \$12.50 at Blue Bottle on 23 Dec', title: 'Papara')!;
      expect((en.amount, en.currency, en.place), (12.5, 'USD', 'Blue Bottle'));
    });

    test('the limit is not what was spent, also when it comes first', () {
      expect(one('Kullanılabilir limitiniz 5.000,00 TL. 45,90 TL alışveriş yaptınız.')!.amount, 45.9);
    });

    test('no payment: refunds, refusals, money that came in, offers, and friends', () {
      for (final text in [
        '250,00 TL iade edildi, alışveriş iptali',
        'Yetersiz bakiye: 90,00 TL harcama reddedildi',
        'Hesabınıza 9.000,00 TL yatırıldı',
        "500 TL ve üzeri alışverişe 50 TL kazan",
        'Kredi kartı ekstreniz 4.000,00 TL, son ödeme 5 Ocak',
      ]) {
        expect(one(text), isNull, reason: text);
      }
      expect(one('Markette 250 TL harcama yaptım', title: 'Ayşe'), isNull);
    });

    test('the app and the text message of a bank tell of one payment', () {
      final payments = paymentsIn([
        _said('Garanti BBVA', '100,00 TL harcama yapıldı', app: 'com.garanti.cepsubesi', ago: const Duration(minutes: 2)),
        _said('GARANTI', '100,00 TL harcama yapıldı', ago: const Duration(minutes: 1)),
        _said('GARANTI', '100,00 TL harcama yapıldı'),
      ]);
      expect(payments, hasLength(2));
      expect(totals(payments), {'TRY': 200.0});
    });
  });
}
