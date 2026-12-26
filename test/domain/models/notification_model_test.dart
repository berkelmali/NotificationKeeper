import 'package:flutter_test/flutter_test.dart';
import 'package:app/domain/models/notification_model.dart';

void main() {
  NotificationModel message(String? content, {String? earlier, String? code, bool own = false, bool shredded = false}) =>
      NotificationModel(
        id: 1,
        packageName: 'com.whatsapp',
        title: 'Ayşe',
        content: content,
        timestamp: 0,
        isGroupSummary: false,
        isRead: false,
        isStarred: false,
        isOtp: code != null,
        extractedCode: code,
        codeShredded: shredded,
        isOwn: own,
        earlierText: earlier,
      );

  group('An edited message', () {
    final edited = message('Saat dokuzda', earlier: 'Saat yedide\u001ESaat sekizde');

    test('knows all it said before, the original first', () {
      expect(edited.isEdited, isTrue);
      expect(edited.earlierTexts, ['Saat yedide', 'Saat sekizde']);
      expect(message('Saat dokuzda').isEdited, isFalse);
      expect(message('Saat dokuzda').earlierTexts, isEmpty);
    });

    test('is found by what it said before', () {
      expect(edited.foldedText, contains('sekizde'));
      expect(edited.earlierTextSaying('yedi'), 'Saat yedide');
      expect(edited.earlierTextSaying('saat'), isNull, reason: 'it still says that');
      expect(edited.earlierTextSaying('onda'), isNull);
      expect(edited.earlierTextSaying(''), isNull);
    });

    test('comes over from the listener, and stays when something else changes', () {
      final read = NotificationModel.fromMap({
        'id': 1,
        'packageName': 'com.whatsapp',
        'content': 'Yoldayım',
        'timestamp': 0,
        'isOwn': true,
        'earlierText': 'Çıktım',
      }).copyWith(isRead: true);
      expect(read.isOwn, isTrue);
      expect(read.earlierTexts, ['Çıktım']);
    });
  });

  test('a code is there to copy unless it was shredded, or the owner sent it', () {
    expect(message('Kodun 482913', code: '482913').codeToCopy, '482913');
    expect(message('Kodun ••••••', code: '482913', shredded: true).codeToCopy, isNull);
    expect(message('Kodum 482913', code: '482913', own: true).codeToCopy, isNull);
    expect(message('Merhaba').codeToCopy, isNull);
  });

  group('NotificationModel.fromMap', () {
    test('parses a fully-populated map, including merged fields', () {
      final map = <Object?, Object?>{
        'id': 42,
        'packageName': 'com.whatsapp',
        'title': 'Alice',
        'content': 'Your code is 123456',
        'subText': null,
        'timestamp': 1000000,
        'category': 'msg',
        'groupKey': 'g1',
        'isGroupSummary': false,
        'messagingUser': 'Alice',
        'isRead': true,
        'isStarred': false,
        'tags': 'work,urgent',
        'isOtp': true,
        'extractedCode': '123456',
        'isPriorityFlagged': true,
        'imagePath': '/data/user/0/.../img.jpg',
        'recalledAt': 1000500,
        'codeShredded': false,
      };

      final model = NotificationModel.fromMap(map);

      expect(model.id, 42);
      expect(model.packageName, 'com.whatsapp');
      expect(model.isOtp, true);
      expect(model.extractedCode, '123456');
      expect(model.isPriorityFlagged, true);
      expect(model.imagePath, '/data/user/0/.../img.jpg');
      expect(model.recalledAt, 1000500);
      expect(model.isRecalled, true);
      expect(model.codeShredded, false);
    });

    test('accepts native boolean columns encoded as int 0/1 (SQLite/Room style)', () {
      final map = <Object?, Object?>{
        'id': 1,
        'packageName': 'com.example',
        'timestamp': 0,
        'isGroupSummary': 0,
        'isRead': 1,
        'isStarred': 0,
        'isOtp': 1,
        'isPriorityFlagged': 0,
      };

      final model = NotificationModel.fromMap(map);

      expect(model.isRead, true);
      expect(model.isStarred, false);
      expect(model.isOtp, true);
      expect(model.isPriorityFlagged, false);
    });

    test('defaults merged fields to false/null when the map omits them '
        '(guards against older cached data before the schema migration)', () {
      final map = <Object?, Object?>{
        'id': 1,
        'packageName': 'com.example',
        'timestamp': 0,
        'isGroupSummary': false,
      };

      final model = NotificationModel.fromMap(map);

      expect(model.isOtp, false);
      expect(model.extractedCode, isNull);
      expect(model.isPriorityFlagged, false);
      expect(model.imagePath, isNull);
      // New features A & B: a row written before the v7 migration carries
      // neither column, and must read back as "never recalled, never shredded"
      // rather than blowing up on a missing key.
      expect(model.recalledAt, isNull);
      expect(model.isRecalled, false);
      expect(model.codeShredded, false);
    });

    test('accepts the Recall Radar and Code Shredder flags in SQLite int form', () {
      final map = <Object?, Object?>{
        'id': 7,
        'packageName': 'com.whatsapp',
        'timestamp': 1700000000000,
        'isGroupSummary': 0,
        'recalledAt': 1700000005000,
        'codeShredded': 1,
      };

      final model = NotificationModel.fromMap(map);

      expect(model.isRecalled, true);
      expect(model.recalledAt, 1700000005000);
      expect(model.codeShredded, true);
    });
  });

  group('NotificationModel.hasImage (photo vault)', () {
    NotificationModel withPath(String? path) => NotificationModel(
          id: 1, packageName: 'com.whatsapp', timestamp: 0, isGroupSummary: false, imagePath: path);

    test('is false without a stored picture', () {
      expect(withPath(null).hasImage, false);
      expect(withPath('').hasImage, false);
    });

    test('is true once a picture path is stored', () {
      expect(withPath('/data/user/0/app/files/notification_images/x.jpg').hasImage, true);
    });
  });

  group('NotificationModel.isRecalled (new feature A)', () {
    test('is false while recalledAt is null', () {
      expect(_baseModel().isRecalled, false);
    });

    test('is true once a withdrawal timestamp has been recorded', () {
      expect(_baseModel(recalledAt: 1700000005000).isRecalled, true);
    });
  });

  group('NotificationModel.tagList', () {
    test('splits comma-separated tags and trims whitespace', () {
      final model = _baseModel(tags: 'work, urgent ,billing');
      expect(model.tagList, ['work', 'urgent', 'billing']);
    });

    test('returns an empty list when tags is null', () {
      final model = _baseModel(tags: null);
      expect(model.tagList, isEmpty);
    });

    test('returns an empty list when tags is an empty string', () {
      final model = _baseModel(tags: '');
      expect(model.tagList, isEmpty);
    });

    test('drops empty segments from malformed input like "a,,b"', () {
      final model = _baseModel(tags: 'a,,b');
      expect(model.tagList, ['a', 'b']);
    });
  });

  group('NotificationModel.copyWith', () {
    test('overrides only the specified fields, keeping the rest', () {
      final original = _baseModel(isOtp: false, isPriorityFlagged: false);
      final updated = original.copyWith(isPriorityFlagged: true);

      expect(updated.isPriorityFlagged, true);
      // Untouched fields must survive the copy unchanged.
      expect(updated.isOtp, original.isOtp);
      expect(updated.id, original.id);
      expect(updated.packageName, original.packageName);
    });

    test('copyWith with no arguments returns an equivalent object', () {
      final original = _baseModel();
      final copy = original.copyWith();

      expect(copy.id, original.id);
      expect(copy.imagePath, original.imagePath);
      expect(copy.extractedCode, original.extractedCode);
    });
  });

  test('hasLink knows an address, and what only looks like one', () {
    bool has(String text) => NotificationModel(
          id: 1,
          packageName: 'a',
          content: text,
          timestamp: 1,
          isGroupSummary: false,
        ).hasLink;
    for (final text in [
      'https://example.org',
      'Bak: http://192.168.1.5/kapi',
      'www.turkiye.gov.tr adresinden',
      'Kargon: aras.link/a1B2',
      't.me/kanal',
      'trendyol.com',
      'Ayrıntı e-devlet.gov.tr.',
      'BANKA.COM.TR adresini aç',
    ]) {
      expect(has(text), isTrue, reason: text);
    }
    for (final text in [
      'Merhaba',
      'Saat 15.30 ya da 16.00',
      'Tamam.Olur',
      'ali@gmail.com',
      'ali.veli@firma.com.tr yaz',
      'Fiyat 1.250/ay',
      'gel.net konuşalım',
      'sonuc.computer',
      '',
    ]) {
      expect(has(text), isFalse, reason: text);
    }
  });
}

/// Small helper to build a valid model without repeating every required
/// field in each test case.
NotificationModel _baseModel({
  bool isOtp = false,
  bool isPriorityFlagged = false,
  String? tags,
  int? recalledAt,
  bool codeShredded = false,
}) {
  return NotificationModel(
    id: 1,
    packageName: 'com.example.app',
    timestamp: 1700000000000,
    isGroupSummary: false,
    tags: tags,
    isOtp: isOtp,
    isPriorityFlagged: isPriorityFlagged,
    imagePath: '/tmp/img.jpg',
    extractedCode: isOtp ? '000000' : null,
    recalledAt: recalledAt,
    codeShredded: codeShredded,
  );
}
