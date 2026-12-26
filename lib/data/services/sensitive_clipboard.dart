import 'package:flutter/services.dart';

/// Copies what should not be on show, such as a verification code.
///
/// The clip is marked sensitive, as the "Copy code" button of an alert does:
/// Android 13 and later then keep it out of the preview they pop up after a
/// copy, and keyboards that honour the mark out of their suggestions. Flutter's
/// own clipboard has no way to say that.
abstract final class SensitiveClipboard {
  static const _channel = MethodChannel('com.example.notification_keeper/notifications');

  static Future<void> copy(String text) async {
    try {
      if (await _channel.invokeMethod<bool>('copySensitive', {'text': text}) == true) return;
    } on PlatformException {
      // Copied without the mark is still better than not copied.
    } on MissingPluginException {
      // The same.
    }
    await Clipboard.setData(ClipboardData(text: text));
  }
}
