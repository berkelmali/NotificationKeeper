/// Text compared the way people mean it in Turkish and English: lower case,
/// every Turkish i (ı, İ, I) as i, ş ğ ü ö ç as s g u o c, and no circumflex.
/// So "isik" finds "IŞIK", "sifre" finds "Şifre" and "hala" finds "hâlâ" -
/// half the messages in an archive were typed without those letters anyway.
///
/// The listener folds keywords and codes the same way (TextFolding.kt).
String foldText(String text) {
  final lower = text.toLowerCase();
  if (!_marked.hasMatch(lower)) return lower;
  return lower.replaceAllMapped(_marked, (m) => _plain[m[0]]!);
}

const Map<String, String> _plain = {
  'ı': 'i',
  // What is left of İ once it is lower case: an i, and its dot on its own.
  '\u0307': '',
  'ş': 's',
  'ğ': 'g',
  'ü': 'u',
  'ö': 'o',
  'ç': 'c',
  'â': 'a',
  'î': 'i',
  'û': 'u',
};

final RegExp _marked = RegExp('[ışğüöçâîû\u0307]');

/// Where [query], folded already, stands in [text]: the start and the end of
/// each place. Folding leaves every letter where it was, except in a text that
/// writes its accents as characters of their own; nothing is pointed at there.
List<(int, int)> findFolded(String text, String query) {
  if (query.isEmpty) return const [];
  final folded = foldText(text);
  if (folded.length != text.length) return const [];
  return [
    for (var at = folded.indexOf(query); at >= 0; at = folded.indexOf(query, at + query.length))
      (at, at + query.length),
  ];
}

/// [text] on one line, from a few words before [query] on, so that what a
/// search found is on the part there is room for. [query] is folded already.
String excerptAround(String text, String query, {int lead = 24}) {
  final line = text.replaceAll(RegExp(r'\s'), ' ');
  final found = findFolded(line, query);
  if (found.isEmpty || found.first.$1 <= lead) return line;
  final (start, _) = found.first;
  // From the start of a word: a cut anywhere else could split an emoji.
  final word = line.indexOf(' ', start - lead);
  return '…${line.substring(word < 0 || word >= start ? start : word + 1)}';
}
