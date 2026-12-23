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

  // --- Codes, answers, colours ---

  /// Destroys every code there is now, whatever their age.
  Future<void> shredAllCodes() => _ask<bool>('shredAllCodes');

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
