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
