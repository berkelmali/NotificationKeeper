import 'package:flutter/material.dart';
import '../theme/app_tokens.dart';

/// Six digits to be read off one screen and found on another. They come in one
/// after the other, and then stand still: they are there to be read.
class CodeDigits extends StatefulWidget {
  final String digits;

  const CodeDigits(this.digits, {super.key});

  @override
  State<CodeDigits> createState() => _CodeDigitsState();
}

class _CodeDigitsState extends State<CodeDigits> with SingleTickerProviderStateMixin {
  static const _each = 280;
  static const _wait = 50;

  late final _length = _each + _wait * widget.digits.length;
  late final _enter = AnimationController(vsync: this, duration: Duration(milliseconds: _length));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _enter.value = 1;
    } else if (!_enter.isCompleted) {
      _enter.forward();
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  Widget _digit(int i) {
    final start = _wait * i / _length;
    final arrival = _enter.drive(
      CurveTween(curve: Interval(start, start + _each / _length, curve: Curves.easeOutCubic)),
    );
    return FadeTransition(
      opacity: arrival,
      child: SlideTransition(
        position: arrival.drive(Tween(begin: const Offset(0, .25), end: Offset.zero)),
        child: Container(
          constraints: const BoxConstraints(minWidth: 42),
          padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: Space.sm),
          decoration: BoxDecoration(
            color: context.colors.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(Radii.md),
          ),
          child: Text(
            widget.digits[i],
            textAlign: TextAlign.center,
            style: context.text.headlineLarge?.copyWith(
              color: context.colors.primary,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final digits = widget.digits;
    return Semantics(
      // One by one, not as a number in the hundred thousands.
      label: digits.split('').join(' '),
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          // A code is read from the left in every language.
          textDirection: TextDirection.ltr,
          children: [
            for (var i = 0; i < digits.length; i++) ...[
              if (i > 0) SizedBox(width: i == digits.length ~/ 2 ? Space.lg : 6),
              _digit(i),
            ],
          ],
        ),
      ),
    );
  }
}
