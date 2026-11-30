import 'package:flutter/material.dart';
import '../theme/app_tokens.dart';
import 'app_icon_widget.dart';

/// A conversation's picture: its first letter on a tonal circle, with the app's
/// icon on the corner - so "Ayşe" on WhatsApp and "Ayşe" on Telegram are told
/// apart at a glance. A phone number (an SMS thread) gets a person icon
/// instead of a digit.
class ChatAvatar extends StatelessWidget {
  final String title;
  final String packageName;
  final double size;

  const ChatAvatar({super.key, required this.title, required this.packageName, this.size = 52});

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    // The container/on-container pairs are the scheme's own, so the letter is
    // always readable on its circle.
    final pairs = [
      (cs.primaryContainer, cs.onPrimaryContainer),
      (cs.secondaryContainer, cs.onSecondaryContainer),
      (cs.tertiaryContainer, cs.onTertiaryContainer),
    ];
    final (background, foreground) = pairs[title.hashCode.abs() % pairs.length];
    final first = title.characters.isEmpty ? '?' : title.characters.first.toUpperCase();
    final isNumber = RegExp(r'^[+\d(]').hasMatch(first);
    final badge = size * 0.4;

    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          CircleAvatar(
            radius: size / 2,
            backgroundColor: background,
            child: isNumber
                ? Icon(Icons.person_rounded, color: foreground, size: size * 0.5)
                : Text(
                    first,
                    style: context.text.titleLarge?.copyWith(color: foreground, fontWeight: FontWeight.w600),
                  ),
          ),
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(color: cs.surface, shape: BoxShape.circle),
              child: AppIconWidget(packageName: packageName, size: badge),
            ),
          ),
        ],
      ),
    );
  }
}
