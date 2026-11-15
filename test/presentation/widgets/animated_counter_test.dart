import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/presentation/widgets/animated_counter.dart';

Widget _host(Widget child, {bool reducedMotion = false}) => MaterialApp(
      builder: (context, page) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reducedMotion),
        child: page!,
      ),
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  testWidgets('counts up to the value', (tester) async {
    await tester.pumpWidget(_host(const AnimatedCounter(value: 120)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('120'), findsNothing, reason: 'still counting');
    await tester.pumpAndSettle();
    expect(find.text('120'), findsOneWidget);
  });

  testWidgets('with reduced motion it shows the value straight away', (tester) async {
    await tester.pumpWidget(_host(const AnimatedCounter(value: 120), reducedMotion: true));
    await tester.pump();
    expect(find.text('120'), findsOneWidget);
  });

  testWidgets('uses same-width digits, so the number does not jitter', (tester) async {
    await tester.pumpWidget(_host(const AnimatedCounter(value: 7, style: TextStyle(fontSize: 30))));
    await tester.pumpAndSettle();
    final text = tester.widget<Text>(find.text('7'));
    expect(text.style?.fontFeatures, contains(const FontFeature.tabularFigures()));
    expect(text.style?.fontSize, 30, reason: 'the given style is kept');
  });
}
