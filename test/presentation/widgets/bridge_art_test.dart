import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/presentation/theme/app_theme.dart';
import 'package:app/presentation/widgets/bridge_art.dart';
import 'package:app/presentation/widgets/code_digits.dart';

void main() {
  const left = .15, middle = .5, right = .85;

  double at(double x, BridgeLight light, {double run = 0}) =>
      BridgeArt.litAt(x, left: light.left, right: light.right, reach: light.reach, flow: light.flow, run: run);

  test('the light shows how far the pairing is', () {
    for (final (light, lit) in [
      (BridgeLight.calling, [1, 0, 0]),
      (BridgeLight.finding, [1, 0, 1]),
      (BridgeLight.comparing, [1, 0, 1]),
      (BridgeLight.joined, [1, 1, 1]),
    ]) {
      expect([for (final x in [left, middle, right]) at(x, light)], lit, reason: light.name);
    }
    expect([for (final x in [left, .4, .6, right]) at(x, BridgeLight.confirmed)], [1, 1, 0, 0]);
  });

  test('while the numbers are compared, the bridge is dark at any moment', () {
    for (var run = 0.0; run <= 1; run += .05) {
      for (var x = .32; x < .68; x += .02) {
        expect(at(x, BridgeLight.comparing, run: run), 0);
      }
    }
  });

  test('the running light crosses to the other phone, and rests', () {
    double brightest(double x) =>
        [for (var run = 0.0; run < 1; run += .01) at(x, BridgeLight.calling, run: run)].reduce((a, b) => a > b ? a : b);
    double when(double x) {
      var best = 0.0, time = 0.0;
      for (var run = 0.0; run < 1; run += .01) {
        final now = at(x, BridgeLight.calling, run: run);
        if (now > best) (best, time) = (now, run);
      }
      return time;
    }

    for (final x in [.35, middle, .65, right]) {
      expect(brightest(x), greaterThan(.9));
      expect(at(x, BridgeLight.calling, run: .8), 0);
    }
    expect(when(.35), lessThan(when(middle)));
    expect(when(middle), lessThan(when(.65)));
    expect(when(.65), lessThan(when(right)));
  });

  test('never outside of what can be drawn', () {
    for (final light in BridgeLight.values) {
      for (var run = 0.0; run <= 1; run += .05) {
        for (var x = 0.0; x <= 1; x += .01) {
          expect(at(x, light, run: run), inInclusiveRange(0, 1));
        }
      }
    }
  });

  // One and the same: a new theme would fade in, and that is motion too.
  final theme = AppTheme.darkTheme;
  Widget app(Widget child, {bool still = false, double text = 1}) => MaterialApp(
        theme: theme,
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: still, textScaler: TextScaler.linear(text)),
          child: Scaffold(body: Center(child: child)),
        ),
      );

  testWidgets('the light runs until the phones have found each other', (tester) async {
    await tester.pumpWidget(app(const BridgeArt(light: BridgeLight.calling, width: 280)));
    await tester.pump(const Duration(seconds: 10));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(app(const BridgeArt(light: BridgeLight.comparing, width: 280)));
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('nothing moves where the phone asks for no motion', (tester) async {
    for (final light in BridgeLight.values) {
      await tester.pumpWidget(app(
        Column(children: [BridgeArt(light: light, width: 280), const CodeDigits('042917')]),
        still: true,
      ));
      expect(tester.hasRunningAnimations, isFalse, reason: light.name);
      for (final fade in tester.widgetList<FadeTransition>(
        find.descendant(of: find.byType(CodeDigits), matching: find.byType(FadeTransition)),
      )) {
        expect(fade.opacity.value, 1);
      }
    }
  });

  testWidgets('the digits come in one after the other, and are read out one by one', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(app(const CodeDigits('042917')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    final shown = [
      for (final fade in tester.widgetList<FadeTransition>(
        find.descendant(of: find.byType(CodeDigits), matching: find.byType(FadeTransition)),
      ))
        fade.opacity.value,
    ];
    expect(shown, hasLength(6));
    expect(shown.first, greaterThan(shown[2]));
    expect(shown.last, 0);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('0 4 2 9 1 7'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('large digits still fit a narrow phone', (tester) async {
    await tester.pumpWidget(app(const SizedBox(width: 250, child: CodeDigits('888888')), text: 2));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(CodeDigits)).width, lessThanOrEqualTo(250));
  });
}
