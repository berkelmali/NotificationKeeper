import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/presentation/theme/app_theme.dart';
import 'package:app/presentation/widgets/highlighted_text.dart';

void main() {
  /// The parts of the text that are marked.
  Future<List<String>> marked(WidgetTester tester, String text, String query) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(body: HighlightedText(text, query: query)),
    ));
    // Whatever is marked, the text itself stays whole.
    expect(find.text(text), findsOneWidget);
    final parts = <String>[];
    tester.widget<Text>(find.byType(Text)).textSpan?.visitChildren((span) {
      if (span is TextSpan && span.style?.backgroundColor != null) parts.add(span.text!);
      return true;
    });
    return parts;
  }

  testWidgets('marks every place, however its Turkish letters were typed', (tester) async {
    expect(await marked(tester, 'Işığı kapat, IŞIĞI!', 'isigi'), ['Işığı', 'IŞIĞI']);
    expect(await marked(tester, 'sifre: Şifreniz', ' ŞİFRE '), ['sifre', 'Şifre']);
  });

  testWidgets('marks nothing without a search, or where it is not found', (tester) async {
    expect(await marked(tester, 'Merhaba', ''), isEmpty);
    expect(await marked(tester, 'Merhaba', '  '), isEmpty);
    expect(await marked(tester, 'Merhaba', 'selam'), isEmpty);
  });
}
