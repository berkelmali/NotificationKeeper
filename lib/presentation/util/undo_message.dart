import 'package:flutter/material.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/notification_provider.dart';

/// How long something can be taken back. With a screen reader it takes longer
/// to get to the button.
Duration undoWindow(BuildContext context) =>
    MediaQuery.accessibleNavigationOf(context) ? const Duration(seconds: 20) : NotificationProvider.undoWindow;

/// Says what was just [done], with a button to take it back for [time].
///
/// Flutter leaves a snackbar with a button open until it is swiped away. This
/// one goes once the button would no longer do anything.
void showUndo(ScaffoldMessengerState messenger, String done, VoidCallback onUndo, {Duration? time}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(done),
        duration: time ?? undoWindow(messenger.context),
        persist: false,
        action: SnackBarAction(label: AppLocalizations.of(messenger.context)!.undoAction, onPressed: onUndo),
      ),
    );
}
