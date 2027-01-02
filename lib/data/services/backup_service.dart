import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:path_provider/path_provider.dart';
import 'package:pointycastle/export.dart' as pc;
import '../../domain/models/chat_book.dart';
import '../../domain/rules/rule.dart';
import '../repositories/notification_repository.dart';
import '../repositories/tools_repository.dart';

/// New feature: real round-trip backup/restore, with optional passphrase-based
/// encryption. Backups are plain JSON (optionally AES-256-CBC encrypted and
/// authenticated) so they're portable and future-proof, rather than raw DB
/// files.
///
/// File format: a short plaintext header, then either the raw JSON or an
/// encrypted payload.
///
/// ```text
/// NKPLAIN1:<json>
/// NKENC4:<iterations>:<b64 salt>:<b64 iv>:<b64 ciphertext>:<b64 mac>   (current)
/// NKENC3:<iterations>:<b64 salt>:<b64 iv>:<b64 ciphertext>:<b64 mac>   (read-only)
/// NKENC2:<iterations>:<b64 salt>:<b64 iv>:<b64 ciphertext>             (read-only)
/// NKENC1:<b64 iv>:<b64 ciphertext>                                     (legacy, read-only)
/// ```
///
/// A backup with photos and files has this as its first line. They follow it,
/// each encrypted by itself, and are written and read by Android alone
/// (MediaBackup.kt): they need not fit into memory.
///
/// What `NKENC4` encrypts is the JSON compressed with gzip; `NKENC3` encrypted it
/// as it is, and is the same otherwise. The plain one stays readable text.
///
/// ## Integrity
///
/// `NKENC4` ends with an HMAC-SHA256 over everything before it - header,
/// iteration count, salt, IV and ciphertext (encrypt-then-MAC). It is checked,
/// in constant time, before anything is decrypted, so a file that was changed
/// in any way is refused as a whole. `NKENC2` had no MAC: a changed file was
/// only noticed if it happened to break the padding or the JSON.
///
/// ## Key derivation
///
/// All but `NKENC1` derive their keys with PBKDF2-HMAC-SHA256 over a random
/// 16-byte salt; those with a MAC take 64 bytes, the first half for AES-256 and
/// the second for the MAC. The old `NKENC1` format used a bare SHA-256 of the
/// passphrase: one hash invocation, no salt, so an attacker holding a backup
/// file could try candidate passphrases at the speed of raw hashing, and a
/// precomputed table worked against every user at once. PBKDF2 makes each
/// guess cost [_pbkdf2Iterations] hash rounds and the salt makes the work
/// per-file.
///
/// The iteration count and salt are stored in the file rather than hardcoded in
/// the reader, so the count can be raised later without stranding backups that
/// were written under the old one. `NKENC1` files still restore - they carry
/// their own parameters too, just weaker ones.
class BackupService {
  final NotificationRepository repository;
  final ToolsRepository tools = const ToolsRepository();

  /// How many hash rounds a new backup's keys cost. A file says how many it was
  /// written with, so tests can write theirs with few.
  final int _iterations;

  BackupService(this.repository, {@visibleForTesting int iterations = _pbkdf2Iterations}) : _iterations = iterations;

  static const String _plainHeader = 'NKPLAIN1:';

  /// Legacy header: unsalted SHA-256 key derivation. Read, never written.
  static const String _legacyEncHeader = 'NKENC1:';

  /// Salted PBKDF2 key derivation, no MAC (2.0.0). Read, never written.
  static const String _unauthenticatedEncHeader = 'NKENC2:';

  /// Salted PBKDF2 key derivation plus an HMAC (2.0.1 to 2.9.1). Read, never written.
  static const String _uncompressedEncHeader = 'NKENC3:';

  /// Current header: the same, with the JSON compressed.
  static const String _encHeader = 'NKENC4:';

  static const int _backupFormatVersion = 1;

  /// Chosen so a wrong-guess attempt costs real work while a legitimate
  /// restore on a mid-range phone still finishes in well under a second -
  /// PBKDF2 here is pure Dart, not a native implementation.
  static const int _pbkdf2Iterations = 120000;
  static const int _saltLength = 16;

