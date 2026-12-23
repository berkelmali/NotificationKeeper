import 'package:flutter/material.dart';
import '../../l10n/generated/app_localizations.dart';
import '../theme/app_tokens.dart';

/// What a search can be narrowed down with (see SearchQuery), to tap instead of
/// remember. Each is put at the end of what is typed.
class SearchTips extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  const SearchTips({super.key, required this.controller, required this.onChanged});

  void _add(String filter) {
    final before = controller.text.trimRight();
    final text = '${before.isEmpty ? '' : '$before '}$filter${filter.endsWith(':') ? '' : ' '}';
    controller.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
    onChanged(text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SizedBox(
      height: 64,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Space.page, vertical: Space.sm),
        children: [
          for (final filter in l10n.searchFilters.split(' ')) ...[
            ActionChip(label: Text(filter), onPressed: () => _add(filter)),
            const SizedBox(width: Space.sm),
          ],
        ],
      ),
    );
  }
}
