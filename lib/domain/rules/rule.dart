import 'dart:convert';
import '../models/notification_model.dart';
import '../text/text_folding.dart';

/// What a rule does with the notifications it is about, as Rule.kt names it.
enum RuleAction { tag, star, alert, sweep, digest, discard }

/// What the user wants done with certain notifications. The listener applies it
/// (Rule.kt); the app edits it, and shows what it would have been about.
class Rule {
  final String id;
  final String name;
  final bool on;
  final Set<String> apps;

  /// One of these, as the beginning of a word: "kargo" finds "kargonuz".
  final List<String> words;

  /// Minutes of the day; [from] later than [to] goes over midnight.
  final int? from;
  final int? to;
  final RuleAction action;
  final String? tag;

  const Rule({
    required this.id,
    this.name = '',
    this.on = true,
    this.apps = const {},
    this.words = const [],
    this.from,
    this.to,
    required this.action,
    this.tag,
  });

  bool get isTimed => from != null && to != null;

  /// Whether it says anything about when it applies. One that does not applies
  /// to nothing rather than to everything.
  bool get isAboutSomething => apps.isNotEmpty || words.any((w) => w.trim().isNotEmpty) || isTimed;

  /// Whether it can be saved: a rule that only adds a tag needs one.
  bool get isComplete => isAboutSomething && (action != RuleAction.tag || (tag?.trim().isNotEmpty ?? false));

  bool matches(NotificationModel n) {
    if (!isAboutSomething || n.isOwn) return false;
    if (apps.isNotEmpty && !apps.contains(n.packageName)) return false;
    if (isTimed) {
      final at = DateTime.fromMillisecondsSinceEpoch(n.timestamp);
      final minute = at.hour * 60 + at.minute;
      if (from! <= to! ? minute < from! || minute >= to! : minute < from! && minute >= to!) return false;
    }
    final folded = [for (final w in words) foldText(w.trim())].where((w) => w.isNotEmpty);
    if (folded.isEmpty) return true;
    final text = foldText('${n.title ?? ''} ${n.content ?? ''}');
    return folded.any((w) => _startsAWord(text, w));
  }

  static final _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

  static bool _startsAWord(String text, String word) {
    for (var at = text.indexOf(word); at >= 0; at = text.indexOf(word, at + 1)) {
      if (at == 0 || !_letterOrDigit.hasMatch(text[at - 1])) return true;
    }
    return false;
  }

  Rule copyWith({
    String? name,
    bool? on,
    Set<String>? apps,
    List<String>? words,
    (int, int)? Function()? time,
    RuleAction? action,
    String? tag,
  }) {
    final span = time == null ? (isTimed ? (from!, to!) : null) : time();
    return Rule(
      id: id,
      name: name ?? this.name,
      on: on ?? this.on,
      apps: apps ?? this.apps,
      words: words ?? this.words,
      from: span?.$1,
      to: span?.$2,
      action: action ?? this.action,
      tag: tag ?? this.tag,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'on': on,
        'apps': apps.toList(),
        'words': words,
        'from': from,
        'to': to,
        'action': action.name,
        'tag': tag,
      };

  static Rule? _fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final action = RuleAction.values.where((a) => a.name == json['action']).firstOrNull;
    if (action == null) return null;
    return Rule(
      id: '${json['id']}',
      name: json['name'] as String? ?? '',
      on: json['on'] as bool? ?? true,
      apps: {...?(json['apps'] as List?)?.cast<String>()},
      words: [...?(json['words'] as List?)?.cast<String>()],
      from: json['from'] as int?,
      to: json['to'] as int?,
      action: action,
      tag: json['tag'] as String?,
    );
  }

  static String encode(List<Rule> rules) => jsonEncode([for (final r in rules) r.toJson()]);

  static List<Rule> decode(String? json) {
    if (json == null || json.isEmpty) return [];
    try {
      return (jsonDecode(json) as List).map(_fromJson).whereType<Rule>().toList();
    } catch (_) {
      return [];
    }
  }
}
