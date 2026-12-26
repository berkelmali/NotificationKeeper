import 'package:intl/intl.dart';
import '../../domain/models/conversation.dart';
import '../../domain/models/notification_model.dart';
import '../../l10n/generated/app_localizations.dart';
import 'chat_time.dart';
import 'message_label.dart';

/// A chat as plain text, to keep or to send on: who it is with, then day by day
/// each message with its time, and what became of it.
///
/// Days are written out. "Today" says nothing to whoever reads the file later.
String chatTranscript(
  Conversation chat, {
  required String apps,
  required AppLocalizations l10n,
  required String locale,
}) {
  final day = DateFormat.yMMMMEEEEd(locale);
  final time = DateFormat.Hm(locale);
  final text = StringBuffer()
    ..writeln(chat.name)
    ..writeln('$apps · ${l10n.chatMessageCount(chat.messages.length)}');
  DateTime? previous;
  for (final m in chat.messages) {
    final at = DateTime.fromMillisecondsSinceEpoch(m.timestamp);
    if (previous == null || daysAgo(previous, at) != 0) {
      text
        ..writeln()
        ..writeln(day.format(at));
    }
    previous = at;
    final start = '${time.format(at)}  ';
    // A message of several lines stays in line with its first one.
    text.writeln('$start${_line(m, chat, l10n).replaceAll('\n', '\n${' ' * start.length}')}');
  }
  return text.toString();
}

String _line(NotificationModel m, Conversation chat, AppLocalizations l10n) {
  final sender = chat.senderOf(m);
  final body = messageBody(m, l10n);
  final line = [
    if (sender != null) '$sender:',
    if (m.hasImage)
      '[${m.isVideo ? l10n.chatVideo : m.hasSeeThroughImage ? l10n.chatSticker : l10n.chatPhoto}]',
    if (body.isNotEmpty) body,
    if (m.isEdited) '(${l10n.chatEditedFrom(m.earlierTexts.join(' → '))})',
    if (m.isRecalled) '(${deletedLabel(m, l10n)})',
  ].join(' ');
  return m.isOwn ? l10n.chatYou(line) : line;
}

/// What a file with [title]'s chat in it is called: the name without what file
/// systems refuse, and not too long for them.
String chatFileName(String title) {
  final name = title
      // A mark belongs to the letter before it; one left over from an emoji goes with it.
      .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N} ().,_&+-]|(?<![\p{L}\p{M}])\p{M}+', unicode: true), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      // A name that starts with a dot is a hidden file.
      .replaceFirst(RegExp(r'^[. ]+'), '');
  final short = String.fromCharCodes(name.runes.take(60)).trim();
  return '${short.isEmpty ? 'chat' : short}.txt';
}
