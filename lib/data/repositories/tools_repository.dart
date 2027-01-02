import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../../domain/rules/rule.dart';

/// One line of "why was it not kept": no text, only the app, when and why.
class CaptureLogEntry {
  final DateTime at;
  final String packageName;
  final String outcome;

  const CaptureLogEntry({required this.at, required this.packageName, required this.outcome});
}

/// For how much of the last week Android delivered notifications to the app.
class ListenerWeek {
  /// Whether it does so now.
  final bool connected;

  /// From when this counts: a week ago, or when it was first looked at.
  final DateTime from;

  /// Of the time the phone was on, from 0 to 1.
  final double upFor;

  /// When nothing was delivered, the latest first. The last one goes on while
  /// it is not [connected].
  final List<({DateTime from, DateTime to})> gaps;

  const ListenerWeek({required this.connected, required this.from, required this.upFor, this.gaps = const []});
}

/// What became of a notification the app sent itself.
enum SelfTestOutcome { arrived, lost, noAccess, notAllowed }

typedef SelfTest = ({SelfTestOutcome outcome, Duration? took});

/// The automatic backup, as it is set up.
class AutoBackup {
  final bool on;
  final int days;
  final String? folder;
  final DateTime? last;
  final int size;

  /// The last one could not be written.
  final bool failed;

  /// Photos and files go along.
  final bool files;

  const AutoBackup({
    this.on = false,
    this.days = 7,
    this.folder,
    this.last,
    this.size = 0,
    this.failed = false,
    this.files = false,
  });
}

/// What the user chose for one app alone.
class AppChoice {
  /// Of its notifications the title is kept, and nothing of what they say.
  final bool titleOnly;

  /// After how many days they are cleaned up: 0 for never, null for whatever
  /// is set for all apps.
  final int? retentionDays;

  const AppChoice({this.titleOnly = false, this.retentionDays});

  /// Null for anything that is not a choice: a backup may come from anywhere.
  static AppChoice? from(Object? value) {
    if (value is! Map) return null;
    final days = value['retentionDays'];
    return AppChoice(titleOnly: value['titleOnly'] == true, retentionDays: days is int && days >= 0 ? days : null);
  }

  Map<String, Object> toJson() => {
        if (titleOnly) 'titleOnly': true,
        'retentionDays': ?retentionDays,
      };
}

/// A file in a chat app's folder that a message may have brought.
typedef MediaCandidate = ({String id, String name, DateTime at});

/// Whether a chat app's folder can be looked into, and what came of looking.
enum MediaSearchState { off, lost, on, found }

typedef MediaSearch = ({MediaSearchState state, String? folder, List<MediaCandidate> files});

/// What the app asks of Android beyond the archive itself: the folders chat apps
/// download to, playing and opening what is kept, rules and reminders. A call that fails, or that
/// this phone does not know, answers with nothing rather than an error.
class ToolsRepository {
  const ToolsRepository();

  static const channel = MethodChannel('com.example.notification_keeper/tools');

  Future<T?> _ask<T>(String method, [Map<String, Object?>? arguments]) async {
    try {
      return await channel.invokeMethod<T>(method, arguments);
    } on PlatformException catch (e) {
      debugPrint('$method failed: ${e.message}');
    } on MissingPluginException {
      debugPrint('$method is not there');
    }
    return null;
  }

  // --- What chat apps download ---

  /// The apps whose folder the user picked, and whether it can still be read.
  Future<Map<String, bool>> mediaFolders() async =>
      (await _ask<Map<Object?, Object?>>('mediaFolders'))?.cast<String, bool>() ?? const {};

  /// Opens Android's folder picker. True once a folder was picked.
  Future<bool> linkMediaFolder(String packageName) async =>
      await _ask<bool>('linkMediaFolder', {'packageName': packageName}) ?? false;

  Future<void> unlinkMediaFolder(String packageName) => _ask<bool>('unlinkMediaFolder', {'packageName': packageName});

  /// Looks for the file of a message once more. Null when that cannot be done.
  Future<MediaSearch?> findMedia(int id) async {
    final found = await _ask<Map<Object?, Object?>>('findMedia', {'id': id});
    if (found == null) return null;
    return (
      state: MediaSearchState.values.byName(found['state'] as String),
      folder: found['folder'] as String?,
      files: [
        for (final file in (found['files'] as List<Object?>).cast<Map<Object?, Object?>>())
          (
            id: file['id'] as String,
            name: file['name'] as String,
            at: DateTime.fromMillisecondsSinceEpoch(file['at'] as int),
          ),
      ],
    );
  }

  Future<Uint8List?> mediaPreview(String packageName, String file) =>
      _ask<Uint8List>('mediaPreview', {'packageName': packageName, 'file': file});

