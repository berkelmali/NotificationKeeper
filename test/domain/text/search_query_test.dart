import 'package:flutter_test/flutter_test.dart';
import 'package:app/domain/models/notification_model.dart';
import 'package:app/domain/text/search_query.dart';

void main() {
  NotificationModel row({
    String pkg = 'com.whatsapp',
    String title = 'Aile: Ayşe',
    String text = 'Saat sekizde görüşürüz',
    String? sender = 'Ayşe',
    DateTime? at,
    bool read = false,
    bool starred = false,
    String? image,
    String? file,
    String? type,
    String? tags,
    bool deleted = false,
  }) =>
      NotificationModel(
        id: 1,
        packageName: pkg,
        title: title,
        content: text,
        timestamp: (at ?? DateTime(2026, 12, 23, 9)).millisecondsSinceEpoch,
        isGroupSummary: false,
        messagingUser: sender,
        isRead: read,
        isStarred: starred,
        imagePath: image,
        attachmentPath: file,
        attachmentType: type,
        tags: tags,
        recalledAt: deleted ? 1 : null,
      );

  bool finds(String query, NotificationModel n) =>
      SearchQuery.parse(query).matches(n, (p) => p == 'com.whatsapp' ? 'WhatsApp' : 'Mesajlar');

  test('words are one phrase, quotes make several', () {
    expect(finds('SEKİZDE görüşürüz', row()), isTrue);
    expect(finds('görüşürüz sekizde', row()), isFalse);
    expect(finds('"görüşürüz" "sekizde"', row()), isTrue);
    expect(finds('', row()), isTrue);
    expect(SearchQuery.parse('  ').isEmpty, isTrue);
  });

  test('it narrows down by app, sender, tag and state, in both languages', () {
    for (final query in ['app:whatsapp', 'uygulama:WhatsApp', 'from:ayşe', 'kimden:AYSE', 'is:unread', 'durum:okunmamış']) {
      expect(finds(query, row()), isTrue, reason: query);
    }
    for (final query in ['app:telegram', 'from:mehmet', 'is:starred', 'durum:silinmiş', 'tag:iş', 'has:photo']) {
      expect(finds(query, row()), isFalse, reason: query);
    }
    expect(finds('etiket:iş durum:yıldızlı sekiz', row(tags: 'İş,ev', starred: true)), isTrue);
    expect(finds('is:deleted app:whatsapp', row(deleted: true)), isTrue);
  });

  test('what a message brought', () {
    final voice = row(file: '/a.opus', type: 'audio/ogg');
    expect(finds('has:voice', voice), isTrue);
    expect(finds('içerik:ses', voice), isTrue);
    expect(finds('has:video', voice), isFalse);
    final video = row(image: '/a.jpg', file: '/a.mp4', type: 'video/mp4');
    expect(finds('has:video', video), isTrue);
    expect(finds('has:photo', video), isFalse);
    expect(finds('has:link', row(text: 'bkz. https://ornek.com/a')), isTrue);
  });

  test('days, as they are written here and there', () {
    expect(finds('on:2026-12-23', row()), isTrue);
    expect(finds('tarih:23.12.2026', row()), isTrue);
    expect(finds('before:2026-12-23', row()), isFalse);
    expect(finds('önce:24.12.2026', row()), isTrue);
    expect(finds('after:2026-12-22', row()), isTrue);
    expect(finds('sonra:23.12.2026', row()), isFalse);
  });

  test('what only looks like a filter is searched for', () {
    expect(finds('not:al', row(text: 'not:al ekmek')), isTrue);
    expect(finds('is:nonsense', row()), isFalse);
    expect(finds('https://ornek.com', row(text: 'bak https://ornek.com/a')), isTrue);
    expect(finds('on:31.02.2026', row()), isFalse);
    expect(SearchQuery.parse('saat 8:30').hasFilters, isFalse);
  });
}