  /// The iteration count is read from the file before anything in it can be
  /// verified, so a crafted file could otherwise ask for days of hashing.
  static const int _maxPbkdf2Iterations = 1000000;

  /// Legacy `NKENC1` derivation. Kept only so older backups keep restoring.
  enc.Key _deriveLegacyKey(String passphrase) {
    final hash = sha256.convert(utf8.encode(passphrase));
    return enc.Key(Uint8List.fromList(hash.bytes));
  }

  Uint8List _pbkdf2(String passphrase, Uint8List salt, int iterations, int length) {
    final derivator = pc.PBKDF2KeyDerivator(pc.HMac(pc.SHA256Digest(), 64))
      ..init(pc.Pbkdf2Parameters(salt, iterations, length));
    return derivator.process(Uint8List.fromList(utf8.encode(passphrase)));
  }

  /// `NKENC2`'s single AES key.
  enc.Key _deriveKey(String passphrase, Uint8List salt, int iterations) =>
      enc.Key(_pbkdf2(passphrase, salt, iterations, 32));

  /// The AES key and the MAC key of `NKENC3` and `NKENC4`, from one 64-byte derivation.
  ({enc.Key aes, Uint8List mac}) _deriveKeys(String passphrase, Uint8List salt, int iterations) {
    final bytes = _pbkdf2(passphrase, salt, iterations, 64);
    return (aes: enc.Key(Uint8List.sublistView(bytes, 0, 32)), mac: Uint8List.sublistView(bytes, 32));
  }

  static List<int> _mac(Uint8List key, String signed) => Hmac(sha256, key).convert(utf8.encode(signed)).bytes;

  /// Compares without stopping at the first difference, so the time taken
  /// says nothing about how much of a forged MAC was right.
  static bool _sameBytes(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var difference = 0;
    for (var i = 0; i < a.length; i++) {
      difference |= a[i] ^ b[i];
    }
    return difference == 0;
  }

  Uint8List _randomBytes(int length) {
    final random = Random.secure();
    return Uint8List.fromList(List<int>.generate(length, (_) => random.nextInt(256)));
  }