  /// Keeps [file] as what this message brought.
  Future<bool> chooseMedia(int id, MediaCandidate file) async =>
      await _ask<bool>('chooseMedia', {'id': id, 'file': file.id, 'name': file.name}) ?? false;

  /// The same with any file on the phone, from Android's own picker. Null when none was picked.
  Future<bool?> pickMedia(int id) => _ask<bool>('pickMedia', {'id': id});

  /// How much room photos and files may take, in MB; 0 for as much as they need.
  Future<int> mediaLimit() async => await _ask<int>('mediaLimit') ?? 0;

  /// Returns how many files had to go for it.
  Future<int> setMediaLimit(int megabytes) async => await _ask<int>('setMediaLimit', {'megabytes': megabytes}) ?? 0;

  // --- Rules, digests, reminders ---

  Future<List<Rule>> rules() async => Rule.decode(await _ask<String>('rules'));

  Future<void> setRules(List<Rule> rules) => _ask<bool>('setRules', {'rules': Rule.encode(rules)});

  /// When the digest is given, in minutes of the day.
  Future<List<int>> digestTimes() async => (await _ask<List<Object?>>('digestTimes'))?.cast<int>() ?? const [];

  Future<void> setDigestTimes(List<int> times) => _ask<bool>('setDigestTimes', {'times': times});

  /// Reminds of a notification [at] that time, or no longer.
  Future<void> setReminder(int id, DateTime? at) =>
      _ask<bool>('setReminder', {'id': id, 'at': at?.millisecondsSinceEpoch});

  /// What became of the last notifications, the latest first.
  Future<List<CaptureLogEntry>> captureLog() async => [
        for (final entry in await _ask<List<Object?>>('captureLog') ?? const [])
          if (entry is Map)
            CaptureLogEntry(
              at: DateTime.fromMillisecondsSinceEpoch(entry['at'] as int),
              packageName: entry['packageName'] as String,
              outcome: entry['outcome'] as String,
            ),
      ];

  /// How well Android has been delivering. Null where the phone cannot say.
  Future<ListenerWeek?> listenerWeek() async {
    final week = await _ask<Map<Object?, Object?>>('listenerWeek');
    if (week == null) return null;
    DateTime at(Object? ms) => DateTime.fromMillisecondsSinceEpoch(ms as int);
    return ListenerWeek(
      connected: week['connected'] as bool,
      from: at(week['from']),
      upFor: week['upFor'] as double,
      gaps: [for (final gap in (week['gaps'] as List<Object?>).cast<List<Object?>>()) (from: at(gap[0]), to: at(gap[1]))],
    );
  }

  /// Sends a notification through Android to the app itself, and waits for it.
  Future<SelfTest?> selfTest() async {
    final result = await _ask<Map<Object?, Object?>>('selfTest');
    if (result == null) return null;
    final took = result['tookMs'] as int?;
    return (
      outcome: switch (result['outcome']) {
        'ARRIVED' => SelfTestOutcome.arrived,
        'NO_ACCESS' => SelfTestOutcome.noAccess,
        'NOT_ALLOWED' => SelfTestOutcome.notAllowed,
        _ => SelfTestOutcome.lost,
      },
      took: took == null ? null : Duration(milliseconds: took),
    );
  }

  // --- Codes, answers, colours ---

  /// Destroys every code there is now, whatever their age.
  Future<void> shredAllCodes({required bool withHidden}) =>
      _ask<bool>('shredAllCodes', {'withHidden': withHidden});

  /// Whether the clipboard is emptied a minute after a code was copied.
  Future<bool> clearClipboard() async => await _ask<bool>('clearClipboard') ?? false;

  Future<void> setClearClipboard(bool on) => _ask<bool>('setClearClipboard', {'on': on});

  /// Whether the notification a message came with is still there and takes an answer.
  Future<bool> canReply(int id) async => await _ask<bool>('canReply', {'id': id}) ?? false;

  /// Answers a message through its notification. False when that is gone.
  Future<bool> reply(int id, String text) async => await _ask<bool>('reply', {'id': id, 'text': text}) ?? false;

  /// The colour Android 12 and later take from the wallpaper.
  Future<int?> systemColor() => _ask<int>('systemColor');

  /// Where in the app a notification or a shortcut leads. It is handed out once.
  Future<String?> takeOpenPlace() => _ask<String>('takeOpenPlace');

  // --- Behind the PIN ---

  /// The apps the user keeps behind the vault's PIN.
  Future<Set<String>> hiddenApps() async => {...?(await _ask<List<Object?>>('hiddenApps'))?.cast<String>()};

