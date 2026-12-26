import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/repositories/tools_repository.dart';
import '../../domain/text/text_links.dart';
import '../../l10n/generated/app_localizations.dart';
import '../theme/app_tokens.dart';

/// What in a message can be opened, called or copied, each as one button. The
/// app itself goes nowhere: the browser, the mail app or the dialler does.
class LinkChips extends StatelessWidget {
  final String? text;

  const LinkChips({super.key, required this.text});

  Future<void> _use(BuildContext context, TextLink link) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final uri = link.uri;
    if (uri != null && await const ToolsRepository().openLink(uri)) return;
    await Clipboard.setData(ClipboardData(text: link.copyText));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(uri == null ? l10n.copiedToClipboard : l10n.linkNotOpened)));
  }

  @override
  Widget build(BuildContext context) {
    final links = linksIn(text);
    if (links.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.md),
      child: Wrap(
        spacing: Space.sm,
        runSpacing: Space.xs,
        children: [
          for (final link in links)
            ActionChip(
              avatar: Icon(switch (link.kind) {
                LinkKind.web => Icons.link_rounded,
                LinkKind.email => Icons.mail_outline_rounded,
                LinkKind.phone => Icons.call_outlined,
                LinkKind.iban => Icons.content_copy_rounded,
              }),
              label: Text(link.text, maxLines: 1, overflow: TextOverflow.ellipsis),
              onPressed: () => _use(context, link),
            ),
        ],
      ),
    );
  }
}
