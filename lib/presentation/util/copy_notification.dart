import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/services/sensitive_clipboard.dart';
import '../../domain/models/notification_model.dart';
import '../../l10n/generated/app_localizations.dart';

/// Copies several at once, the oldest first.
Future<void> copyNotifications(BuildContext context, List<NotificationModel> notifications) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  final inOrder = [...notifications]..sort((a, b) => a.timestamp.compareTo(b.timestamp));
  final text = [for (final n in inOrder) '${n.title ?? ''}\n${n.content ?? ''}'.trim()].join('\n\n');
  unawaited(HapticFeedback.selectionClick());
  if (inOrder.any((n) => n.extractedCode != null)) {
    await SensitiveClipboard.copy(text);
  } else {
    await Clipboard.setData(ClipboardData(text: text));
  }
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(l10n.copiedToClipboard), duration: const Duration(seconds: 2)));
}

/// Copies what a notification says and confirms it. One that still has its code
/// in it is copied as sensitive, like the code itself.
Future<void> copyNotification(BuildContext context, NotificationModel n) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  final text = '${n.title ?? ''}\n${n.content ?? ''}'.trim();
  unawaited(HapticFeedback.selectionClick());
  if (n.extractedCode != null) {
    await SensitiveClipboard.copy(text);
  } else {
    await Clipboard.setData(ClipboardData(text: text));
  }
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(l10n.copiedToClipboard), duration: const Duration(seconds: 2)));
}
