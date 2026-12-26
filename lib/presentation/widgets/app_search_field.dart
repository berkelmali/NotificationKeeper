import 'package:flutter/material.dart';
import '../theme/app_tokens.dart';

/// The app's search box: a pill-shaped filled field with a search icon and a
/// clear button once something is typed.
///
/// A text field rather than Material's SearchBar on purpose: SearchBar draws a
/// 56 dp bar, but the field a screen reader lands on inside it is one text
/// line tall - well under Android's 48 dp touch target. This one is the field,
/// edge to edge.
class AppSearchField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;

  /// Called after the clear button empties the field.
  final VoidCallback? onCleared;

  const AppSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.onCleared,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        focusNode: focusNode,
        autofocus: autofocus,
        textInputAction: TextInputAction.search,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        // Or the keyboard would be back whenever a screen that was opened from
        // here closes.
        onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
        decoration: InputDecoration(
          hintText: hintText,
          prefixIcon: const Padding(
            padding: EdgeInsetsDirectional.only(start: Space.lg, end: Space.sm),
            child: Icon(Icons.search_rounded),
          ),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () {
                    controller.clear();
                    onChanged?.call('');
                    onCleared?.call();
                  },
                ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        ),
      ),
    );
  }
}
