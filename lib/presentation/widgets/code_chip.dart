import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/services/sensitive_clipboard.dart';
import '../../l10n/generated/app_localizations.dart';

/// A verification code that is copied with a tap.
class CodeChip extends StatelessWidget {
  final String code;

  const CodeChip({super.key, required this.code});

  Future<void> _copy(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    unawaited(HapticFeedback.selectionClick());
    await SensitiveClipboard.copy(code);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.codeCopied), duration: const Duration(seconds: 2)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ActionChip(
      avatar: const Icon(Icons.content_copy_rounded),
      label: Text(code, style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
      tooltip: l10n.chatCopyCode(code),
      onPressed: () => _copy(context),
    );
  }
}
