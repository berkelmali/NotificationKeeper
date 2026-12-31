import 'package:flutter/widgets.dart';

/// The tabs of the app, of which one is on show. The others keep where they
/// were scrolled to, but stand still: a sticker that moves went on playing in a
/// tab nobody was looking at, and kept the processor busy for as long as the
/// app was open.
class TabStack extends StatelessWidget {
  final int index;
  final List<Widget> children;

  const TabStack({super.key, required this.index, required this.children});

  @override
  Widget build(BuildContext context) => IndexedStack(
        index: index,
        children: [
          for (final (i, tab) in children.indexed) TickerMode(enabled: i == index, child: tab),
        ],
      );
}
