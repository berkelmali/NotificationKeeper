import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:app/l10n/generated/app_localizations.dart';
import 'package:app/l10n/generated/app_localizations_en.dart';
import 'package:app/l10n/generated/app_localizations_tr.dart';
import 'package:app/presentation/util/chat_time.dart';

void main() {
  final AppLocalizations en = AppLocalizationsEn();
  final AppLocalizations tr = AppLocalizationsTr();
  final now = DateTime(2026, 11, 15, 14, 30);

  setUpAll(() => initializeDateFormatting('tr'));

  group('daysAgo', () {
    test('counts calendar days, not 24-hour blocks', () {
      expect(daysAgo(DateTime(2026, 11, 15, 0, 1), now), 0);
      expect(daysAgo(DateTime(2026, 11, 14, 23, 59), now), 1, reason: 'a minute before midnight is yesterday');
      expect(daysAgo(DateTime(2026, 3, 28, 12), DateTime(2026, 3, 30, 12)), 2, reason: 'across a DST change');
    });
  });

  test('the end of a pause names the day only when that is not today', () {
    final today = DateTime.now();
    final later = DateTime(today.year, today.month, today.day, 23, 59);
    expect(pauseEnd(later, 'en'), '23:59');
    final tomorrow = DateTime(today.year, today.month, today.day + 1, 9, 5);
    expect(pauseEnd(tomorrow, 'en'), matches(r'^[A-Z][a-z]{2} 09:05$'));
  });

  group('chatTime', () {
    test('today shows the clock', () {
      expect(chatTime(DateTime(2026, 11, 15, 9, 5), now, en, 'en'), '09:05');
    });

    test('yesterday, then the weekday within the week', () {
      expect(chatTime(DateTime(2026, 11, 14, 22), now, en, 'en'), 'Yesterday');
      expect(chatTime(DateTime(2026, 11, 14, 22), now, tr, 'tr'), 'Dün');
      expect(chatTime(DateTime(2026, 11, 11, 10), now, en, 'en'), 'Wednesday');
      expect(chatTime(DateTime(2026, 11, 11, 10), now, tr, 'tr'), 'Çarşamba');
    });

    test('older this year shows the date, other years the full date', () {
      expect(chatTime(DateTime(2026, 10, 4, 10), now, en, 'en'), 'Oct 4');
      expect(chatTime(DateTime(2026, 10, 4, 10), now, tr, 'tr'), '4 Eki');
      expect(chatTime(DateTime(2025, 12, 31, 10), now, en, 'en'), '12/31/2025');
    });
  });

  group('chatDay', () {
    test('names today and yesterday, dates the rest', () {
      expect(chatDay(DateTime(2026, 11, 15, 1), now, tr, 'tr'), 'Bugün');
      expect(chatDay(DateTime(2026, 11, 14, 1), now, tr, 'tr'), 'Dün');
      expect(chatDay(DateTime(2026, 10, 4, 1), now, en, 'en'), 'Sunday, October 4');
      expect(chatDay(DateTime(2026, 10, 4, 1), now, tr, 'tr'), '4 Ekim Pazar');
    });
  });
}
