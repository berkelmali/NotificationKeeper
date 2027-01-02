import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/app_tokens.dart';

/// Shows [label] over the screen until [work] is done: a backup with photos
/// takes a while, and a second tap would start a second one.
Future<T> withProgress<T>(BuildContext context, String label, Future<T> Function() work) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final route = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: Space.lg),
            Expanded(child: Text(label)),
          ],
        ),
      ),
    ),
  );
  unawaited(navigator.push(route));
  try {
    return await work();
  } finally {
    if (route.isActive) navigator.removeRoute(route);
  }
}
