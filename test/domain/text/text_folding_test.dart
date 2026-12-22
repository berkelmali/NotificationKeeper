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
}
