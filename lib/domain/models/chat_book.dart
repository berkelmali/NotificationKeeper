/// How the user arranged their chats: what they call them, which ones are with
/// the same person, and which stay on top or out of sight. What a chat says is
/// in the archive, and none of this changes it.
///
/// A chat goes by its key, the app and its name there (Conversation.keyFor).
class ChatBook {
  /// Stands between the app and the name in a chat's key. No name has it.
  static const String separator = '\u0000';

  /// The user's own names for chats.
  final Map<String, String> names;

  /// Chats that were merged into another one, each with the chat it is part of
  /// now. That one is never part of a third (see [merged]).
  final Map<String, String> partOf;

  final Set<String> pinned;
  final Set<String> hidden;

  const ChatBook({this.names = const {}, this.partOf = const {}, this.pinned = const {}, this.hidden = const {}});

  /// The chat that [key]'s messages are shown in.
  String chatOf(String key) => partOf[key] ?? key;

  /// Calls a chat [name]; an empty name gives it back the one it has in its app.
  ChatBook named(String key, String name) =>
      _with(names: name.trim().isEmpty ? ({...names}..remove(key)) : {...names, key: name.trim()});

  /// Shows [other], and all that was merged into it, as part of [key].
  ChatBook merged(String key, String other) {
    final into = chatOf(key);
    final from = chatOf(other);
    if (into == from) return this;
    return _with(partOf: {
      for (final MapEntry(key: part, value: whole) in partOf.entries) part: whole == from ? into : whole,
      from: into,
    });
  }

  /// Makes everything that was merged into [key] a chat of its own again.
  ChatBook separated(String key) => _with(partOf: {...partOf}..removeWhere((_, whole) => whole == key));

  /// With chats merged the way [other] has them.
  ChatBook mergedAs(ChatBook other) => _with(partOf: other.partOf);

  ChatBook withPinned(String key, bool on) => _with(pinned: on ? {...pinned, key} : ({...pinned}..remove(key)));

  ChatBook withHidden(String key, bool on) => _with(hidden: on ? {...hidden, key} : ({...hidden}..remove(key)));

  /// With what [other] knows on top, for a backup that is restored.
  ChatBook plus(ChatBook other) {
    var book = _with(
      names: {...names, ...other.names},
      pinned: {...pinned, ...other.pinned},
      hidden: {...hidden, ...other.hidden},
    );
    for (final MapEntry(key: part, value: whole) in other.partOf.entries) {
      book = book.merged(whole, part);
    }
    return book;
  }

  ChatBook _with({
    Map<String, String>? names,
    Map<String, String>? partOf,
    Set<String>? pinned,
    Set<String>? hidden,
  }) =>
      ChatBook(
        names: names ?? this.names,
        partOf: partOf ?? this.partOf,
        pinned: pinned ?? this.pinned,
        hidden: hidden ?? this.hidden,
      );

  Map<String, Object> toJson() => {
        'names': names,
        'partOf': partOf,
        'pinned': [...pinned],
        'hidden': [...hidden],
      };

  /// Reads back [toJson]; whatever is not as expected is left out.
  factory ChatBook.fromJson(Object? json) {
    if (json is! Map) return const ChatBook();
    bool isKey(Object? value) => value is String && value.contains(separator);
    Map<String, String> byKey(Object? value) => {
          if (value is Map)
            for (final MapEntry(:key, :value) in value.entries)
              if (isKey(key) && value is String) key as String: value,
        };
    Set<String> keys(Object? value) => {if (value is List) ...value.where(isKey).cast<String>()};
    // Through [plus], so that merges that go in a circle cannot come in.
    return const ChatBook().plus(ChatBook(
      names: byKey(json['names']),
      partOf: byKey(json['partOf'])..removeWhere((_, whole) => !isKey(whole)),
      pinned: keys(json['pinned']),
      hidden: keys(json['hidden']),
    ));
  }
}
