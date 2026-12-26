import 'dart:async';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../data/repositories/tools_repository.dart';
import '../../domain/models/notification_model.dart';
import '../../l10n/generated/app_localizations.dart';
import '../screens/photo_viewer_screen.dart';

/// The one voice message that plays, wherever it was started.
class KeptSound extends ChangeNotifier {
  KeptSound._() {
    ToolsRepository.channel.setMethodCallHandler((call) async {
      if (call.method == 'played' && call.arguments == _path) _set(null);
    });
  }

  static final KeptSound instance = KeptSound._();

  String? _path;
  Duration length = Duration.zero;

  bool isPlaying(String path) => _path == path;

  void _set(String? path) {
    _path = path;
    notifyListeners();
  }

  /// False when the sound cannot be played.
  Future<bool> toggle(String path) async {
    if (_path == path) {
      _set(null);
      await const ToolsRepository().stopPlaying();
      return true;
    }
    final length = await const ToolsRepository().play(path);
    this.length = length ?? Duration.zero;
    _set(length == null ? null : path);
    return length != null;
  }

  /// Leaving the app stops the sound; Android's side does that on its own.
  void stopped() {
    if (_path != null) _set(null);
  }
}

void _say(ScaffoldMessengerState messenger, String text) => messenger
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

/// Shows what a notification brought: a photo here, where it can be zoomed, a
/// voice message by playing it, and anything else in the app that can show it.
Future<void> openKept(BuildContext context, NotificationModel n, {required String heroTag}) async {
  final path = n.attachmentPath;
  if (path == null) {
    if (n.hasImage) await PhotoViewerScreen.open(context, n, heroTag: heroTag);
    return;
  }
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  if (n.isSound && await KeptSound.instance.toggle(path)) return;
  if (!await const ToolsRepository().openFile(path, n.attachmentType)) _say(messenger, l10n.fileNoApp);
}

/// Shares the photos and files of [notifications].
Future<void> shareKept(Iterable<NotificationModel> notifications) => Share.shareXFiles([
      for (final n in notifications)
        if (n.keptPath case final path?) XFile(path, mimeType: n.keptType),
    ]);

/// Puts copies in the phone's gallery, or its downloads.
Future<void> saveKept(BuildContext context, List<NotificationModel> notifications) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  var saved = 0;
  for (final n in notifications) {
    if (n.keptPath case final path?) {
      if (await const ToolsRepository().saveFile(path, n.keptType, n.keptName)) saved++;
    }
  }
  _say(messenger, saved == 0 ? l10n.fileNotSaved : l10n.filesSaved(saved));
}
