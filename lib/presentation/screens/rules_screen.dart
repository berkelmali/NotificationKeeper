import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/repositories/tools_repository.dart';
import '../../domain/rules/rule.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/app_registry.dart';
import '../providers/notification_provider.dart';
import '../theme/app_tokens.dart';
import '../util/allow_notifications.dart';
import '../util/undo_message.dart';
import '../widgets/app_card.dart';
import '../widgets/app_icon_widget.dart';
import '../widgets/settings_tile.dart';

/// "08:30" for 510.
String minutesLabel(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

(IconData, String, String) _describe(RuleAction action, AppLocalizations l10n) => switch (action) {
      RuleAction.tag => (Icons.label_outline_rounded, l10n.ruleActionTag, l10n.ruleActionTagHelp),
      RuleAction.star => (Icons.star_outline_rounded, l10n.ruleActionStar, l10n.ruleActionStarHelp),
      RuleAction.alert => (Icons.notifications_active_outlined, l10n.ruleActionAlert, l10n.ruleActionAlertHelp),
      RuleAction.sweep => (Icons.cleaning_services_outlined, l10n.ruleActionSweep, l10n.ruleActionSweepHelp),
      RuleAction.digest => (Icons.inbox_rounded, l10n.ruleActionDigest, l10n.ruleActionDigestHelp),
      RuleAction.discard => (Icons.block_rounded, l10n.ruleActionDiscard, l10n.ruleActionDiscardHelp),
    };

/// The user's rules: each on or off, and templates to start from.
class RulesScreen extends StatefulWidget {
  const RulesScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RulesScreen()));

  @override
  State<RulesScreen> createState() => _RulesScreenState();
}

class _RulesScreenState extends State<RulesScreen> {
  static const _tools = ToolsRepository();
  List<Rule>? _rules;

  @override
  void initState() {
    super.initState();
    _tools.rules().then((rules) {
      if (mounted) setState(() => _rules = rules);
    });
  }

  void _save(List<Rule> rules, {Rule? changed}) {
    setState(() => _rules = rules);
    _tools.setRules(rules);
    if (changed != null && changed.on && changed.action == RuleAction.digest) allowNotifications(context);
  }

  Future<void> _edit(Rule rule) async {
    final rules = _rules ?? const [];
    final known = rules.any((r) => r.id == rule.id);
    final edited = await Navigator.of(context).push(
      MaterialPageRoute<Rule>(builder: (_) => RuleEditorScreen(rule: rule, isNew: !known)),
    );
    if (edited == null) return;
    _save(known ? [for (final r in rules) r.id == rule.id ? edited : r] : [...rules, edited], changed: edited);
  }

  void _delete(Rule rule) {
    final before = _rules!;
    final l10n = AppLocalizations.of(context)!;
    _save([...before]..remove(rule));
    showUndo(ScaffoldMessenger.of(context), l10n.ruleDeleted, () {
      if (mounted) _save(before);
    });
  }

  static String _newId() => DateTime.now().microsecondsSinceEpoch.toString();

