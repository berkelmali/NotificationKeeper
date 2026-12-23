import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What the app asks of Android beyond the archive itself: the folders chat apps
/// download to, playing and opening what is kept. A call that fails, or that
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

  // --- What is kept ---

  /// Deletes the photos and files of these notifications, not the notifications.
  Future<bool> deleteFiles(Iterable<int> ids) async => await _ask<bool>('deleteFiles', {'ids': ids.toList()}) ?? false;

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