  /// Gathers notifications + settings and writes a backup file to a
  /// temporary directory, returning its path (ready to be shared via
  /// share_plus or moved elsewhere by the caller). [passphrase] is optional;
  /// leave null/empty for an unencrypted backup. [directoryOverride] is
  /// mainly for tests (avoids needing the path_provider platform channel);
  /// production callers can omit it.
  ///
  /// [settings] are the Settings-screen choices to carry along (quiet hours,
  /// code shredder, photo vault, alerts); Keyword Radar and cleanup are read
  /// from the native side as before. [chats] is how the user arranged their
  /// chats. The apps behind the vault's PIN are in it like any other, with a
  /// list of them, so that whoever restores it does not get them in the open.
  Future<String> createBackup({
    String? passphrase,
    Directory? directoryOverride,
    BackupSettings? settings,
    ChatBook? chats,
  }) async {
    final notifications = await repository.getAllNotifications();
    final apps = await repository.getMonitoredApps();
    final keywords = await repository.getKeywords();
    final retentionDays = await repository.getRetentionDays();
    final hidden = await tools.hiddenApps();
    final choices = await tools.appChoices();

    final backupData = {
      'formatVersion': _backupFormatVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'app': 'Notification Keeper',
      'notifications': notifications
          .map((n) => {
                'packageName': n.packageName,
                'title': n.title,
                'content': n.content,
                'subText': n.subText,
                'timestamp': n.timestamp,
                'category': n.category,
                'groupKey': n.groupKey,
                'isGroupSummary': n.isGroupSummary,
                'messagingUser': n.messagingUser,
                'isRead': n.isRead,
                'isStarred': n.isStarred,
                'tags': n.tags,
                'isOtp': n.isOtp,
                'extractedCode': n.extractedCode,
                'isPriorityFlagged': n.isPriorityFlagged,
                // New features A & B: keep the "withdrawn by sender" marker and
                // the "code already shredded" flag across a restore.
                'recalledAt': n.recalledAt,
                'codeShredded': n.codeShredded,
                'isOwn': n.isOwn,
                'earlierText': n.earlierText,
                'sourceDevice': n.sourceDevice,
                // Not imagePath: it says nothing on another phone. The pictures
                // themselves come with [createBackupWithFiles].
              })
          .toList(),
      'monitoredPackageNames':
          apps.where((a) => a.isMonitored).map((a) => a.packageName).toList(),
      'priorityKeywords': keywords,
      'retentionDays': retentionDays,
      if (settings != null) 'settings': settings.toJson(),
      if (chats != null) 'chats': chats.toJson(),
      'rules': [for (final rule in await tools.rules()) rule.toJson()],
      'digestTimes': await tools.digestTimes(),
      if (hidden.isNotEmpty) 'hiddenApps': hidden.toList()..sort(),
      if (choices.isNotEmpty) 'appChoices': {for (final MapEntry(:key, :value) in choices.entries) key: value.toJson()},
    };

    final jsonString = jsonEncode(backupData);

    String fileContent;
    if (passphrase != null && passphrase.isNotEmpty) {
      final salt = _randomBytes(_saltLength);
      final keys = _deriveKeys(passphrase, salt, _iterations);
      // The IV used to be IV.fromLength(16) - a block of zero bytes, not a
      // random IV. With a deterministic key that made AES-CBC deterministic:
      // the same archive encrypted twice produced byte-identical files, and two
      // backups sharing a passphrase leaked how much of their content matched
      // from the front. Both the IV and the salt are public by design and ride
      // along in the file, so generating them fresh costs nothing.
      final iv = enc.IV.fromSecureRandom(16);
      final encrypter = enc.Encrypter(enc.AES(keys.aes, mode: enc.AESMode.cbc));
      final encrypted = encrypter.encryptBytes(gzip.encode(utf8.encode(jsonString)), iv: iv);
      final signed = '$_encHeader$_iterations:'
          '${base64Encode(salt)}:${iv.base64}:${encrypted.base64}';
      fileContent = '$signed:${base64Encode(_mac(keys.mac, signed))}';
    } else {
      fileContent = '$_plainHeader$jsonString';
    }

    final dir = directoryOverride ?? await getTemporaryDirectory();
    final fileName =
        'notification_keeper_backup_${DateTime.now().millisecondsSinceEpoch}.nkbackup';
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(fileContent);
    return file.path;
  }

  /// The same with the photos and files. Android writes it, with the settings
  /// and chats as it finds them itself; null when the phone has no room for it.
  Future<String?> createBackupWithFiles({String? passphrase}) => tools.writeBackup(passphrase);

  /// The rules in the backup join the ones there are; a backup from before 2.3.0
  /// has none, and says nothing about when the digest is given.
  Future<void> _restoreRules(Map<String, dynamic> data) async {
    final carried = Rule.decode(jsonEncode(data['rules'] ?? const []));
    if (carried.isEmpty) return;
    final rules = await tools.rules();
    final known = {for (final rule in rules) rule.id};
    await tools.setRules([...rules, for (final rule in carried) if (known.add(rule.id)) rule]);
    final times = [...?(data['digestTimes'] as List?)].whereType<int>().where((m) => m >= 0 && m < 24 * 60).toList();
    if (times.isNotEmpty) await tools.setDigestTimes(times);
  }

  /// What was chosen for single apps, where the backup says something of them.
  Future<void> _restoreChoices(Object? carried) async {
    if (carried is! Map) return;
    for (final MapEntry(:key, :value) in carried.entries) {
      final choice = AppChoice.from(value);
      if (key is! String || choice == null) continue;
      if (choice.titleOnly) await tools.setTitleOnly(key, true);
      if (choice.retentionDays case final days?) await tools.setAppRetention(key, days);
    }
  }