  List<Rule> _templates(AppLocalizations l10n) => [
        Rule(
          id: _newId(),
          name: l10n.ruleTemplateCargo,
          words: l10n.ruleTemplateCargoWords.split(','),
          action: RuleAction.star,
          tag: l10n.ruleTemplateCargoTag,
        ),
        Rule(
          id: _newId(),
          name: l10n.ruleTemplateAds,
          words: l10n.ruleTemplateAdsWords.split(','),
          action: RuleAction.digest,
        ),
        Rule(
          id: _newId(),
          name: l10n.ruleTemplateMoney,
          words: l10n.ruleTemplateMoneyWords.split(','),
          action: RuleAction.tag,
          tag: l10n.ruleTemplateMoneyTag,
        ),
        Rule(id: _newId(), name: l10n.ruleTemplateNight, from: 23 * 60, to: 7 * 60, action: RuleAction.digest),
      ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    final rules = _rules;
    final templates = [
      if (rules != null)
        for (final t in _templates(l10n))
          if (rules.every((r) => r.name != t.name)) t,
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.rulesTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(Rule(id: _newId(), action: RuleAction.digest)),
        icon: const Icon(Icons.add_rounded),
        label: Text(l10n.ruleNew),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(Space.page, Space.sm, Space.page, 96 + MediaQuery.paddingOf(context).bottom),
        children: [
          Text(l10n.rulesIntro, style: context.text.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: Space.lg),
          if (rules != null && rules.isNotEmpty)
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: Space.xs),
              child: Column(
                children: [
                  for (final rule in rules)
                    Row(
                      children: [
                        Expanded(
                          child: ListTile(
                            leading: TileIcon(
                              _describe(rule.action, l10n).$1,
                              tone: rule.on ? TileTone.active : TileTone.neutral,
                            ),
                            title: Text(rule.name.isEmpty ? _describe(rule.action, l10n).$2 : rule.name),
                            subtitle: Text(_summary(rule, l10n), maxLines: 2, overflow: TextOverflow.ellipsis),
                            onTap: () => _edit(rule),
                          ),
                        ),
                        IconButton(
                          tooltip: '${l10n.ruleDelete}: ${rule.name}',
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () => _delete(rule),
                        ),
                        Semantics(
                          label: rule.name,
                          child: Switch(
                            value: rule.on,
                            onChanged: (on) =>
                                _save([for (final r in rules) r.id == rule.id ? r.copyWith(on: on) : r],
                                    changed: rule.copyWith(on: on)),
                          ),
                        ),
                        const SizedBox(width: Space.md),
                      ],
                    ),
                ],
              ),
            ),
          if (rules != null && rules.isEmpty) Text(l10n.rulesEmpty, style: context.text.bodyLarge),
          const SizedBox(height: Space.md),
          Wrap(
            spacing: Space.sm,
            children: [
              for (final t in templates)
                ActionChip(
                  avatar: Icon(_describe(t.action, l10n).$1),
                  label: Text(t.name),
                  onPressed: () => _edit(t),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _summary(Rule rule, AppLocalizations l10n) => [
        if (rule.apps.isNotEmpty) context.appLabels(rule.apps),
        if (rule.words.isNotEmpty) rule.words.map((w) => '“$w”').join(', '),
        if (rule.isTimed) '${minutesLabel(rule.from!)}–${minutesLabel(rule.to!)}',
        if (rule.name.isNotEmpty) _describe(rule.action, l10n).$2,
      ].join(' · ');
}

/// Writes one rule, and says how many notifications of the archive it fits
/// before it does anything.
class RuleEditorScreen extends StatefulWidget {
  final Rule rule;
  final bool isNew;

  const RuleEditorScreen({super.key, required this.rule, required this.isNew});

  @override
  State<RuleEditorScreen> createState() => _RuleEditorScreenState();
}

class _RuleEditorScreenState extends State<RuleEditorScreen> {
  late Rule _rule = widget.rule;
  late final _name = TextEditingController(text: _rule.name);
  late final _tag = TextEditingController(text: _rule.tag);
  final _word = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _tag.dispose();
    _word.dispose();
    super.dispose();
  }

  void _change(Rule rule) => setState(() => _rule = rule);

  void _addWord() {
    final word = _word.text.trim();
    _word.clear();
    if (word.isNotEmpty && !_rule.words.contains(word)) _change(_rule.copyWith(words: [..._rule.words, word]));
  }

  Rule get _result => _rule.copyWith(
        name: _name.text.trim(),
        tag: _tag.text.trim(),
        // A word that was typed and not added yet counts.
        words: [..._rule.words, if (_word.text.trim().isNotEmpty) _word.text.trim()],
      );

  Future<void> _pickApps() async {
    final l10n = AppLocalizations.of(context)!;
    final apps = context.read<NotificationProvider>().appsByActivity;
    final picked = {..._rule.apps};
    final done = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(l10n.ruleApps),
          contentPadding: const EdgeInsets.symmetric(vertical: Space.md),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final app in {..._rule.apps, ...apps})
                  CheckboxListTile(
                    secondary: AppIconWidget(packageName: app, size: 32),
                    title: Text(ctx.appLabel(app)),
                    value: picked.contains(app),
                    onChanged: (on) => setState(() => on == true ? picked.add(app) : picked.remove(app)),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancelAction)),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(MaterialLocalizations.of(ctx).okButtonLabel)),
          ],
        ),
      ),
    );
    if (done == true) _change(_rule.copyWith(apps: picked));
  }

  Future<void> _pickTime(bool start) async {
    final from = _rule.from ?? 23 * 60, to = _rule.to ?? 7 * 60;
    final minutes = start ? from : to;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    if (time == null) return;
    final picked = time.hour * 60 + time.minute;
    _change(_rule.copyWith(time: () => start ? (picked, to) : (from, picked)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    final result = _result;
    final fits = context.read<NotificationProvider>().allNotifications.where(result.matches).length;

    Widget label(String text) => Padding(
          padding: const EdgeInsets.only(top: Space.lg, bottom: Space.sm),
          child: Text(text, style: context.text.titleSmall),
        );

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isNew ? l10n.ruleNew : l10n.ruleEdit),
        actions: [
          TextButton(
            onPressed: result.isComplete ? () => Navigator.pop(context, result) : null,
            child: Text(l10n.ruleSave),
          ),
          const SizedBox(width: Space.sm),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          Space.page,
          Space.sm,
          Space.page,
          Space.xxl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          TextField(
            controller: _name,
            decoration: InputDecoration(labelText: l10n.ruleName),
            textCapitalization: TextCapitalization.sentences,
          ),
          SectionHeader(title: l10n.ruleWhen),
          label(l10n.ruleApps),
          Wrap(
            spacing: Space.sm,
            children: [
              for (final app in _rule.apps)
                InputChip(
                  avatar: AppIconWidget(packageName: app, size: 18),
                  label: Text(context.appLabel(app)),
                  onDeleted: () => _change(_rule.copyWith(apps: {..._rule.apps}..remove(app))),
                ),
              ActionChip(
                avatar: const Icon(Icons.add_rounded),
                label: Text(_rule.apps.isEmpty ? l10n.ruleAnyApp : l10n.ruleApps),
                onPressed: _pickApps,
              ),
            ],
          ),
          label(l10n.ruleWords),
          if (_rule.words.isNotEmpty)
            Wrap(
              spacing: Space.sm,
              children: [
                for (final word in _rule.words)
                  InputChip(
                    label: Text(word),
                    onDeleted: () => _change(_rule.copyWith(words: [..._rule.words]..remove(word))),
                  ),
              ],
            ),
          TextField(
            controller: _word,
            decoration: InputDecoration(
              hintText: l10n.ruleWordsHint,
              helperText: l10n.ruleWordsHelp,
              suffixIcon: IconButton(
                tooltip: l10n.ruleWordsHint,
                icon: const Icon(Icons.add_rounded),
                onPressed: _addWord,
              ),
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _addWord(),
          ),
          label(l10n.ruleTime),
          Wrap(
            spacing: Space.sm,
            children: [
              ChoiceChip(
                label: Text(l10n.ruleAnyTime),
                selected: !_rule.isTimed,
                onSelected: (_) => _change(_rule.copyWith(time: () => null)),
              ),
              if (_rule.isTimed) ...[
                ActionChip(label: Text(minutesLabel(_rule.from!)), onPressed: () => _pickTime(true)),
                ActionChip(label: Text(minutesLabel(_rule.to!)), onPressed: () => _pickTime(false)),
              ] else
                ActionChip(
                  avatar: const Icon(Icons.schedule_rounded),
                  label: Text(l10n.remindPick),
                  onPressed: () => _change(_rule.copyWith(time: () => (23 * 60, 7 * 60))),
                ),
            ],
          ),
          SectionHeader(title: l10n.ruleThen),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: Space.xs),
            child: RadioGroup<RuleAction>(
              groupValue: _rule.action,
              onChanged: (action) => _change(_rule.copyWith(action: action)),
              child: Column(
                children: [
                  for (final action in RuleAction.values)
                    RadioListTile<RuleAction>(
                      value: action,
                      title: Text(_describe(action, l10n).$2),
                      subtitle: Text(_describe(action, l10n).$3),
                    ),
                ],
              ),
            ),
          ),
          label(_rule.action == RuleAction.tag ? l10n.ruleTagNeeded : l10n.ruleTag),
          TextField(
            controller: _tag,
            decoration: const InputDecoration(prefixText: '#'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: Space.xl),
          Container(
            padding: const EdgeInsets.all(Space.lg),
            decoration: BoxDecoration(color: cs.secondaryContainer, borderRadius: BorderRadius.circular(Radii.md)),
            child: Text(
              !result.isAboutSomething
                  ? l10n.ruleNeedsMore
                  : !result.isComplete
                      ? l10n.ruleNeedsTag
                      : l10n.ruleFits(fits),
              style: context.text.bodyMedium?.copyWith(color: cs.onSecondaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}
