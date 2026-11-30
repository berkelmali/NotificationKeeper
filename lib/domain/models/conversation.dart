import '../apps/known_apps.dart';
import 'notification_model.dart';

/// One chat: every message notification an app posted under one conversation
/// title - a person, or a group.
///
/// Built from the archive rather than stored, so it is always exactly what the
/// archive holds: delete a message and it leaves its conversation too.
class Conversation {
  final String packageName;

  /// The conversation's name as the app showed it: the contact, the group, or
  /// the phone number of an SMS.
  final String title;

  /// Oldest first, the way a chat reads.
  final List<NotificationModel> messages;

  const Conversation({required this.packageName, required this.title, required this.messages});

  NotificationModel get latest => messages.last;
  int get unreadCount => messages.where((m) => !m.isRead).length;
  int get recalledCount => messages.where((m) => m.isRecalled).length;
  int get photoCount => messages.where((m) => m.hasImage).length;

  /// More than one person wrote in it: bubbles then name their sender.
  bool get isGroup => senders.length > 1;

  Set<String> get senders => {
        for (final m in messages)
          if (m.messagingUser != null && m.messagingUser!.trim().isNotEmpty) m.messagingUser!.trim(),
      };

  String get key => keyFor(packageName, title);

  static String keyFor(String packageName, String title) => '$packageName\u0000$title';

  /// Whether a notification is a message from a person, rather than an app
  /// telling you something. Android marks messages with the "msg" category;
  /// MessagingStyle notifications carry a sender; and the verified messaging
  /// apps count even when an older version sets neither.
  static bool isMessage(NotificationModel n) {
    if (n.isGroupSummary) return false;
    return n.category == 'msg' || n.messagingUser != null || KnownApps.isMessaging(n.packageName);
  }

  /// Chat apps add an unread count to a conversation's title as messages pile
  /// up ("Family (3 messages)", "Aile (2 mesaj)"); without stripping it one
  /// chat would split into several.
  static final RegExp _countSuffix = RegExp(r'\s*\(\d+[^()]*\)\s*$');

  static String normalizeTitle(String? title, {String? fallback}) {
    final cleaned = (title ?? '').replaceAll(_countSuffix, '').trim();
    if (cleaned.isNotEmpty) return cleaned;
    return (fallback ?? '').trim();
  }

  /// Every conversation in [notifications], the most recently active first.
  static List<Conversation> group(Iterable<NotificationModel> notifications) {
    final byKey = <String, List<NotificationModel>>{};
    final titles = <String, String>{};
    final packages = <String, String>{};
    for (final n in notifications) {
      if (!isMessage(n)) continue;
      final title = normalizeTitle(n.title, fallback: n.messagingUser);
      if (title.isEmpty) continue;
      final key = keyFor(n.packageName, title);
      (byKey[key] ??= []).add(n);
      titles[key] = title;
      packages[key] = n.packageName;
    }
    final conversations = [
      for (final entry in byKey.entries)
        Conversation(
          packageName: packages[entry.key]!,
          title: titles[entry.key]!,
          messages: entry.value..sort((a, b) => a.timestamp.compareTo(b.timestamp)),
        ),
    ];
    conversations.sort((a, b) => b.latest.timestamp.compareTo(a.latest.timestamp));
    return conversations;
  }
}
