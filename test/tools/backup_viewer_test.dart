import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// The page that reads a backup on a computer or an iPhone, run without a
/// browser by `backup_viewer.mjs`. It repeats the app's rules in another
/// language, so this is what keeps the two together.
void main() {
  final node = _hasNode() ? null : 'needs Node.js';

  Map<String, dynamic> open(String path, [String password = '']) {
    final run = Process.runSync('node', ['test/tools/backup_viewer.mjs', path, password],
        stdoutEncoding: utf8, stderrEncoding: utf8);
    expect(run.exitCode, 0, reason: '${run.stderr}');
    return jsonDecode(run.stdout as String) as Map<String, dynamic>;
  }

  Map<String, dynamic> openPlain(Map<String, Object?> backup) {
    final folder = Directory.systemTemp.createTempSync('backup_viewer');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File('${folder.path}/a.nkbackup')..writeAsStringSync('NKPLAIN1:${jsonEncode(backup)}');
    return open(file.path);
  }

  Map<String, Object?> message(int at, String chat, String text) => {
        'packageName': 'com.whatsapp', 'title': chat, 'content': text, 'timestamp': 1766000000000 + at * 60000,
        'category': 'msg', 'messagingUser': chat, 'isGroupSummary': false, //
      };
  String key(String chat) => 'com.whatsapp\u0000$chat';

  test('hidden chats are at the end and folded away, as in the app', () {
    final read = openPlain({
      'notifications': [message(1, 'Ada', 'hello'), message(2, 'Bo', 'hi'), message(3, 'Cem', 'a secret')],
      'chats': {'hidden': [key('Cem')], 'pinned': [key('Ada')]},
    });
    expect(read['chats'], ['Ada', 'Bo', '1 hidden chat']);
    expect(read['messages'], ['hello'], reason: 'the first chat that is listed is open');
    expect(read['csv'], isNot(contains('secret')));
    expect(read['unfolded'], ['Ada', 'Bo', '1 hidden chat', 'Cem']);
    expect(read['unfoldedCsv'], contains('secret'));
    expect(read['folded'], ['Ada', 'Bo', '1 hidden chat']);
    // A search looks everywhere, also in the app.
    expect(read['found'], ['Cem']);
    expect(read['foundMessages'], ['a secret']);
  }, skip: node);

  test('a chat merged into a hidden one is hidden with it', () {
    final read = openPlain({
      'notifications': [message(1, 'Cem', 'one'), message(2, 'Cem iş', 'two')],
      'chats': {'hidden': [key('Cem')], 'partOf': {key('Cem iş'): key('Cem')}},
    });
    expect(read['chats'], ['1 hidden chat']);
    expect(read['messages'], isEmpty);
    expect(read['unfolded'], ['1 hidden chat', 'Cem']);
  }, skip: node);

  test('a backup the phone encrypted opens with its password only', () {
    for (final name in ['auto_backup', 'auto_backup_2_9_1']) {
      final path = 'test/fixtures/$name.nkbackup';
      expect(open(path, 'Parola')['status'], 'Wrong password, or the file was changed.');
      final read = open(path, 'parola');
      expect(read['status'], isEmpty);
      expect(read['csv'], contains('Mesaj 2 🙂'));
    }
  }, skip: node);

  test('photos and files behind the first line are not read, only counted', () {
    final folder = Directory.systemTemp.createTempSync('backup_viewer');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File('${folder.path}/a.nkbackup')
      ..writeAsBytesSync([
        ...utf8.encode('NKPLAIN1:${jsonEncode({'notifications': [message(1, 'Ada', 'hello')], 'files': 2})}\n'),
        for (var i = 0; i < 3 << 20; i++) i & 0xFF,
      ]);
    final read = open(file.path);
    expect(read['messages'], ['hello']);
    expect(read['files'], startsWith('2 photos and files are in this backup.'));
    expect(openPlain({'notifications': [message(1, 'Ada', 'hello')]})['files'], isEmpty);
  }, skip: node);

  test('a backup that is not arranged at all lists every chat', () {
    final read = openPlain({'notifications': [message(1, 'Ada', 'hello'), message(2, 'Bo', 'hi')]});
    expect(read['chats'], ['Bo', 'Ada']);
    expect(read, isNot(contains('unfolded')));
  }, skip: node);
}

bool _hasNode() {
  try {
    return Process.runSync('node', ['--version']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}