  /// False when Android did not take it.
  Future<bool> setHiddenApps(Set<String> apps) async =>
      await _ask<bool>('setHiddenApps', {'packages': apps.toList()}) ?? false;

  // --- The automatic backup ---

  Future<AutoBackup> autoBackup() async {
    final state = await _ask<Map<Object?, Object?>>('autoBackup') ?? const {};
    final last = state['last'] as int?;
    return AutoBackup(
      on: state['on'] == true,
      days: state['days'] as int? ?? 7,
      folder: state['folder'] as String?,
      last: last == null ? null : DateTime.fromMillisecondsSinceEpoch(last),
      size: state['size'] as int? ?? 0,
      failed: state['failed'] == true,
      files: state['files'] == true,
    );
  }

  /// Lets the user pick a folder and writes the first backup there. Null when
  /// none was picked, false when it could not be written to.
  Future<bool?> startAutoBackup(String password, int days) =>
      _ask<bool>('startAutoBackup', {'password': password, 'days': days});

  Future<void> setAutoBackupDays(int days) => _ask<bool>('setAutoBackupDays', {'days': days});

  /// Whether photos and files go along, from the next one on.
  Future<void> setAutoBackupFiles(bool on) => _ask<bool>('setAutoBackupFiles', {'on': on});

  Future<bool> backUpNow() async => await _ask<bool>('backUpNow') ?? false;

  Future<void> stopAutoBackup() => _ask<bool>('stopAutoBackup');

  // --- Photos and files in a backup ---

  /// Writes a backup with its photos and files, and returns its path; null when
  /// the phone has no room for it. Throws when it cannot be written.
  Future<String?> writeBackup(String? password) => channel.invokeMethod<String>('writeBackup', {'password': password});

  /// Brings back the files of a backup whose notifications are in the archive at
  /// [rows]. How many were added and how many were there already; null when
  /// they cannot be read at all.
  Future<({int added, int known})?> restoreFiles(String path, String? password, Int64List rows) async {
    final done = await _ask<Map<Object?, Object?>>('restoreFiles', {'path': path, 'password': password, 'rows': rows});
    return done == null ? null : (added: done['added'] as int, known: done['known'] as int);
  }

  // --- One app alone ---

  /// The apps something was chosen for.
  Future<Map<String, AppChoice>> appChoices() async => {
        for (final MapEntry(:key, :value) in (await _ask<Map<Object?, Object?>>('appChoices') ?? const {}).entries)
          key as String: ?AppChoice.from(value),
      };

  Future<bool> setTitleOnly(String packageName, bool on) => _saved('setTitleOnly', {'packageName': packageName, 'on': on});

  Future<bool> setAppRetention(String packageName, int? days) =>
      _saved('setAppRetention', {'packageName': packageName, 'days': days});

  /// Whether Android took it. Its answer to a write has nothing in it.
  Future<bool> _saved(String method, Map<String, Object?> arguments) async {
    try {
      await channel.invokeMethod<Object?>(method, arguments);
      return true;
    } on PlatformException catch (e) {
      debugPrint('$method failed: ${e.message}');
      return false;
    }
  }

  // --- Screenshots ---

  Future<bool> blockScreenshots() async => await _ask<bool>('blockScreenshots') ?? false;

  Future<void> setBlockScreenshots(bool on) => _ask<bool>('setBlockScreenshots', {'on': on});

  /// Hands a link to the browser, the mail app or the dialler. False without one.
  Future<bool> openLink(Uri uri) async => await _ask<bool>('openLink', {'uri': uri.toString()}) ?? false;

  // --- What is kept ---

  /// Deletes the photos and files of these notifications, not the notifications.
  Future<bool> deleteFiles(Iterable<int> ids) async => await _ask<bool>('deleteFiles', {'ids': ids.toList()}) ?? false;

  /// Deletes everything kept from one app, with its photos and files.
  Future<bool> deleteFrom(String packageName) async =>
      await _ask<bool>('deleteFrom', {'packageName': packageName}) ?? false;

  /// Shows a file in another app. False when there is none for it.
  Future<bool> openFile(String path, String? type) async =>
      await _ask<bool>('openFile', {'path': path, 'type': type}) ?? false;

  /// Puts a copy where the phone's gallery finds it. False before Android 10.
  Future<bool> saveFile(String path, String type, String? name) async =>
      await _ask<bool>('saveFile', {'path': path, 'type': type, 'name': name}) ?? false;

  /// Plays a sound and returns how long it is, or null when it cannot be played.
  Future<Duration?> play(String path) async {
    final length = await _ask<int>('play', {'path': path});
    return length == null ? null : Duration(milliseconds: length);
  }

  Future<void> stopPlaying() => _ask<bool>('stopPlaying');
}
