import 'package:app/domain/text/text_links.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<String> all(String text) => [for (final link in linksIn(text)) '${link.kind.name}:${link.text}'];

  test('links lose the punctuation of the sentence around them', () {
    expect(all('Bak: https://example.com/a?b=1. (www.example.org)'), ['web:https://example.com/a?b=1', 'web:www.example.org']);
    expect(linksIn('www.example.org').single.uri.toString(), 'https://www.example.org');
  });

  test('phone numbers, however they are written', () {
    for (final number in ['0532 123 45 67', '+90 532 123 45 67', '(0212) 123 45 67', '0850 222 00 00', '5321234567', '444 0 123']) {
      expect(linksIn('Ara: $number hemen').single.kind, LinkKind.phone, reason: number);
    }
    expect(linksIn('+90 532 123 45 67').single.uri.toString(), 'tel:+905321234567');
  });

  test('other numbers are no phone numbers', () {
    for (final text in ['Takip no 1234567890123', 'Kod 482913', '23.12.2026 14:30', '1.250,00 TL', 'Kart 4543 60** **** 1234']) {
      expect(linksIn(text), isEmpty, reason: text);
    }
  });

  test('an IBAN has to be right, and ends where it ends', () {
    expect(all('IBAN: TR33 0006 1005 1978 6457 8413 26 AYŞE'), ['iban:TR33 0006 1005 1978 6457 8413 26']);
    expect(linksIn('TR330006100519786457841326').single.copyText, 'TR330006100519786457841326');
    expect(all('TR33 0006 1005 1978 6457 8413 27'), isEmpty);
  });

  test('each once, in order, and an address is not a link as well', () {
    expect(all('info@example.com https://a.com info@example.com'), ['email:info@example.com', 'web:https://a.com']);
    expect(linksIn(null), isEmpty);
  });
}
