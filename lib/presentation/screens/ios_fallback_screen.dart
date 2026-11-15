import 'package:flutter/material.dart';
import '../theme/app_tokens.dart';
import '../../l10n/generated/app_localizations.dart';

class IOSFallbackScreen extends StatelessWidget {
  const IOSFallbackScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      body: Container(
        color: context.colors.surface,
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [context.colors.error, const Color(0xFFEE5A24)],
                      ),
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        BoxShadow(
                          color: context.colors.error.withValues(alpha: 0.4),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.block_rounded,
                      size: 48,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 32),
                  Text(
                    l10n.iosNotSupportedTitle,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: context.colors.onSurface,
                        ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.iosNotSupportedBody,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: context.colors.onSurfaceVariant,
                          height: 1.6,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
