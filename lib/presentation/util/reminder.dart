import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../l10n/generated/app_localizations.dart';
import '../theme/app_tokens.dart';

/// "20:00" today, "24 Dec 09:00" on another day.
String reminderLabel(DateTime at, String locale, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final sameDay = at.year == today.year && at.month == today.month && at.day == today.day;
  return (sameDay ? DateFormat.Hm(locale) : DateFormat.MMMd(locale).add_Hm()).format(at);
}

/// The usual moments to be reminded at. "Tonight" only while it is still ahead.
List<(String, DateTime)> reminderChoices(AppLocalizations l10n, DateTime now) {
  final tonight = DateTime(now.year, now.month, now.day, 20);
  return [
    (l10n.remindHalfHour, now.add(const Duration(minutes: 30))),
    (l10n.remindTwoHours, now.add(const Duration(hours: 2))),
    if (tonight.difference(now) > const Duration(minutes: 30)) (l10n.remindTonight, tonight),
    (l10n.remindTomorrow, DateTime(now.year, now.month, now.day + 1, 9)),
  ];
}

/// Asks when to remind. Null when the user thinks better of it.
Future<DateTime?> pickReminder(BuildContext context) {
  final l10n = AppLocalizations.of(context)!;
  final now = DateTime.now();
  return showDialog<DateTime>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(l10n.remindMeAction),
      children: [
        for (final (label, at) in reminderChoices(l10n, now))
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: Space.xl),
            leading: const Icon(Icons.alarm_rounded),
            title: Text(label),
            onTap: () => Navigator.pop(ctx, at),
          ),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: Space.xl),
          leading: const Icon(Icons.edit_calendar_rounded),
          title: Text(l10n.remindPick),
          onTap: () async {
            final navigator = Navigator.of(ctx);
            final day = await showDatePicker(
              context: ctx,
              initialDate: now,
              firstDate: now,
              lastDate: DateTime(now.year + 1, now.month, now.day),
            );
            if (day == null || !ctx.mounted) return;
            final time = await showTimePicker(context: ctx, initialTime: TimeOfDay.fromDateTime(now));
            if (time == null) return;
            navigator.pop(DateTime(day.year, day.month, day.day, time.hour, time.minute));
          },
        ),
      ],
    ),
  );
}
