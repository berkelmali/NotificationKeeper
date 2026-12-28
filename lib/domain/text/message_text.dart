import 'package:flutter/widgets.dart' show StringCharacters;

import 'text_folding.dart';

/// What a chat app writes in place of a photo or a sticker sent without a word:
/// "📷 Photo", "Fotoğraf", "😂 Sticker", or the camera on its own. Next to the
/// picture itself such a line only says it twice, and in the sender's language.
///
/// The whole text has to be that. "📷 Çok güzel çıktı!" is what somebody wrote
/// under their photo, and is always shown.
bool isPicturePlaceholder(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty || isPictureMark(trimmed)) return true;
  final folded = foldText(trimmed);
  return _pictureWord.hasMatch(folded) || _pictureSent.hasMatch(folded);
}

/// Only the camera, which is also what the listener writes for a photo that
/// came with no text at all.
bool isPictureMark(String text) => _pictureMark.hasMatch(text.trim());

/// The camera or the framed picture, with or without its emoji style mark.
final RegExp _pictureMark = RegExp('^(?:📷|📸|🖼)\uFE0F?\$', unicode: true);

/// The word on its own, after any emoji: Telegram and WhatsApp put one first.
final RegExp _pictureWord = RegExp(
  r'^[^\p{L}\p{N}]*(?:photo|fotograf|foto|image|picture|resim|gorsel|sticker|cikartma)\.?$',
  unicode: true,
);

/// "💟 Bir çıkartma gönderdi", "📷 Sent a photo": as WhatsApp writes it today.
/// Without the emoji, somebody could have written that.
final RegExp _pictureSent = RegExp(
  r'^[^\p{L}\p{N}]*\p{Extended_Pictographic}[^\p{L}\p{N}]*'
  r'(?:(?:bir )?(?:fotograf|resim|gorsel|cikartma) gonderdi|sent (?:a |an )?(?:photo|picture|image|sticker))\.?$',
  unicode: true,
);

/// Whether [text] announces something a chat app sends besides words, in its
/// own way: with one of these in front. The listener goes by the same ones
/// (MediaKind.kt).
bool announcesMedia(String text) => _mediaMark.hasMatch(text.trimLeft());

/// The same for a photo or a sticker alone.
bool announcesPicture(String text) => RegExp('^(?:📷|📸|🖼|💟)', unicode: true).hasMatch(text.trimLeft());

final RegExp _mediaMark = RegExp('^(?:📷|📸|🖼|💟|🎥|📹|🎬|📽|👾|🎤|🎙|🎵|🎧|🎶|📄|📎|📃|📁)', unicode: true);

/// How many emoji [text] consists of, or 0 when there is anything else in it.
int emojiOnlyLength(String text) {
  var count = 0;
  for (final character in text.trim().characters) {
    if (character.trim().isEmpty) continue;
    if (!_emoji.hasMatch(character)) return 0;
    count++;
  }
  return count;
}

/// One whole emoji, as a person sees it: a picture with whatever is joined to
/// it (a skin tone, a family), a flag, or a keycap. A plain digit is not one.
final RegExp _emoji = RegExp(
  '^(?:\\p{Extended_Pictographic}|\\p{Regional_Indicator}{2}|[0-9#*]\uFE0F?\u20E3)',
  unicode: true,
);
