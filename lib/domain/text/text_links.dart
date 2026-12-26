/// What in a text can be opened, called or copied on its own: a link, an e-mail
/// address, a phone number, an IBAN.
library;

enum LinkKind { web, email, phone, iban }

class TextLink {
  final LinkKind kind;

  /// As it stands in the text.
  final String text;

  const TextLink(this.kind, this.text);

  /// What Android opens it with. An IBAN can only be copied.
  Uri? get uri => switch (kind) {
        LinkKind.web => Uri.tryParse(text.contains('://') ? text : 'https://$text'),
        LinkKind.email => Uri(scheme: 'mailto', path: text),
        LinkKind.phone => Uri(scheme: 'tel', path: text.replaceAll(RegExp(r'[^\d+]'), '')),
        LinkKind.iban => null,
      };

  /// Worth copying without the spaces it is written with.
  String get copyText => kind == LinkKind.iban ? text.replaceAll(' ', '') : text;

  @override
  bool operator ==(Object other) => other is TextLink && other.kind == kind && other.text == text;

  @override
  int get hashCode => Object.hash(kind, text);

  @override
  String toString() => '$kind $text';
}

final _web = RegExp(r'(?:https?://|www\.)[^\s<>"]+', caseSensitive: false);
final _email = RegExp(r'[\w.+-]+@[\w-]+(?:\.[\w-]+)+');
final _iban = RegExp(r'\b[A-Z]{2}\d{2}(?: ?[A-Z0-9]){11,30}\b');

// Written the way people and firms write a number to call: with its country
// code, or a Turkish one with or without the 0. A number of a parcel or a card
// has no such form.
final _phone = RegExp(
  r'(?<![\d+])(?:\+\d{1,3}[ .-]?(?:\(\d{2,4}\)|\d{2,4})(?:[ .-]?\d{2,4}){2,3}|0?[ ]?\(?(?:5\d{2}|[2348]\d{2})\)?[ .-]?\d{3}[ .-]?\d{2}[ .-]?\d{2}|444[ .-]?\d[ .-]?\d{3})(?!\d)',
);

/// The links in [text], in the order they come, each once.
List<TextLink> linksIn(String? text) {
  if (text == null || text.isEmpty) return const [];
  final found = <(int, int, TextLink)>[];
  void add(LinkKind kind, int start, String value) {
    final end = start + value.length;
    if (value.isEmpty || found.any((f) => start < f.$2 && end > f.$1)) return;
    found.add((start, end, TextLink(kind, value)));
  }

  for (final m in _web.allMatches(text)) {
    // The full stop or bracket after a link is the sentence's.
    add(LinkKind.web, m.start, m[0]!.replaceFirst(RegExp(r'''[.,;:!?)\]}'’”]+$'''), ''));
  }
  for (final m in _email.allMatches(text)) {
    add(LinkKind.email, m.start, m[0]!);
  }
  for (final m in _iban.allMatches(text)) {
    final iban = _wholeIban(m[0]!);
    if (iban != null) add(LinkKind.iban, m.start, iban);
  }
  for (final m in _phone.allMatches(text)) {
    final value = m[0]!.trimLeft();
    add(LinkKind.phone, m.start + m[0]!.length - value.length, value);
  }
  found.sort((a, b) => a.$1.compareTo(b.$1));
  return {for (final f in found) f.$3}.toList();
}

/// [text] up to where it is an IBAN by its check digits: a word in capitals
/// after it looks like more of it.
String? _wholeIban(String text) {
  for (var end = text.length; end > 0; end--) {
    final part = text.substring(0, end);
    if (part.endsWith(' ')) continue;
    final bare = part.replaceAll(' ', '');
    if (bare.length < 15) return null;
    if (bare.length > 34) continue;
    var rest = 0;
    for (final unit in (bare.substring(4) + bare.substring(0, 4)).codeUnits) {
      rest = unit <= 57 ? (rest * 10 + unit - 48) % 97 : (rest * 100 + unit - 55) % 97;
    }
    if (rest == 1) return part;
  }
  return null;
}
