import 'package:flutter_test/flutter_test.dart';
import 'package:app/domain/models/notification_model.dart';
import 'package:app/domain/rules/rule.dart';

/// The same cases as RuleTest.kt: what the editor says a rule fits has to be
/// what the listener does with it.
void main() {
  NotificationModel at(int hour, int minute, {String pkg = 'com.shop', String text = 'Kargonuz yola çıktı', bool own = false}) =>
      NotificationModel(
        id: 1,
        packageName: pkg,
        title: 'Mağaza',
        content: text,
        timestamp: DateTime(2026, 12, 23, hour, minute).millisecondsSinceEpoch,
        isGroupSummary: false,
        isOwn: own,
      );

  Rule rule({Set<String> apps = const {}, List<String> words = const [], int? from, int? to}) =>
      Rule(id: '1', apps: apps, words: words, from: from, to: to, action: RuleAction.star);

  test('a word stands for all its forms, at the start of a word only', () {
    expect(rule(words: ['kargo']).matches(at(9, 0)), isTrue);
    expect(rule(words: ['KARGO']).matches(at(9, 0)), isTrue);
    expect(rule(words: ['kart']).matches(at(9, 0, text: 'Suyu akarta dökün')), isFalse);
    expect(rule(words: ['kurye', 'yola çık']).matches(at(9, 0)), isTrue);
  });

  test('app, word and time all have to fit', () {
    expect(rule(apps: {'com.shop'}, words: ['kargo']).matches(at(9, 0)), isTrue);
    expect(rule(apps: {'com.other'}, words: ['kargo']).matches(at(9, 0)), isFalse);
    expect(rule(apps: {'com.shop'}, words: ['fatura']).matches(at(9, 0)), isFalse);
  });

  test('a span of time can go over midnight', () {
    final night = rule(from: 23 * 60, to: 7 * 60);
    expect(night.matches(at(23, 0)), isTrue);
    expect(night.matches(at(6, 59)), isTrue);
    expect(night.matches(at(7, 0)), isFalse);
    expect(rule(from: 9 * 60, to: 18 * 60).matches(at(18, 0)), isFalse);
  });

  test('a rule about nothing fits nothing, and nothing fits what the owner wrote', () {
    expect(rule().matches(at(9, 0)), isFalse);
    expect(rule(words: [' ']).matches(at(9, 0)), isFalse);
    expect(rule(words: ['kargo']).matches(at(9, 0, own: true)), isFalse);
  });

  test('it can be saved once it says when, and what tag', () {
    expect(rule().isComplete, isFalse);
    expect(rule(words: ['kargo']).isComplete, isTrue);
    expect(rule(words: ['kargo']).copyWith(action: RuleAction.tag).isComplete, isFalse);
    expect(rule(words: ['kargo']).copyWith(action: RuleAction.tag, tag: 'kargo').isComplete, isTrue);
  });

  test('it comes back as it was stored, and what cannot be read is left out', () {
    const rules = [
      Rule(id: '1', name: 'Gece', on: false, from: 1380, to: 420, action: RuleAction.digest),
      Rule(id: '2', apps: {'com.shop'}, words: ['kargo'], action: RuleAction.tag, tag: 'kargo'),
    ];
    final back = Rule.decode(Rule.encode(rules));
    expect(Rule.encode(back), Rule.encode(rules));
    expect(back.first.isTimed, isTrue);
    expect(Rule.decode(null), isEmpty);
    expect(Rule.decode('nonsense'), isEmpty);
    expect(Rule.decode('[{"id":"1","action":"fly"},{"id":"2","action":"star"}]').single.id, '2');
  });
}
