import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/repositories/notification_repository.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';

/// Opens the app a notification came from, to answer there: this one only keeps
/// what arrived. Says so when it cannot.
Future<void> openApp(BuildContext context, String packageName) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  final app = context.read<AppRegistry>().labelFor(packageName);
  if (await NotificationRepository().openApp(packageName)) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(l10n.appNotOpened(app))));
}
