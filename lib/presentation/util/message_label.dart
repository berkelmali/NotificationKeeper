import '../../domain/models/notification_model.dart';
import '../../domain/text/message_text.dart';
import '../../l10n/generated/app_localizations.dart';

/// What a message says next to its picture: nothing when the text only
/// announces the picture ("📷 Photo"), and always the caption somebody wrote.
/// A photo that could not be kept is still named.
String messageBody(NotificationModel m, AppLocalizations l10n) {
  final text = (m.content ?? '').trim();
  // Of some apps only the title is kept: a bubble with nothing in it says less.
  if (text.isEmpty) return m.content == null && !m.hasImage && !m.hasFile ? l10n.noText : '';
  if (m.hasImage) return isPicturePlaceholder(text) ? '' : text;
  return isPictureMark(text) ? '📷 ${l10n.chatPhoto}' : text;
}

/// The same on one line, for the chat list, where the picture is only an icon.
String messagePreview(NotificationModel m, AppLocalizations l10n) {
  final body = messageBody(m, l10n);
  if (body.isNotEmpty || !m.hasImage) return body;
  if (m.isVideo) return l10n.chatVideo;
  return m.hasSeeThroughImage ? l10n.chatSticker : l10n.chatPhoto;
}

/// "Deleted by sender after 14 s". Only how long it took to disappear from the
/// notification is known, so nothing is said about less than a second, or about
/// more than a day.
String deletedLabel(NotificationModel m, AppLocalizations l10n) {
  final recalledAt = m.recalledAt;
  if (recalledAt == null) return '';
  final after = Duration(milliseconds: recalledAt - m.timestamp);
  if (after < const Duration(seconds: 1) || after > const Duration(days: 1)) return l10n.chatDeletedBySender;
  return l10n.chatDeletedAfter(
    after.inMinutes < 1
        ? l10n.durationSeconds(after.inSeconds)
        : after.inHours < 1
            ? l10n.durationMinutes(after.inMinutes)
            : l10n.durationHours(after.inHours),
  );
}
