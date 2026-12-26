import 'dart:io';

import 'package:app/domain/cards/parcels.dart';
import 'package:app/domain/cards/spending.dart';
import 'package:app/domain/models/notification_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// Parcels and payments in messages as senders write them. The codes among the
/// same samples are read by MessageSamplesTest.kt.
void main() {
  final now = DateTime(2026, 12, 23, 18);
  final samples = File('test/fixtures/messages.tsv')
      .readAsLinesSync()
      .where((line) => !line.startsWith('#'))
      .map((line) => line.split('\t'))
      .toList();

  String found(String kind, String title, String text) {
    final said = [
      NotificationModel(
        id: 1,
        packageName: 'com.google.android.apps.messaging',
        title: title,
        content: text,
        timestamp: now.millisecondsSinceEpoch,
        isGroupSummary: false,
        isRead: false,
      ),
    ];
    if (kind == 'payment') {
      final payment = paymentsIn(said).firstOrNull;
      return payment == null ? '-' : '${payment.amount} ${payment.currency}';
    }
    final parcel = parcelsIn(said, now).firstOrNull;
    return parcel == null ? '-' : '${parcel.carrier} ${parcel.status?.name}';
  }

  for (final [kind, title, text, answer] in samples.where((s) => s.first != 'code')) {
    test('$title: $text', () => expect(found(kind, title, text), answer));
  }
}
