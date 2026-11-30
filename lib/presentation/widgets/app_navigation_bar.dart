import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../l10n/generated/app_localizations.dart';

/// The app's four destinations, as the standard Material 3 navigation bar:
/// the sliding indicator, touch targets and screen-reader "selected" state come
/// with it, and a badge counts unread chat messages. With Android's *Remove
/// animations* on, the indicator jumps instead of sliding.
class AppNavigationBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  /// Unread messages in chats; the Chats tab shows them as a badge.
  final int unreadChats;

  const AppNavigationBar({super.key, required this.currentIndex, required this.onTap, this.unreadChats = 0});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    Widget chatsIcon(IconData icon) => Badge(
          isLabelVisible: unreadChats > 0,
          label: Text(unreadChats > 99 ? '99+' : '$unreadChats'),
          child: Icon(icon),
        );

    return NavigationBar(
      selectedIndex: currentIndex,
      animationDuration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : null,
      onDestinationSelected: (index) {
        if (index != currentIndex) HapticFeedback.selectionClick();
        onTap(index);
      },
      destinations: [
        NavigationDestination(
          icon: chatsIcon(Icons.forum_outlined),
          selectedIcon: chatsIcon(Icons.forum_rounded),
          label: l10n.navChats,
          tooltip: unreadChats > 0 ? '${l10n.navChats}, ${l10n.chatUnreadCount(unreadChats)}' : null,
        ),
        NavigationDestination(
          icon: const Icon(Icons.notifications_none_rounded),
          selectedIcon: const Icon(Icons.notifications_rounded),
          label: l10n.navNotifications,
        ),
        NavigationDestination(
          icon: const Icon(Icons.apps_outlined),
          selectedIcon: const Icon(Icons.apps_rounded),
          label: l10n.navAppsLabel,
        ),
        NavigationDestination(
          icon: const Icon(Icons.settings_outlined),
          selectedIcon: const Icon(Icons.settings_rounded),
          label: l10n.settingsTitle,
        ),
      ],
    );
  }
}
