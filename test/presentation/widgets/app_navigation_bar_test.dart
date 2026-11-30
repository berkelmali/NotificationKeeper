import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/widgets/app_navigation_bar.dart';

void main() {
  Future<List<int>> pumpNav(WidgetTester tester, {int current = 0, int unread = 0, bool reduceMotion = false}) async {
    final taps = <int>[];
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Scaffold(
          bottomNavigationBar: AppNavigationBar(currentIndex: current, onTap: taps.add, unreadChats: unread),
        ),
      ),
    ));
    return taps;
  }

  testWidgets('the four tabs are Chats, Notifications, Apps and Settings', (tester) async {
    await pumpNav(tester);
    for (final label in ['Chats', 'Notifications', 'Apps', 'Settings']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('tapping a tab reports its index', (tester) async {
    final taps = await pumpNav(tester);
    await tester.tap(find.text('Notifications'));
    await tester.tap(find.text('Settings'));
    expect(taps, [1, 3]);
  });

  testWidgets('screen readers hear which tab is selected', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpNav(tester, current: 2);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text('Apps')),
      isSemantics(isSelected: true, hasSelectedState: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.text('Notifications')),
      isSemantics(isSelected: false, hasSelectedState: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  testWidgets('the Chats tab counts unread messages, up to 99+', (tester) async {
    await pumpNav(tester);
    expect(find.byWidgetPredicate((w) => w is Badge && w.isLabelVisible), findsNothing);

    await pumpNav(tester, unread: 7);
    expect(find.text('7'), findsOneWidget);

    await pumpNav(tester, unread: 250);
    expect(find.text('99+'), findsOneWidget);
  });

  testWidgets('with animations removed the indicator does not slide', (tester) async {
    await pumpNav(tester, reduceMotion: true);
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).animationDuration, Duration.zero);

    await pumpNav(tester);
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).animationDuration, isNull);
  });
}
