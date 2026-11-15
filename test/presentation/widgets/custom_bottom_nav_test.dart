import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/widgets/custom_bottom_nav.dart';

void main() {
  Future<List<int>> pumpNav(WidgetTester tester, int current) async {
    final taps = <int>[];
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(bottomNavigationBar: CustomBottomNav(currentIndex: current, onTap: taps.add)),
    ));
    return taps;
  }

  testWidgets('tapping a tab reports its index', (tester) async {
    final taps = await pumpNav(tester, 0);
    await tester.tap(find.bySemanticsLabel('Archive'));
    await tester.tap(find.bySemanticsLabel('Settings'));
    expect(taps, [1, 3]);
  });

  testWidgets('screen readers hear which tab is selected', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpNav(tester, 2);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Apps')),
      matchesSemantics(label: 'Apps', isButton: true, isSelected: true, hasSelectedState: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Archive')),
      matchesSemantics(label: 'Archive', isButton: true, isSelected: false, hasSelectedState: true, hasTapAction: true),
    );
    semantics.dispose();
  });
}
