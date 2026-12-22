import 'package:flutter_test/flutter_test.dart';
import 'package:app/domain/text/text_folding.dart';

void main() {
  bool finds(String query, String text) => foldText(text).contains(foldText(query));

  test('every Turkish i is the same letter, in either case', () {
    for (final word in ['ışık', 'IŞIK', 'Işık', 'isik', 'ISIK', 'İŞİK']) {
      expect(foldText(word), 'isik', reason: word);
    }
  });

  test('a word typed without the Turkish letters finds the one with them, and back', () {
    expect(finds('sifre', 'Şifreniz: 482913'), isTrue);
    expect(finds('ŞİFRE', 'sifreniz: 482913'), isTrue);
    expect(finds('ogretmen', 'Öğretmen geldi'), isTrue);
    expect(finds('hala', 'hâlâ bekliyorum'), isTrue);
    expect(finds('kargo', 'Şifre'), isFalse);
  });

  test('everything else is only put in lower case', () {
    expect(foldText('Hello 🇹🇷 Привет 42'), 'hello 🇹🇷 привет 42');
    expect(foldText(''), '');
  });

  group('findFolded', () {
    List<String> found(String text, String query) =>
        [for (final (from, to) in findFolded(text, foldText(query))) text.substring(from, to)];

    test('points at every place, the way it was written', () {
      expect(found('Işık açık mı? IŞIK kapalı.', 'isik'), ['Işık', 'IŞIK']);
      expect(found('😂 Şifre', 'sifre'), ['Şifre']);
      expect(found('aaaaa', 'aa'), ['aa', 'aa']);
    });

    test('points at nothing without a query, or where it is not', () {
      expect(found('Merhaba', ''), isEmpty);
      expect(found('Merhaba', 'selam'), isEmpty);
    });

    test('leaves a text alone whose accents are characters of their own', () {
      // Folding drops them, so a place in the folded text is another one here.
      expect(found('i\u0307yi günler', 'gunler'), isEmpty);
    });
  });

  group('excerptAround', () {
    const text = 'Dün akşam markete gittim, sonra eve geldim ve anahtarı masanın üstüne bıraktım';

    test('starts a few words before what was found', () {
      final excerpt = excerptAround(text, foldText('MASANIN'));
      expect(excerpt, '…eve geldim ve anahtarı masanın üstüne bıraktım');
    });

    test('leaves a text alone in which that comes early, or not at all', () {
      expect(excerptAround(text, foldText('markete')), text);
      expect(excerptAround(text, foldText('zürafa')), text);
      expect(excerptAround(text, ''), text);
    });

    test('is one line', () {
      expect(excerptAround('bir\niki\tüç', ''), 'bir iki üç');
    });

    test('never starts inside an emoji', () {
      expect(excerptAround('${'👨‍👩‍👧‍👦' * 10} masada', 'masada'), '…masada');
      expect(excerptAround('${'😂' * 30}masada', 'masada'), '…masada');
    });
  });
}
