import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:pointycastle/export.dart' as pc;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/data/repositories/notification_repository.dart';
import 'package:app/data/services/backup_service.dart';
import 'package:app/domain/models/chat_book.dart';
import 'package:app/domain/models/conversation.dart';

/// Writes with few hash rounds, which are what takes the time. How many the app
/// uses has a test of its own.
BackupService quickBackups() => BackupService(NotificationRepository(), iterations: 1000);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.example.notification_keeper/notifications');
  late Directory tempDir;
  late List<MethodCall> nativeCalls;

  // How many of the restored rows the fake archive already has.
  var alreadyHere = 0;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('backup_service_test_');
    nativeCalls = [];
    alreadyHere = 0;

    // Fakes the native side so these tests run on plain `flutter test`
    // without a device/emulator. Mirrors the shape of what MainActivity.kt
    // actually returns for each method.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      nativeCalls.add(call);
      switch (call.method) {
        case 'getAllNotifications':
          return [
            {
              'id': 1,
              'packageName': 'com.whatsapp',
              'title': 'Alice',
              'content': 'Your code is 123456',
              'subText': null,
              'timestamp': 1700000000000,
              'category': null,
              'groupKey': null,
              'isGroupSummary': false,
              'messagingUser': 'Alice',
              'isRead': false,
              'isStarred': true,
              'tags': 'work',
              'isOtp': true,
              'extractedCode': '123456',
              'isPriorityFlagged': false,
              'imagePath': null,
              'isOwn': true,
              'earlierText': 'Your code is 111111',
              'sourceDevice': 'Evdeki Cihaz',
            },
          ];
        case 'getMonitoredApps':
          return [
            {
              'packageName': 'com.whatsapp',
              'appName': 'WhatsApp',
              'isMonitored': true,
              'notificationCount': 1,
              'snoozedUntil': null,
            },
          ];
        case 'getKeywords':
          return ['urgent', 'invoice'];
        case 'getRetentionDays':
          return 30;
        case 'restoreNotifications':
          final items = call.arguments['notifications'] as List;
          return {'restored': items.length - alreadyHere, 'skipped': alreadyHere};
        case 'setAppsMonitored':
          return true;
        case 'updateKeywords':
          return true;
        case 'setRetentionDays':
          return true;
        default:
          throw MissingPluginException('Unmocked method: ${call.method}');
      }
    });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('BackupService.createBackup', () {
    test('writes a plaintext file (NKPLAIN1: header) when no passphrase is given', () async {
      final service = quickBackups();
      final path = await service.createBackup(directoryOverride: tempDir);

      final content = await File(path).readAsString();
      expect(content.startsWith('NKPLAIN1:'), true);
      expect(content, contains('com.whatsapp'));
      expect(content, contains('123456'));
    });

    test('writes an encrypted file (NKENC4: header) when a passphrase is given, '
        'and the plaintext content is not visible anywhere in the file', () async {
      final service = quickBackups();
      final path = await service.createBackup(
        passphrase: 'correct horse battery staple',
        directoryOverride: tempDir,
      );

      final content = await File(path).readAsString();
      expect(content.startsWith('NKENC4:'), true);
      // The whole point of encryption: sensitive captured content (like an
      // OTP code) must not appear in cleartext in the encrypted file.
      expect(content, isNot(contains('123456')));
      expect(content, isNot(contains('com.whatsapp')));
    });

    test('encrypting the same archive twice produces different ciphertext '
        '(regression: the IV used to be a fixed block of zero bytes, which made '
        'AES-CBC deterministic and leaked how much two backups had in common)',
        () async {
      final service = quickBackups();

      final first = await File(await service.createBackup(
        passphrase: 'same-passphrase-both-times',
        directoryOverride: tempDir,
      )).readAsString();
      final second = await File(await service.createBackup(
        passphrase: 'same-passphrase-both-times',
        directoryOverride: tempDir,
      )).readAsString();

      // Both are encrypted...
      expect(first.startsWith('NKENC4:'), true);
      expect(second.startsWith('NKENC4:'), true);
      // ...with different IVs, so the payloads cannot match.
      // NKENC4:<iterations>:<salt>:<iv>:<ciphertext>:<mac> - the IV is field 2.
      final firstIv = first.substring('NKENC4:'.length).split(':')[2];
      final secondIv = second.substring('NKENC4:'.length).split(':')[2];
      expect(firstIv, isNot(equals(secondIv)));
      expect(first, isNot(equals(second)));
    });

    test('writes the current NKENC4 header with a per-file salt, an iteration '
        'count and a 32-byte MAC, so the KDF cost can be raised later without '
        'stranding old files',
        () async {
      final service = BackupService(NotificationRepository());

      final first = await File(await service.createBackup(
        passphrase: 'salted',
        directoryOverride: tempDir,
      )).readAsString();
      final second = await File(await service.createBackup(
        passphrase: 'salted',
        directoryOverride: tempDir,
      )).readAsString();

      // NKENC4:<iterations>:<salt>:<iv>:<ciphertext>:<mac>
      final parts = first.substring('NKENC4:'.length).split(':');
      expect(parts.length, 5);
      expect(int.parse(parts[0]), greaterThanOrEqualTo(100000));
      expect(base64Decode(parts[1]).length, 16);
      expect(base64Decode(parts[4]).length, 32);

      // Salt must differ per file, or it is not doing its job.
      final secondSalt = second.substring('NKENC4:'.length).split(':')[1];
      expect(parts[1], isNot(equals(secondSalt)));
    });

    test('a randomly-IV\'d backup still round-trips with its passphrase', () async {
      final service = quickBackups();
      final path = await service.createBackup(
        passphrase: 'random-iv-round-trip',
        directoryOverride: tempDir,
      );

      final result = await service.restoreBackup(
        filePath: path,
        passphrase: 'random-iv-round-trip',
      );

      expect(result.isSuccess, true);
      expect(result.restoredCount, 1);
    });

    test('gathers data from all four repository calls', () async {
      final service = quickBackups();
      await service.createBackup(directoryOverride: tempDir);

      final calledMethods = nativeCalls.map((c) => c.method).toSet();
      expect(
        calledMethods,
        containsAll([
          'getAllNotifications',
          'getMonitoredApps',
          'getKeywords',
          'getRetentionDays',
        ]),
      );
    });
  });

  group('BackupService.restoreBackup round-trip', () {
    test('an unencrypted backup restores successfully', () async {
      final service = quickBackups();
      final path = await service.createBackup(directoryOverride: tempDir);

      final result = await service.restoreBackup(filePath: path);

      expect(result.isSuccess, true);
      expect(result.restoredCount, 1);
      final restored = nativeCalls.singleWhere((c) => c.method == 'restoreNotifications');
      final row = (restored.arguments['notifications'] as List).single as Map;
      expect(row['isOwn'], isTrue);
      expect(row['earlierText'], 'Your code is 111111');
      expect(row['sourceDevice'], 'Evdeki Cihaz');
    });

    test('an encrypted backup restores successfully with the correct passphrase', () async {
      final service = quickBackups();
      final path = await service.createBackup(
        passphrase: 'hunter2-but-better',
        directoryOverride: tempDir,
      );

      final result = await service.restoreBackup(
        filePath: path,
        passphrase: 'hunter2-but-better',
      );

      expect(result.isSuccess, true);
      expect(result.restoredCount, 1);
    });

    test('an encrypted backup fails gracefully with the WRONG passphrase '
        '(must not throw, and must not silently "succeed" with garbage data)', () async {
      final service = quickBackups();
      final path = await service.createBackup(
        passphrase: 'the-real-passphrase',
        directoryOverride: tempDir,
      );

      final result = await service.restoreBackup(
        filePath: path,
        passphrase: 'a-completely-wrong-guess',
      );

      expect(result.isSuccess, false);
      expect(result.failure, RestoreFailure.wrongPassphraseOrChanged);
      expect(nativeCalls.map((c) => c.method), isNot(contains('restoreNotifications')));
    });

    test('an encrypted backup fails gracefully when no passphrase is supplied at all', () async {
      final service = quickBackups();
      final path = await service.createBackup(
        passphrase: 'set-on-creation',
        directoryOverride: tempDir,
      );

      final result = await service.restoreBackup(filePath: path);

      expect(result.isSuccess, false);
      expect(result.failure, RestoreFailure.passphraseNeeded);
    });

    test('a legacy NKENC1 backup (unsalted SHA-256 key, written before the '
        'PBKDF2 change) still restores - upgrading must not orphan the files '
        'users already have', () async {
      // Build a file exactly the way the old implementation did.
      const passphrase = 'an-old-backup';
      final payload = jsonEncode({
        'formatVersion': 1,
        'exportedAt': '2025-01-01T00:00:00.000',
        'app': 'Notification Keeper',
        'notifications': [
          {
            'packageName': 'com.whatsapp',
            'title': 'Alice',
            'content': 'Hello from the past',
            'timestamp': 1700000000000,
            'isGroupSummary': false,
            'isRead': false,
            'isStarred': false,
            'isOtp': false,
            'isPriorityFlagged': false,
          }
        ],
        'monitoredPackageNames': <String>[],
        'priorityKeywords': <String>[],
        'retentionDays': 7,
      });

      final legacyKey =
          enc.Key(Uint8List.fromList(sha256.convert(utf8.encode(passphrase)).bytes));
      final legacyIv = enc.IV.fromLength(16); // the old all-zero IV
      final legacyCipher = enc
          .Encrypter(enc.AES(legacyKey, mode: enc.AESMode.cbc))
          .encrypt(payload, iv: legacyIv);

      final legacyFile = File('${tempDir.path}/legacy.nkbackup');
      await legacyFile
          .writeAsString('NKENC1:${legacyIv.base64}:${legacyCipher.base64}');

      final service = quickBackups();
      final result = await service.restoreBackup(
        filePath: legacyFile.path,
        passphrase: passphrase,
      );

      expect(result.isSuccess, true);
      expect(result.restoredCount, 1);
    });

    test('a legacy NKENC1 backup with the wrong passphrase still fails cleanly',
        () async {
      final key =
          enc.Key(Uint8List.fromList(sha256.convert(utf8.encode('right')).bytes));
      final iv = enc.IV.fromLength(16);
      final cipher = enc
          .Encrypter(enc.AES(key, mode: enc.AESMode.cbc))
          .encrypt('{"notifications":[]}', iv: iv);

      final legacyFile = File('${tempDir.path}/legacy_wrong.nkbackup');
      await legacyFile.writeAsString('NKENC1:${iv.base64}:${cipher.base64}');

      final service = quickBackups();
      final result = await service.restoreBackup(
        filePath: legacyFile.path,
        passphrase: 'wrong',
      );

      expect(result.isSuccess, false);
      expect(result.failure, RestoreFailure.wrongPassphraseOrChanged);
    });

    test('restoring a non-existent file fails gracefully instead of throwing', () async {
      final service = quickBackups();
      final result = await service.restoreBackup(
        filePath: '${tempDir.path}/does_not_exist.nkbackup',
      );

      expect(result.isSuccess, false);
    });

    test('restoring a file that is not a Notification Keeper backup at all '
        'fails gracefully with a clear message', () async {
      final foreignFile = File('${tempDir.path}/random.txt');
      await foreignFile.writeAsString('just some unrelated text content');

      final service = quickBackups();
      final result = await service.restoreBackup(filePath: foreignFile.path);

      expect(result.isSuccess, false);
      expect(result.failure, RestoreFailure.notABackup);
    });

    test('restoring pushes settings (keywords, retention) back through the repository', () async {
      final service = quickBackups();
      final path = await service.createBackup(directoryOverride: tempDir);

      nativeCalls.clear();
      await service.restoreBackup(filePath: path);

      final calledMethods = nativeCalls.map((c) => c.method).toSet();
      expect(calledMethods, contains('restoreNotifications'));
      expect(calledMethods, contains('updateKeywords'));
      expect(calledMethods, contains('setRetentionDays'));
    });
  });

  group('BackupService integrity (NKENC4)', () {
    Future<String> encryptedBackup(String passphrase) async {
      final service = quickBackups();
      return File(await service.createBackup(passphrase: passphrase, directoryOverride: tempDir)).readAsString();
    }

    Future<BackupRestoreResult> restoreText(String content, String passphrase) async {
      final file = File('${tempDir.path}/edited.nkbackup');
      await file.writeAsString(content);
      return quickBackups().restoreBackup(filePath: file.path, passphrase: passphrase);
    }

    /// Changes one character of [field] (0 = iterations ... 4 = MAC) to
    /// another valid base64 character, so only the MAC can notice.
    String tamper(String content, int field) {
      final parts = content.substring('NKENC4:'.length).split(':');
      final value = parts[field];
      final i = value.length ~/ 2;
      final swapped = value[i] == 'A' ? 'B' : 'A';
      parts[field] = value.replaceRange(i, i + 1, swapped);
      return 'NKENC4:${parts.join(':')}';
    }

    for (final (field, name) in [(1, 'salt'), (2, 'IV'), (3, 'ciphertext'), (4, 'MAC')]) {
      test('a file with one changed character in its $name is refused before anything is restored', () async {
        final original = await encryptedBackup('tamper-proof');
        final result = await restoreText(tamper(original, field), 'tamper-proof');

        expect(result.isSuccess, false);
        expect(result.failure, RestoreFailure.wrongPassphraseOrChanged);
        expect(nativeCalls.map((c) => c.method), isNot(contains('restoreNotifications')));
      });
    }

    test('a lowered iteration count is refused too (it is covered by the MAC)', () async {
      final original = await encryptedBackup('tamper-proof');
      final parts = original.substring('NKENC4:'.length).split(':');
      parts[0] = '${int.parse(parts[0]) - 1}';
      final result = await restoreText('NKENC4:${parts.join(':')}', 'tamper-proof');

      expect(result.failure, RestoreFailure.wrongPassphraseOrChanged);
    });

    test('an absurd iteration count is refused without hashing for minutes', () async {
      final original = await encryptedBackup('tamper-proof');
      final parts = original.substring('NKENC4:'.length).split(':');
      parts[0] = '2000000000';
      final stopwatch = Stopwatch()..start();
      final result = await restoreText('NKENC4:${parts.join(':')}', 'tamper-proof');

      expect(result.failure, RestoreFailure.unreadable);
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 5)));
    });

    test('an NKENC2 backup written by 2.0.0 (no MAC) still restores', () async {
      // Built exactly the way 2.0.0 wrote it: PBKDF2-HMAC-SHA256 key, random
      // salt and IV, AES-256-CBC, no MAC. A low iteration count keeps the test
      // fast; the count travels in the file.
      const passphrase = 'written-by-2.0.0';
      const iterations = 1000;
      final payload = jsonEncode({
        'formatVersion': 1,
        'notifications': [
          {
            'packageName': 'com.whatsapp',
            'title': 'Alice',
            'content': 'From 2.0.0',
            'timestamp': 1700000000000,
          }
        ],
      });
      final salt = Uint8List.fromList(List<int>.generate(16, (i) => i * 7));
      final derivator = pc.PBKDF2KeyDerivator(pc.HMac(pc.SHA256Digest(), 64))
        ..init(pc.Pbkdf2Parameters(salt, iterations, 32));
      final key = enc.Key(derivator.process(Uint8List.fromList(utf8.encode(passphrase))));
      final iv = enc.IV.fromSecureRandom(16);
      final cipher = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc)).encrypt(payload, iv: iv);

      final result = await restoreText(
        'NKENC2:$iterations:${base64Encode(salt)}:${iv.base64}:${cipher.base64}',
        passphrase,
      );

      expect(result.isSuccess, true);
      expect(result.restoredCount, 1);
    });
  });

  test('a long archive is much smaller encrypted than it is as it stands', () async {
    final row = {'id': 1, 'packageName': 'com.whatsapp', 'title': 'Ayşe', 'timestamp': 1700000000000, 'isGroupSummary': false};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'getAllNotifications'
          ? [for (var i = 0; i < 500; i++) {...row, 'id': i, 'content': 'Mesaj $i', 'timestamp': 1700000000000 + i * 977}]
          : call.method == 'getRetentionDays' ? 0 : null,
    );
    Future<int> size(String? passphrase) async =>
        File(await quickBackups().createBackup(passphrase: passphrase, directoryOverride: tempDir)).length();
    expect(await size('parola') * 5, lessThan(await size(null)));
  });

  group('BackupService restoring what is already there', () {
    test('rows the archive already has are reported as skipped, not restored', () async {
      final service = quickBackups();
      final path = await service.createBackup(directoryOverride: tempDir);
      alreadyHere = 1;

      final result = await service.restoreBackup(filePath: path);

      expect(result.isSuccess, true);
      expect(result.restoredCount, 0);
      expect(result.skippedCount, 1);
    });
  });

  // Android writes the automatic backup without the app (BackupWriter.kt). This
  // file came from there; its own tests check that it still writes the same.
  // The other is from 2.9.1, which did not compress.
  for (final name in ['auto_backup', 'auto_backup_2_9_1']) {
    test('what Android writes on its own is restored like any other backup ($name)', () async {
    final tools = <String, Object?>{};
    const toolsChannel = MethodChannel('com.example.notification_keeper/tools');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(toolsChannel, (call) async {
      tools[call.method] = call.arguments;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(toolsChannel, null));

    final service = quickBackups();
    final path = 'test/fixtures/$name.nkbackup';
    final wrong = await service.restoreBackup(filePath: path, passphrase: 'Parola');
    expect(wrong.failure, RestoreFailure.wrongPassphraseOrChanged);
    expect(nativeCalls, isEmpty);

    final result = await service.restoreBackup(filePath: path, passphrase: 'parola');
    expect(result.isSuccess, isTrue);
    final rows = (nativeCalls.singleWhere((c) => c.method == 'restoreNotifications').arguments['notifications'] as List)
        .cast<Map<Object?, Object?>>();
    expect(rows, hasLength(3));
    expect(rows.last['content'], 'Mesaj 2 🙂 "tırnak"');
    expect(rows.last['isOwn'], isTrue);
    expect(rows.first['tags'], 'iş');
    expect(rows[1]['recalledAt'], 1800000005000);
    expect(result.settings!.quietHoursEnabled, isTrue);
    expect(result.settings!.quietHoursStart, 23 * 60);
    expect(result.settings!.priorityKeywords, unorderedEquals(['kargo', 'acil']));
    expect(result.settings!.retentionDays, 90);
    expect(result.chats.toJson()['pinned'], hasLength(1));
    expect((tools['setRules'] as Map)['rules'], contains('Kargo'));
    expect((tools['setDigestTimes'] as Map)['times'], [540, 1080]);
  });
  }

  group('Photos, files and choices for single apps', () {
    const toolsChannel = MethodChannel('com.example.notification_keeper/tools');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    late List<MethodCall> asked;
    late Object? Function(MethodCall call) answer;

    List<Object?> argumentsOf(String method) => [for (final call in asked) if (call.method == method) call.arguments];

    setUp(() {
      asked = [];
      answer = (_) => null;
      messenger.setMockMethodCallHandler(toolsChannel, (call) async {
        asked.add(call);
        return answer(call);
      });
      messenger.setMockMethodCallHandler(channel, (call) async {
        nativeCalls.add(call);
        if (call.method != 'restoreNotifications') return null;
        return {'restored': 1, 'skipped': 1, 'rows': Int64List.fromList([7, 9])};
      });
    });
    tearDown(() => messenger.setMockMethodCallHandler(toolsChannel, null));

    /// What Android writes: the backup, and behind its first line what is no text.
    Future<String> file(Map<String, Object?> data) async {
      final file = File('${tempDir.path}/with_files.nkbackup');
      await file.writeAsBytes([...utf8.encode('NKPLAIN1:${jsonEncode(data)}\n'), 0xFF, 0xFE, 0x0A, 0, 0xC3]);
      return file.path;
    }

    test('the files go to the rows the notifications have now', () async {
      answer = (call) => call.method == 'restoreFiles' ? {'added': 2, 'known': 1} : null;
      final path = await file({'notifications': [{'title': 'Ayşe'}, {'title': 'Can'}], 'files': 4});
      final result = await quickBackups().restoreBackup(filePath: path);
      expect(result.isSuccess, isTrue);
      expect((result.filesRestored, result.filesMissing), (2, 1));
      expect(argumentsOf('restoreFiles'), [{'path': path, 'password': null, 'rows': [7, 9]}]);
    });

    test('when none can be read, all are missing and the rest is there', () async {
      answer = (call) => call.method == 'restoreFiles' ? throw PlatformException(code: 'x') : null;
      final result = await quickBackups().restoreBackup(filePath: await file({'notifications': [], 'files': 4}));
      expect(result.isSuccess, isTrue);
      expect(result.restoredCount, 1);
      expect((result.filesRestored, result.filesMissing), (0, 4));
    });

    test('a backup without files asks for none', () async {
      final result = await quickBackups().restoreBackup(filePath: await file({'notifications': []}));
      expect(result.filesMissing, 0);
      expect(argumentsOf('restoreFiles'), isEmpty);
    });

    test('Android writes the one with files, or says that there is no room', () async {
      answer = (call) => call.method == 'writeBackup' ? '/cache/a.nkbackup' : null;
      expect(await quickBackups().createBackupWithFiles(passphrase: 'parola'), '/cache/a.nkbackup');
      expect(argumentsOf('writeBackup'), [{'password': 'parola'}]);
      answer = (_) => null;
      expect(await quickBackups().createBackupWithFiles(), isNull);
      answer = (_) => throw PlatformException(code: 'x');
      expect(quickBackups().createBackupWithFiles(), throwsA(isA<PlatformException>()));
    });

    test('what was chosen for single apps goes along and comes back', () async {
      answer = (call) => call.method == 'appChoices'
          ? {
              'com.bank': {'titleOnly': true, 'retentionDays': 7},
              'com.chat': {'retentionDays': 0},
            }
          : null;
      messenger.setMockMethodCallHandler(channel, (call) async => null);
      final path = await quickBackups().createBackup(
        directoryOverride: tempDir, settings: const BackupSettings(blockScreenshots: true),
      );
      final result = await quickBackups().restoreBackup(filePath: path);
      expect(result.settings!.blockScreenshots, isTrue);
      expect(argumentsOf('setTitleOnly'), [{'packageName': 'com.bank', 'on': true}]);
      expect(argumentsOf('setAppRetention'), [
        {'packageName': 'com.bank', 'days': 7},
        {'packageName': 'com.chat', 'days': 0},
      ]);
    });

    test('nonsense in their place does no harm', () async {
      final path = await file({
        'notifications': [], 'files': 'many',
        'appChoices': {'a': 5, 'b': {'retentionDays': -3, 'titleOnly': 'yes'}, 'c': {'retentionDays': 1}},
      });
      final result = await quickBackups().restoreBackup(filePath: path);
      expect(result.isSuccess, isTrue);
      expect(argumentsOf('setTitleOnly'), isEmpty);
      expect(argumentsOf('setAppRetention'), [{'packageName': 'c', 'days': 1}]);
    });
  });

  group('Hidden apps in a backup', () {
    const toolsChannel = MethodChannel('com.example.notification_keeper/tools');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    late List<String> hidden;
    late Object? answer;

    setUp(() {
      hidden = ['com.whatsapp'];
      answer = true;
      messenger.setMockMethodCallHandler(toolsChannel, (call) async {
        nativeCalls.add(call);
        if (call.method == 'hiddenApps') return hidden;
        if (call.method != 'setHiddenApps') return null;
        if (answer == true) hidden = [...(call.arguments['packages'] as List).cast<String>()];
        return answer;
      });
    });
    tearDown(() => messenger.setMockMethodCallHandler(toolsChannel, null));

    /// What a phone gets that hides [there] itself.
    Future<BackupRestoreResult> restoredOn(List<String> there) async {
      final path = await quickBackups().createBackup(directoryOverride: tempDir);
      nativeCalls.clear();
      hidden = there;
      return quickBackups().restoreBackup(filePath: path);
    }

    test('are hidden again before any of their notifications are back', () async {
      final result = await restoredOn(['com.bank']);
      expect(result.isSuccess, isTrue);
      expect(hidden, unorderedEquals(['com.bank', 'com.whatsapp']));
      final order = nativeCalls.map((c) => c.method).toList();
      expect(order.indexOf('setHiddenApps'), lessThan(order.indexOf('restoreNotifications')));
    });

    test('nothing comes back when they could not be hidden', () async {
      answer = null;
      final result = await restoredOn([]);
      expect(result.failure, RestoreFailure.restoreFailed);
      expect(nativeCalls.map((c) => c.method), isNot(contains('restoreNotifications')));
    });

    test('are not mentioned when there are none, and nothing on the phone changes', () async {
      hidden = [];
      final path = await quickBackups().createBackup(directoryOverride: tempDir);
      expect(await File(path).readAsString(), isNot(contains('hiddenApps')));
      hidden = ['com.bank'];
      nativeCalls.clear();
      final result = await quickBackups().restoreBackup(filePath: path);
      expect(result.isSuccess, isTrue);
      expect(nativeCalls.map((c) => c.method), isNot(contains('setHiddenApps')));
    });
  });

  group('BackupService settings', () {
    test('a backup carries the Settings choices, and a restore gives them back', () async {
      final service = quickBackups();
      const choices = BackupSettings(
        quietHoursEnabled: true,
        quietHoursStart: 23 * 60,
        quietHoursEnd: 7 * 60 + 30,
        otpShredMinutes: 15,
        capturePhotos: false,
        instantAlertsEnabled: false,
      );
      final path = await service.createBackup(
        passphrase: 'settings travel too',
        directoryOverride: tempDir,
        settings: choices,
      );

      final result = await service.restoreBackup(filePath: path, passphrase: 'settings travel too');

      expect(result.isSuccess, true);
      final settings = result.settings!;
      expect(settings.quietHoursEnabled, true);
      expect(settings.quietHoursStart, 23 * 60);
      expect(settings.quietHoursEnd, 7 * 60 + 30);
      expect(settings.otpShredMinutes, 15);
      expect(settings.capturePhotos, false);
      expect(settings.instantAlertsEnabled, false);
      // Keyword Radar and cleanup come from the native side, as before.
      expect(settings.priorityKeywords, ['urgent', 'invoice']);
      expect(settings.retentionDays, 30);
    });

    test('a backup carries how the chats were arranged, and one without that brings none', () async {
      final service = quickBackups();
      final ayse = Conversation.keyFor('com.whatsapp', 'Ayşe');
      final book = const ChatBook()
          .named(ayse, 'Ablam')
          .merged(ayse, Conversation.keyFor('org.telegram.messenger', 'Ayşe Yılmaz'))
          .withPinned(ayse, true)
          .withHidden(Conversation.keyFor('com.whatsapp', 'Aile'), true);
      final path = await service.createBackup(directoryOverride: tempDir, chats: book);
      expect((await service.restoreBackup(filePath: path)).chats.toJson(), book.toJson());

      final without = await service.createBackup(directoryOverride: tempDir);
      expect((await service.restoreBackup(filePath: without)).chats.toJson(), const ChatBook().toJson());
    });

    test('a backup made before 2.0.4 brings back its keywords and cleanup, and leaves the rest alone', () async {
      final file = File('${tempDir.path}/old.nkbackup');
      await file.writeAsString('NKPLAIN1:${jsonEncode({
        'formatVersion': 1,
        'notifications': [],
        'monitoredPackageNames': [],
        'priorityKeywords': ['acil'],
        'retentionDays': 7,
      })}');

      final result = await quickBackups().restoreBackup(filePath: file.path);

      expect(result.isSuccess, true);
      final settings = result.settings!;
      expect(settings.priorityKeywords, ['acil']);
      expect(settings.retentionDays, 7);
      expect(settings.quietHoursEnabled, isNull);
      expect(settings.quietHoursStart, isNull);
      expect(settings.otpShredMinutes, isNull);
      expect(settings.capturePhotos, isNull);
      expect(settings.instantAlertsEnabled, isNull);
    });

    test('a settings block with nonsense in it is ignored, not trusted', () {
      final settings = BackupSettings.fromBackup({
        'priorityKeywords': [],
        'settings': {'quietHoursEnabled': 'yes', 'quietHoursStart': 99999, 'otpShredMinutes': 5},
      });

      expect(settings.priorityKeywords, isNull);
      expect(settings.quietHoursEnabled, isNull);
      expect(settings.quietHoursStart, isNull);
      expect(settings.otpShredMinutes, 5);
    });
  });
}
