import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/presentation/util/reminder.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));
  setUpAll(() => initializeDateFormatting());

  test('tonight is only offered while it is ahead', () {
    List<String> at(int hour) => [for (final (label, _) in reminderChoices(l10n, DateTime(2026, 12, 31, hour))) label];
    expect(at(10), contains(l10n.remindTonight));
    expect(at(20), isNot(contains(l10n.remindTonight)));
  });

  test('tomorrow is the next day, at the end of a year too', () {
    final (_, tomorrow) = reminderChoices(l10n, DateTime(2026, 12, 31, 22)).last;
    expect(tomorrow, DateTime(2027, 1, 1, 9));
  });

  test('the day is only named when it is another', () {
    final now = DateTime(2026, 12, 23, 10);
    expect(reminderLabel(DateTime(2026, 12, 23, 20), 'en', now: now), '20:00');
    expect(reminderLabel(DateTime(2026, 12, 24, 9), 'en', now: now), contains('24'));
  });
}
