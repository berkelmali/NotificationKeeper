import '../models/notification_model.dart';
import 'text_folding.dart';

/// A search as it is typed: words, "words in quotes", and what narrows it down,
/// in English or Turkish:
///
///   app:whatsapp   uygulama:whatsapp
///   from:ayşe      kimden:ayşe
///   tag:iş         etiket:iş
///   is:unread      durum:okunmamış   (starred, deleted, edited, reminder)
///   has:photo      içerik:foto       (file, video, voice, link, code)
///   before:2026-12-24, after:, on:   önce:, sonra:, tarih:
///
/// Something in that form that means nothing here is searched for as it stands.
class SearchQuery {
  final List<String> words;
  final List<bool Function(NotificationModel, String Function(String) appLabel)> _filters;

  SearchQuery._(this.words, this._filters);

  bool get isEmpty => words.isEmpty && _filters.isEmpty;

  /// Whether anything but plain words is in it.
  bool get hasFilters => _filters.isNotEmpty;

  bool matches(NotificationModel n, String Function(String packageName) appLabel) =>
      words.every((w) =>
          n.foldedText.contains(w) ||
          n.packageName.toLowerCase().contains(w) ||
          foldText(n.tags ?? '').contains(w)) &&
      _filters.every((fits) => fits(n, appLabel));

  static final _token = RegExp(r'([\p{L}]+):(?:"([^"]*)"|(\S+))|"([^"]*)"', unicode: true);

  /// Words that are not in quotes are one phrase, as they always were: "saat
  /// sekizde" finds what says just that.
  factory SearchQuery.parse(String text) {
    final words = <String>[];
    final filters = <bool Function(NotificationModel, String Function(String))>[];
    final rest = text.replaceAllMapped(_token, (m) {
      if (m[4] != null) {
        final quoted = foldText(m[4]!.trim());
        if (quoted.isNotEmpty) words.add(quoted);
        return ' ';
      }
      final filter = _filterFor(foldText(m[1]!), foldText((m[2] ?? m[3])!.trim()));
      if (filter == null) return m[0]!;
      filters.add(filter);
      return ' ';
    });
    final phrase = foldText(rest.replaceAll(RegExp(r'\s+'), ' ').trim());
    if (phrase.isNotEmpty) words.add(phrase);
    return SearchQuery._(words, filters);
  }

  static bool Function(NotificationModel, String Function(String))? _filterFor(String key, String value) {
    if (value.isEmpty) return null;
    switch (key) {
      case 'app' || 'uygulama':
        return (n, label) => foldText(label(n.packageName)).contains(value) || n.packageName.contains(value);
      case 'from' || 'kimden':
        return (n, _) => foldText(n.messagingUser ?? n.title ?? '').contains(value);
      case 'tag' || 'etiket':
        return (n, _) => n.tagList.any((t) => foldText(t).startsWith(value));
      case 'is' || 'durum':
        return switch (value) {
          'unread' || 'okunmamis' => (n, _) => !n.isRead,
          'read' || 'okunmus' => (n, _) => n.isRead,
          'starred' || 'yildizli' => (n, _) => n.isStarred,
          'deleted' || 'silinmis' || 'silinen' => (n, _) => n.isRecalled,
          'edited' || 'duzenlenmis' || 'duzenlenen' => (n, _) => n.isEdited,
          'reminder' || 'hatirlatma' => (n, _) => n.remindAt != null,
          _ => null,
        };
      case 'has' || 'icerik':
        return switch (value) {
          'photo' || 'foto' || 'fotograf' => (n, _) => n.hasImage && !n.isVideo,
          'video' => (n, _) => n.isVideo,
          'voice' || 'ses' => (n, _) => n.isSound,
          'file' || 'dosya' => (n, _) => n.hasFile || n.hasImage,
          'link' || 'baglanti' => (n, _) => n.hasLink,
          'code' || 'kod' => (n, _) => n.isOtp,
          _ => null,
        };
      case 'before' || 'once' || 'after' || 'sonra' || 'on' || 'tarih':
        final day = _day(value);
        if (day == null) return null;
        final start = day.millisecondsSinceEpoch;
        final end = DateTime(day.year, day.month, day.day + 1).millisecondsSinceEpoch;
        return switch (key) {
          'before' || 'once' => (n, _) => n.timestamp < start,
          'after' || 'sonra' => (n, _) => n.timestamp >= end,
          _ => (n, _) => n.timestamp >= start && n.timestamp < end,
        };
    }
    return null;
  }

  /// 2026-12-24, or 24.12.2026 as it is written in Turkish.
  static DateTime? _day(String value) {
    final iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch(value);
    final local = RegExp(r'^(\d{1,2})[./](\d{1,2})[./](\d{4})$').firstMatch(value);
    final (y, m, d) = iso != null
        ? (int.parse(iso[1]!), int.parse(iso[2]!), int.parse(iso[3]!))
        : local != null
            ? (int.parse(local[3]!), int.parse(local[2]!), int.parse(local[1]!))
            : (0, 0, 0);
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    final day = DateTime(y, m, d);
    return day.month == m ? day : null;
  }
}
