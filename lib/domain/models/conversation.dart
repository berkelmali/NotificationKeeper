import '../apps/known_apps.dart';
import '../text/text_folding.dart';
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

  /// Several people write in it: bubbles then name their sender.
  final bool isGroup;

  const Conversation({
    required this.packageName,
    required this.title,
    required this.messages,
    this.isGroup = false,
  });

  NotificationModel get latest => messages.last;
  int get unreadCount => messages.where((m) => !m.isRead).length;
  int get recalledCount => messages.where((m) => m.isRecalled).length;
  int get photoCount => messages.where((m) => m.hasImage).length;

  /// The messages [query] (see [foldText]) is in: in what they say or, where
  /// several people write, in who said it.
  Iterable<NotificationModel> saying(String query) => messages.where((m) => _says(m, query));

  /// The latest of them, or null when there is none.
  NotificationModel? latestSaying(String query) {
    for (final m in messages.reversed) {
      if (_says(m, query)) return m;
    }
    return null;
  }

  bool _says(NotificationModel m, String query) =>
      m.foldedContent.contains(query) || foldText(senderOf(m) ?? '').contains(query);

  /// Who wrote [m], where that has to be said: in a group, for everybody but the
  /// phone's owner.
  String? senderOf(NotificationModel m) {
    final name = isGroup && !m.isOwn ? m.messagingUser?.trim() ?? '' : '';
    return name.isEmpty ? null : name;
  }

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

  /// How "message" begins in the languages chat apps are used in; the listener
  /// has the same list (ChatTitle.kt).
  static const String _message = r'messag|mesaj|ileti(?!\p{L})|nachricht|mensaj|mensag|missatg|bericht|meddeland|'
      r'melding|besked|viest|wiadomo|zpráv|správ|üzenet|pesan|mesej|tin nhắn|сообщ|повідомл|'
      r'μηνύμα|رسا|پیام|הודע|संदेश|ข้อความ|メッセージ|消息|訊息|讯息|메시지';

  /// Chat apps add an unread count to a conversation's title as messages pile
  /// up ("Family (3 messages)", "Aile (2 mesaj)"); without stripping it one chat
  /// would split into several. Any other number is part of the name: "Veliler
  /// (2. sınıf)", "Mezunlar (2019)".
  static final RegExp _count = RegExp(
    r'\s*\(\p{Nd}+[^()]*(?:' '$_message' r')[^()]*\)(?=\s*$|:\s)',
    unicode: true,
    caseSensitive: false,
  );

  /// A count without a word, as Telegram writes it on older phones. It could
  /// also be how a group is called, so it only counts after a person's name.
  static final RegExp _bareCount = RegExp(r'^\s*\(\d{1,3}\)$');

  static String normalizeTitle(String? title, {String? sender}) {
    final name = (title ?? '').replaceAll(_count, '').trim();
    final person = (sender ?? '').trim();
    if (person.isEmpty) return name;
    final isPerson = name.isEmpty || name.startsWith(person) && _bareCount.hasMatch(name.substring(person.length));
    return isPerson ? person : name;
  }

  /// The group in "Family: Ayşe" or "Family (3 messages): Ayşe" - how Android
  /// titles a group chat's notification, after whoever wrote last - or null
  /// when [title] is not one. A name with a colon in it is told apart by
  /// [senders]: what follows the group must be somebody who writes in this app.
  static String? _groupIn(String title, Set<String> senders) {
    if (senders.contains(title)) return null;
    for (var at = title.indexOf(': '); at > 0; at = title.indexOf(': ', at + 1)) {
      if (senders.contains(title.substring(at + 2).trim())) {
        final group = normalizeTitle(title.substring(0, at));
        return group.isEmpty ? null : group;
      }
    }
    return null;
  }

  /// Every conversation in [notifications], the most recently active first.
  static List<Conversation> group(Iterable<NotificationModel> notifications) {
    final messages = notifications.where(isMessage).toList();
    // Who writes in each app. Rows kept before 2.0.6 carry the name of whoever
    // wrote last in the group, not of who wrote that row, so a row's own
    // sender is not enough to read its title.
    final senders = <String, Set<String>>{};
    for (final n in messages) {
      final sender = n.messagingUser?.trim() ?? '';
      if (sender.isNotEmpty && !n.isOwn) (senders[n.packageName] ??= {}).add(sender);
    }

    final byKey = <String, List<NotificationModel>>{};
    final titles = <String, String>{};
    final groups = <String>{};
    for (final n in messages) {
      // The owner's own name says nothing about whose chat it is.
      final name = normalizeTitle(n.title, sender: n.isOwn ? null : n.messagingUser);
      if (name.isEmpty) continue;
      final writers = senders[n.packageName] ?? const <String>{};
      final group = _groupIn(name, writers);
      // A chat with one person can come out as "Ayşe: Ayşe".
      final isGroup = group != null && name != '$group: $group';
      final title = group ?? name;
      final key = keyFor(n.packageName, title);
      (byKey[key] ??= []).add(n);
      titles[key] = title;
      if (isGroup) groups.add(key);
    }
    final conversations = [
      for (final MapEntry(:key, :value) in byKey.entries)
        Conversation(
          packageName: value.first.packageName,
          title: titles[key]!,
          // Messages of the same second stay in the order they arrived.
          messages: value
            ..sort((a, b) {
              final byTime = a.timestamp.compareTo(b.timestamp);
              return byTime != 0 ? byTime : a.id.compareTo(b.id);
            }),
          isGroup: groups.contains(key) || _writers(value) > 1,
        ),
    ];
    conversations.sort((a, b) => b.latest.timestamp.compareTo(a.latest.timestamp));
    return conversations;
  }

  /// How many people write to the phone's owner in it.
  static int _writers(List<NotificationModel> messages) => {
        for (final m in messages)
          if (m.messagingUser?.trim() case final String name when name.isNotEmpty && !m.isOwn) name,
      }.length;
}
