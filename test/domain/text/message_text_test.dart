import 'package:flutter_test/flutter_test.dart';
import 'package:app/domain/text/message_text.dart';

void main() {
  group('isPicturePlaceholder', () {
    test('is what a chat app writes for a picture without a word', () {
      for (final text in [
        '📷 Photo', '📷 Fotoğraf', '📷 FOTOĞRAF', '📷 Image', '📷 Resim', '📷', '📷\uFE0F', '🖼\uFE0F', '🖼 Görsel', //
        'Photo', 'Fotoğraf', 'Sticker', 'Çıkartma', '💟 Çıkartma', '💟 Sticker', '😂 Sticker', '👨‍👩‍👧‍👦 Çıkartma', '', '  ',
        '💟 Bir çıkartma gönderdi', '📷 Bir fotoğraf gönderdi', '📷 Sent a photo', '💟 Sent a sticker',
      ]) {
        expect(isPicturePlaceholder(text), isTrue, reason: '"$text"');
      }
    });

    test('is never something somebody wrote', () {
      for (final text in [
        '📷 Çok güzel çıktı!', '📷 Fotoğraf çok güzel', '📷 😂', '😂', 'Photo?', '2 Photo', 'Resim yaptım', //
        'Fotoğrafı gördün mü', '📹 Video', 'GIF', '📷 1',
        'Bir fotoğraf gönderdi', '📷 Bir fotoğraf gönderdi mi', '📷 Annem bir fotoğraf gönderdi',
      ]) {
        expect(isPicturePlaceholder(text), isFalse, reason: '"$text"');
      }
    });
  });

  group('emojiOnlyLength', () {
    test('counts whole emoji, however many characters each one takes', () {
      expect(emojiOnlyLength('😀'), 1);
      expect(emojiOnlyLength('❤'), 1);
      expect(emojiOnlyLength('❤️'), 1);
      expect(emojiOnlyLength('🇹🇷'), 1);
      expect(emojiOnlyLength('👨‍👩‍👧‍👦'), 1);
      expect(emojiOnlyLength('👋🏽'), 1);
      expect(emojiOnlyLength('1️⃣'), 1);
      expect(emojiOnlyLength(' 😂 🇹🇷👍🏿 '), 3);
      expect(emojiOnlyLength('😂😂😂😂'), 4);
    });

    test('is 0 as soon as there is anything else', () {
      for (final text in ['', ' ', 'ok', '1', '12', '#', '👍 ok', 'ok 👍', '...', '👍!']) {
        expect(emojiOnlyLength(text), 0, reason: '"$text"');
      }
    });
  });
}
