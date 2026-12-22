import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/services/sensitive_clipboard.dart';
import '../../domain/models/notification_model.dart';
import '../../l10n/generated/app_localizations.dart';

/// Copies what a notification says and confirms it. One that still has its code
/// in it is copied as sensitive, like the code itself.
Future<void> copyNotification(BuildContext context, NotificationModel n) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  final text = '${n.title ?? ''}\n${n.content ?? ''}'.trim();
  HapticFeedback.selectionClick();
  if (n.extractedCode != null) {
    await SensitiveClipboard.copy(text);
  } else {
    await Clipboard.setData(ClipboardData(text: text));
  }
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(l10n.copiedToClipboard), duration: const Duration(seconds: 2)));
}