  /// The first line of [file], which is all of it but for the photos and files:
  /// those can be larger than the memory.
  static Future<String> _firstLine(File file) async {
    final line = BytesBuilder(copy: false);
    await for (final part in file.openRead()) {
      final end = part.indexOf(0x0A);
      line.add(end < 0 ? part : part.sublist(0, end));
      if (end >= 0) break;
    }
    return utf8.decode(line.takeBytes(), allowMalformed: true);
  }

  Future<bool> _hideAlso(Set<String> apps) async =>
      tools.setHiddenApps({...await tools.hiddenApps(), ...apps});

  /// Reads a backup file and restores its notifications + settings into the
  /// app. Notifications the archive already has are skipped, so restoring the
  /// same file twice adds nothing. Returns a [BackupRestoreResult] describing
  /// what happened - never throws for "expected" failure cases (wrong
  /// passphrase, changed/corrupt/foreign file), only for genuinely unexpected
  /// I/O errors.
  ///
  /// [hideApps] hides these apps along with those hidden here already, before
  /// anything of theirs is back. When it cannot, nothing is restored.
  Future<BackupRestoreResult> restoreBackup({
    required String filePath,
    String? passphrase,
    Future<bool> Function(Set<String> apps)? hideApps,
  }) async {
    final file = File(filePath);
    if (!await file.exists()) {
      return BackupRestoreResult.failure(RestoreFailure.fileNotFound);
    }

    final rawContent = await _firstLine(file);
    String jsonString;

    final isCompressed = rawContent.startsWith(_encHeader);
    final isSignedFormat = isCompressed || rawContent.startsWith(_uncompressedEncHeader);
    final isUnauthenticatedFormat = rawContent.startsWith(_unauthenticatedEncHeader);
    final isLegacyFormat = rawContent.startsWith(_legacyEncHeader);

    if (isSignedFormat || isUnauthenticatedFormat || isLegacyFormat) {
      if (passphrase == null || passphrase.isEmpty) {
        return BackupRestoreResult.failure(RestoreFailure.passphraseNeeded);
      }
      try {
        final enc.Key key;
        final enc.IV iv;
        final String ciphertext;

        if (isSignedFormat) {
          // NKENC4:<iterations>:<salt>:<iv>:<ciphertext>:<mac>
          final macStart = rawContent.lastIndexOf(':');
          final signed = rawContent.substring(0, macStart);
          final parts = signed.substring(_encHeader.length).split(':');
          final iterations = parts.length == 4 ? int.tryParse(parts[0]) : null;
          if (iterations == null || iterations <= 0 || iterations > _maxPbkdf2Iterations) {
            return BackupRestoreResult.failure(RestoreFailure.unreadable);
          }
          final keys = _deriveKeys(passphrase, base64Decode(parts[1]), iterations);
          // Nothing is decrypted unless the whole file is exactly as written.
          // A wrong passphrase gives a different MAC key, so it lands here too.
          if (!_sameBytes(_mac(keys.mac, signed), base64Decode(rawContent.substring(macStart + 1)))) {
            return BackupRestoreResult.failure(RestoreFailure.wrongPassphraseOrChanged);
          }
          key = keys.aes;
          iv = enc.IV.fromBase64(parts[2]);
          ciphertext = parts[3];
        } else if (isUnauthenticatedFormat) {
          // NKENC2:<iterations>:<salt>:<iv>:<ciphertext> - written by 2.0.0,
          // before the MAC. Still restorable.
          final parts = rawContent.substring(_unauthenticatedEncHeader.length).split(':');
          final iterations = parts.length == 4 ? int.tryParse(parts[0]) : null;
          if (iterations == null || iterations <= 0 || iterations > _maxPbkdf2Iterations) {
            return BackupRestoreResult.failure(RestoreFailure.unreadable);
          }
          key = _deriveKey(passphrase, base64Decode(parts[1]), iterations);
          iv = enc.IV.fromBase64(parts[2]);
          ciphertext = parts[3];
        } else {
          // NKENC1:<iv>:<ciphertext> - written by versions before the KDF
          // change. Still restorable; only new backups get the stronger one.
          final parts = rawContent.substring(_legacyEncHeader.length).split(':');
          if (parts.length != 2) {
            return BackupRestoreResult.failure(RestoreFailure.unreadable);
          }
          key = _deriveLegacyKey(passphrase);
          iv = enc.IV.fromBase64(parts[0]);
          ciphertext = parts[1];
        }

        final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
        final text = encrypter.decryptBytes(enc.Encrypted.fromBase64(ciphertext), iv: iv);
        jsonString = utf8.decode(isCompressed ? gzip.decode(text) : text);
      } catch (e) {
        return BackupRestoreResult.failure(RestoreFailure.wrongPassphraseOrChanged);
      }
    } else if (rawContent.startsWith(_plainHeader)) {
      jsonString = rawContent.substring(_plainHeader.length);
    } else {
      return BackupRestoreResult.failure(RestoreFailure.notABackup);
    }

    Map<String, dynamic> data;
    try {
      data = jsonDecode(jsonString) as Map<String, dynamic>;
    } catch (e) {
      return BackupRestoreResult.failure(RestoreFailure.unreadable);
    }

    try {
      // Backups from before 2.8.5 do not say which were hidden.
      final hidden = switch (data['hiddenApps']) {
        final List<dynamic> apps => apps.whereType<String>().toSet(),
        _ => const <String>{},
      };
      if (hidden.isNotEmpty && !await (hideApps ?? _hideAlso)(hidden)) {
        return BackupRestoreResult.failure(RestoreFailure.restoreFailed);
      }

      final notifList = (data['notifications'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();
      final counts = await repository.restoreNotifications(notifList);
      final expected = switch (data['files']) { final int files when files > 0 => files, _ => 0 };
      final rows = counts.rows;
      final files = expected == 0 || rows == null ? null : await tools.restoreFiles(filePath, passphrase, rows);

      // Restore settings (best-effort - a failure here doesn't roll back
      // notifications that already restored successfully)
      final monitoredPackages =
          (data['monitoredPackageNames'] as List<dynamic>? ?? []).cast<String>();
      if (monitoredPackages.isNotEmpty) await repository.setAppsMonitored(monitoredPackages, true);

      final keywords =
          (data['priorityKeywords'] as List<dynamic>? ?? []).cast<String>();
      if (keywords.isNotEmpty) {
        await repository.updateKeywords(keywords);
      }

      await _restoreRules(data);
      await _restoreChoices(data['appChoices']);

      final retentionDays = data['retentionDays'] as int?;
      if (retentionDays != null) {
        await repository.setRetentionDays(retentionDays);
      }

      return BackupRestoreResult.success(
        counts,
        settings: BackupSettings.fromBackup(data),
        chats: ChatBook.fromJson(data['chats']),
        hiddenApps: hidden,
        filesRestored: files?.added ?? 0,
        filesMissing: max(0, expected - (files?.added ?? 0) - (files?.known ?? 0)),
      );
    } catch (e) {
      debugPrint('Restore failed: $e');
      return BackupRestoreResult.failure(RestoreFailure.restoreFailed);
    }
  }
}

/// Why a restore did not happen - the screen turns it into words in the
/// user's language.
enum RestoreFailure {
  fileNotFound,
  passphraseNeeded,

  /// The two cannot be told apart: a wrong passphrase derives a different MAC
  /// key, exactly as a changed byte breaks the MAC.
  wrongPassphraseOrChanged,
  notABackup,
  unreadable,
  restoreFailed,
}

class BackupRestoreResult {
  final bool isSuccess;

  /// Notifications added to the archive.
  final int restoredCount;

  /// Notifications in the backup that the archive already had.
  final int skippedCount;
  final RestoreFailure? failure;

  /// The settings the backup carried, for the Settings screen to take on.
  /// Null when the restore failed.
  final BackupSettings? settings;

  /// How the chats were arranged in it: nothing, in a backup from before 2.1.0.
  final ChatBook chats;

  /// The apps that were hidden when it was made, and are here now.
  final Set<String> hiddenApps;

  /// Photos and files that came back, and those of the backup that did not:
  /// it was changed or cut off, or the phone had no room for them.
  final int filesRestored;
  final int filesMissing;

  const BackupRestoreResult._(
    this.isSuccess,
    this.restoredCount,
    this.skippedCount,
    this.failure,
    this.settings, [
    this.chats = const ChatBook(),
    this.hiddenApps = const {},
    this.filesRestored = 0,
    this.filesMissing = 0,
  ]);

  factory BackupRestoreResult.success(
    RestoreCounts counts, {
    BackupSettings? settings,
    ChatBook chats = const ChatBook(),
    Set<String> hiddenApps = const {},
    int filesRestored = 0,
    int filesMissing = 0,
  }) =>
      BackupRestoreResult._(
        true, counts.restored, counts.skipped, null, settings, chats, hiddenApps, filesRestored, filesMissing,
      );

  factory BackupRestoreResult.failure(RestoreFailure reason) => BackupRestoreResult._(false, 0, 0, reason, null);
}

/// The settings a backup carries besides the notifications and the kept apps,
/// so a new phone starts with the same Keyword Radar, cleanup, quiet hours,
/// code shredder, photo vault and alerts. Anything a backup does not carry is
/// null and left as it is on the phone: backups made before 2.0.4 hold only
/// the keywords and the cleanup period.
class BackupSettings {
  const BackupSettings({
    this.priorityKeywords,
    this.retentionDays,
    this.quietHoursEnabled,
    this.quietHoursStart,
    this.quietHoursEnd,
    this.otpShredMinutes,
    this.capturePhotos,
    this.instantAlertsEnabled,
    this.blockScreenshots,
  });

  final List<String>? priorityKeywords;
  final int? retentionDays;
  final bool? quietHoursEnabled;

  /// Minutes after midnight.
  final int? quietHoursStart;
  final int? quietHoursEnd;
  final int? otpShredMinutes;
  final bool? capturePhotos;
  final bool? instantAlertsEnabled;
  final bool? blockScreenshots;

  /// The backup's "settings" block. The keywords and the cleanup period live
  /// at the top of the backup, where 2.0.0 put them, and are not repeated here.
  Map<String, Object?> toJson() => {
        'quietHoursEnabled': quietHoursEnabled,
        'quietHoursStart': quietHoursStart,
        'quietHoursEnd': quietHoursEnd,
        'otpShredMinutes': otpShredMinutes,
        'capturePhotos': capturePhotos,
        'instantAlertsEnabled': instantAlertsEnabled,
        'blockScreenshots': blockScreenshots,
      }..removeWhere((_, value) => value == null);

  /// Reads a decoded backup, ignoring anything missing or of the wrong type.
  factory BackupSettings.fromBackup(Map<String, dynamic> data) {
    final block = data['settings'];
    final s = block is Map ? block : const {};
    T? read<T>(Object? value) => value is T ? value : null;
    int? minuteOfDay(Object? value) => value is int && value >= 0 && value < 24 * 60 ? value : null;
    final keywords = data['priorityKeywords'];
    return BackupSettings(
      // An empty list is "nothing kept", not "clear my keywords" - as before.
      priorityKeywords: keywords is List && keywords.isNotEmpty ? keywords.whereType<String>().toList() : null,
      retentionDays: read<int>(data['retentionDays']),
      quietHoursEnabled: read<bool>(s['quietHoursEnabled']),
      quietHoursStart: minuteOfDay(s['quietHoursStart']),
      quietHoursEnd: minuteOfDay(s['quietHoursEnd']),
      otpShredMinutes: read<int>(s['otpShredMinutes']),
      capturePhotos: read<bool>(s['capturePhotos']),
      instantAlertsEnabled: read<bool>(s['instantAlertsEnabled']),
      blockScreenshots: read<bool>(s['blockScreenshots']),
    );
  }
}
