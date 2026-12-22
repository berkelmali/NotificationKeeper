import 'package:flutter/material.dart';
import '../../domain/text/text_folding.dart';
import '../theme/app_tokens.dart';

/// [text] with every place where [query] stands in it marked, whichever way
/// its Turkish letters were typed.
class HighlightedText extends StatelessWidget {
  final String text;
  final String query;
  final TextStyle? style;
  final int? maxLines;

  const HighlightedText(this.text, {super.key, required this.query, this.style, this.maxLines});

  @override
  Widget build(BuildContext context) {
    final overflow = maxLines == null ? null : TextOverflow.ellipsis;
    final found = findFolded(text, foldText(query.trim()));
    if (found.isEmpty) return Text(text, style: style, maxLines: maxLines, overflow: overflow);

    final mark = TextStyle(
      fontWeight: FontWeight.w700,
      color: context.colors.onTertiaryContainer,
      backgroundColor: context.colors.tertiaryContainer,
    );
    final spans = <TextSpan>[];
    var end = 0;
    for (final (from, to) in found) {
      if (from > end) spans.add(TextSpan(text: text.substring(end, from)));
      spans.add(TextSpan(text: text.substring(from, to), style: mark));
      end = to;
    }
    if (end < text.length) spans.add(TextSpan(text: text.substring(end)));
    return Text.rich(TextSpan(children: spans), style: style, maxLines: maxLines, overflow: overflow);
  }
}
