import 'package:flutter/material.dart';
import '../theme/app_tokens.dart';
import '../../l10n/generated/app_localizations.dart';

/// Feature 3 (Unique): Tag management widget for notifications
class TagChips extends StatelessWidget {
  final List<String> tags;
  final VoidCallback? onAddTag;
  final Function(String)? onRemoveTag;
  final bool editable;

  const TagChips({
    super.key,
    required this.tags,
    this.onAddTag,
    this.onRemoveTag,
    this.editable = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final tag in tags)
          InputChip(
            avatar: Icon(Icons.label_outline_rounded, color: context.colors.onTertiaryContainer),
            label: Text(tag),
            labelStyle: context.text.labelLarge?.copyWith(color: context.colors.onTertiaryContainer),
            backgroundColor: context.colors.tertiaryContainer,
            side: BorderSide.none,
            deleteIconColor: context.colors.onTertiaryContainer,
            onDeleted: editable && onRemoveTag != null ? () => onRemoveTag!(tag) : null,
          ),
        if (editable && onAddTag != null)
          ActionChip(
            avatar: const Icon(Icons.add_rounded),
            label: Text(l10n.addTagTitle),
            onPressed: onAddTag,
          ),
      ],
    );
  }
}

/// Dialog for adding a new tag
class AddTagDialog extends StatefulWidget {
  final List<String> existingTags;
  final List<String> suggestedTags;

  const AddTagDialog({
    super.key,
    required this.existingTags,
    this.suggestedTags = const ['Important', 'Work', 'Personal', 'Shopping', 'Social', 'News', 'Finance', 'Travel'],
  });

  @override
  State<AddTagDialog> createState() => _AddTagDialogState();
}

class _AddTagDialogState extends State<AddTagDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final availableSuggestions = widget.suggestedTags
        .where((t) => !widget.existingTags.contains(t))
        .toList();

    return AlertDialog(
      backgroundColor: context.colors.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: context.colors.primaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.label_rounded, color: context.colors.onPrimaryContainer, size: 20),
          ),
          const SizedBox(width: 12),
          Text(l10n.addTagTitle),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            decoration: InputDecoration(
              hintText: l10n.enterTagNameHint,
              prefixIcon: const Icon(Icons.label_outline_rounded),
            ),
            autofocus: true,
            onSubmitted: (value) {
              if (value.trim().isNotEmpty) {
                Navigator.of(context).pop(value.trim());
              }
            },
          ),
          if (availableSuggestions.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              l10n.suggestionsLabel,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: context.colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: availableSuggestions.map((tag) {
                return GestureDetector(
                  onTap: () => Navigator.of(context).pop(tag),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: context.colors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: context.colors.primary.withValues(alpha: 0.3),
                        width: 0.5,
                      ),
                    ),
                    child: Text(
                      tag,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.colors.primary,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancelAction),
        ),
        ElevatedButton(
          onPressed: () {
            if (_controller.text.trim().isNotEmpty) {
              Navigator.of(context).pop(_controller.text.trim());
            }
          },
          child: Text(l10n.addAction),
        ),
      ],
    );
  }
}
