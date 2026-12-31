import 'package:app/presentation/widgets/tab_stack.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Moves for as long as it is there, like a sticker in a chat.
class _Moving extends StatefulWidget {
  const _Moving();

  @override
  State<_Moving> createState() => _MovingState();
}

class _MovingState extends State<_Moving> with SingleTickerProviderStateMixin {
  late final controller = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(opacity: controller, child: const Text('moving'));
}

void main() {
  Widget app(int index) => MaterialApp(home: TabStack(index: index, children: const [Text('still'), _Moving()]));

  testWidgets('what moves in a tab stands still while another one is on show', (tester) async {
    await tester.pumpWidget(app(1));
    final moving = tester.state<_MovingState>(find.byType(_Moving));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isTrue);

    await tester.pumpWidget(app(0));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'nothing on the screen changes');

    await tester.pumpWidget(app(1));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isTrue);
    expect(tester.state<_MovingState>(find.byType(_Moving)), same(moving), reason: 'the tab is as it was left');
  });
}
