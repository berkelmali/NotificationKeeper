import 'package:intl/intl.dart';
import '../../l10n/generated/app_localizations.dart';

/// Whole calendar days from [t] to [now]: 0 today, 1 yesterday. Counted on
/// dates rather than hours, so a daylight-saving night is still one day.
int daysAgo(DateTime t, DateTime now) {
  final a = DateTime.utc(t.year, t.month, t.day);
  final b = DateTime.utc(now.year, now.month, now.day);
  return b.difference(a).inDays;
}

/// The time a chat list shows, as every messaging app does it: the clock
/// today, "Yesterday", the weekday within the week, then the date.
String chatTime(DateTime t, DateTime now, AppLocalizations l10n, String locale) {
  final days = daysAgo(t, now);
  if (days <= 0) return DateFormat.Hm(locale).format(t);
  if (days == 1) return l10n.dateGroupYesterday;
  if (days < 7) return DateFormat.EEEE(locale).format(t);
  if (t.year == now.year) return DateFormat.MMMd(locale).format(t);
  return DateFormat.yMd(locale).format(t);
}

/// The label between days inside a chat: Today, Yesterday, or the full date.
String chatDay(DateTime t, DateTime now, AppLocalizations l10n, String locale) {
  final days = daysAgo(t, now);
  if (days <= 0) return l10n.dateGroupToday;
  if (days == 1) return l10n.dateGroupYesterday;
  if (t.year == now.year) return DateFormat.MMMMEEEEd(locale).format(t);
  return DateFormat.yMMMMd(locale).format(t);
}

/// When an app's pause ends: the clock, with the day when that is not today.
String pauseEnd(DateTime until, String locale) => daysAgo(until, DateTime.now()) == 0
    ? DateFormat.Hm(locale).format(until)
    : DateFormat.E(locale).add_Hm().format(until);
