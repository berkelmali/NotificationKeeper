import 'package:flutter/material.dart';
import '../theme/app_tokens.dart';

/// The label above a day's notifications: Today, Yesterday, Older. A plain
/// subheader in the primary colour, the way Material lists group their rows.
class DateHeader extends StatelessWidget {
  final String label;

  const DateHeader({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.page, Space.xl, Space.page, Space.sm),
        child: Text(
          label,
          style: context.text.titleSmall?.copyWith(color: context.colors.primary, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
