import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:app/domain/models/chat_book.dart';
import 'package:app/domain/models/conversation.dart';
import 'package:app/domain/models/notification_model.dart';
import 'package:app/l10n/generated/app_localizations_en.dart';
import 'package:app/l10n/generated/app_localizations_tr.dart';
import 'package:app/presentation/util/chat_transcript.dart';

void main() {
  setUpAll(() => initializeDateFormatting('tr'));

  var nextId = 0;
  NotificationModel message(
    String? text,
    DateTime at, {
    String title = 'Ayşe',
    String? sender,
    String? image,
    Duration? deletedAfter,
    bool own = false,
    String? earlier,
  }) =>
      NotificationModel(
        id: ++nextId,
        packageName: 'com.whatsapp',
        title: title,
        content: text,
        timestamp: at.millisecondsSinceEpoch,
        category: 'msg',
        isGroupSummary: false,
        messagingUser: sender ?? title,
        imagePath: image,
        recalledAt: deletedAfter == null ? null : at.add(deletedAfter).millisecondsSinceEpoch,
        isOwn: own,
        earlierText: earlier,
      );

  Conversation chat(List<NotificationModel> messages, [ChatBook book = const ChatBook()]) =>
      Conversation.group(messages, book).single;

  test('a chat reads day by day, with what became of each message', () {
    final text = chatTranscript(
      chat([
        message('Yarın görüşelim mi?\nSaat 10 uygun', DateTime(2026, 11, 14, 21, 5)),
        message('Vazgeçtim', DateTime(2026, 11, 14, 21, 7), deletedAfter: const Duration(seconds: 14)),
        message('📷 Fotoğraf', DateTime(2026, 11, 15, 9, 30), image: '/none/a.jpg'),
        message('📷 Çok güzel çıktı!', DateTime(2026, 11, 15, 9, 31), image: '/none/b.jpg'),
      ]),
      apps: 'WhatsApp',
      l10n: AppLocalizationsTr(),
      locale: 'tr',
    );
    expect(text, '''
Ayşe
WhatsApp · 4 mesaj

14 Kasım 2026 Cumartesi
21:05  Yarın görüşelim mi?
       Saat 10 uygun
21:07  Vazgeçtim (Gönderen 14 sn sonra sildi)

15 Kasım 2026 Pazar
09:30  [Fotoğraf]
09:31  [Fotoğraf] 📷 Çok güzel çıktı!
''');
  });

  test('it tells what was edited, and what the owner answered', () {
    final text = chatTranscript(
      chat([
        message('Dokuzda', DateTime(2026, 11, 14, 21, 5), earlier: 'Yedide\u001ESekizde'),
        message('Tamam', DateTime(2026, 11, 14, 21, 6), sender: 'Siz', own: true),
      ]),
      apps: 'WhatsApp',
      l10n: AppLocalizationsTr(),
      locale: 'tr',
    );
    expect(text, '''
Ayşe
WhatsApp · 2 mesaj

14 Kasım 2026 Cumartesi
21:05  Dokuzda (düzenlendi, önce: Yedide → Sekizde)
21:06  Sen: Tamam
''');
  });

  test('a group names who wrote', () {
    final text = chatTranscript(
      chat([
        message('Where are you?', DateTime(2026, 11, 14, 21, 5), title: 'Family: Mum', sender: 'Mum'),
        message('Sticker', DateTime(2026, 11, 14, 21, 6), title: 'Family: Dad', sender: 'Dad', image: '/x-cutout.png'),
      ]),
      apps: 'WhatsApp',
      l10n: AppLocalizationsEn(),
      locale: 'en',
    );
    expect(text, '''
Family
WhatsApp · 2 messages

Saturday, November 14, 2026
21:05  Mum: Where are you?
21:06  Dad: [Sticker]
''');
  });

  test('a chat goes by the name it was given', () {
    final text = chatTranscript(
      chat(
        [message('Merhaba', DateTime(2026, 11, 14, 21, 5))],
        const ChatBook().named(Conversation.keyFor('com.whatsapp', 'Ayşe'), 'Ablam'),
      ),
      apps: 'WhatsApp, Telegram',
      l10n: AppLocalizationsTr(),
      locale: 'tr',
    );
    expect(text, startsWith('Ablam\nWhatsApp, Telegram · 1 mesaj\n'));
  });

  group('the file is called after the chat', () {
    test('with its own letters', () {
      expect(chatFileName('Ayşe Yılmaz'), 'Ayşe Yılmaz.txt');
      expect(chatFileName('+90 555 123 45 67'), '+90 555 123 45 67.txt');
      expect(chatFileName('Семья'), 'Семья.txt');
    });

    test('without what a file system refuses', () {
      expect(chatFileName('a/b\\c:d*e?f"g<h>i|j'), 'a b c d e f g h i j.txt');
      expect(chatFileName('../../etc/passwd'), 'etc passwd.txt');
      expect(chatFileName('Aile 👨‍👩‍👧‍👦'), 'Aile.txt');
      expect(chatFileName('.gizli'), 'gizli.txt');
    });

    test('and has a name whatever that leaves', () {
      expect(chatFileName('❤️❤️'), 'chat.txt');
      expect(chatFileName(''), 'chat.txt');
      expect(chatFileName('ş' * 300).length, lessThan(80));
    });
  });
}
