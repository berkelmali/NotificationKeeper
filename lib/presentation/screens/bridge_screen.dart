import 'dart:async';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart' show openAppSettings;
import 'package:provider/provider.dart';
import '../../data/repositories/bridge_repository.dart';
import '../../data/services/alert_permission.dart';
import '../../domain/models/bridge_state.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/notification_provider.dart';
import '../theme/app_tokens.dart';
import '../util/allow_notifications.dart';
import '../widgets/app_card.dart';
import '../widgets/bridge_art.dart';
import '../widgets/code_digits.dart';
import '../widgets/notification_card.dart';
import '../widgets/settings_tile.dart';
import 'bridge_apps_screen.dart';

/// Pairs this phone with another one, and says how that one is and what goes
/// there. The bridge itself runs without this screen.
class BridgeScreen extends StatefulWidget {
  const BridgeScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const BridgeScreen()));

  @override
  State<BridgeScreen> createState() => _BridgeScreenState();
}

class _BridgeScreenState extends State<BridgeScreen> {
  static const _bridge = BridgeRepository();

  /// While a pairing is under way, asking moves it on; after that it only keeps the screen fresh.
  static const _soon = Duration(seconds: 2);
  static const _later = Duration(seconds: 30);
  static const _retry = Duration(seconds: 10);

  late final AppLifecycleListener _lifecycle;
  Timer? _next;

  /// Null until known.
  bool? _available;
  BridgeState? _state;
  BridgeChoice _choice = const BridgeChoice();
  bool _choiceRead = false;
  Set<BridgePermission> _missing = const {};
  bool _alertsAllowed = true;
  bool _offline = false;
  bool _busy = false;
  bool _testing = false;
  BridgeTest? _tested;

  /// The phones were paired while this screen was open: shown once, not on every visit.
  bool _justPaired = false;

  /// An answer that a later question has overtaken is not shown.
  int _asked = 0;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _resume, onHide: () => _next?.cancel());
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    BridgeArt.prepare(context);
  }

  @override
  void dispose() {
    _next?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final available = await _bridge.isAvailable();
    if (!mounted) return;
    setState(() => _available = available);
    if (!available) return;
    try {
      final choice = await _bridge.choice();
      if (!mounted) return;
      setState(() => _choice = choice);
      _choiceRead = true;
    } on BridgeException {
      if (!mounted) return;
      // Not shown with a guess: a tap would save that over what was chosen.
      setState(() => _offline = true);
      _ask(_retry, _load);
      return;
    }
    // Neither has to wait for the other.
    await Future.wait([_readPermissions(), _refresh()]);
  }

  Future<void> _resume() async {
    if (_available != true) return;
    if (!_choiceRead) return _load();
    await Future.wait([
      // Android's question may just have been answered.
      _readPermissions(),
      // Why it failed stays to be read; asked again it would say "not paired".
      if (_state?.stage != BridgeStage.failed) _refresh(),
    ]);
  }

  Future<void> _readPermissions() async {
    final missing = await _bridge.missingPermissions();
    final alerts = await const AlertPermissionService().status();
    if (!mounted) return;
    setState(() {
      _missing = missing;
      _alertsAllowed = alerts == AlertPermission.granted;
    });
  }

  Future<void> _refresh() async {
    if (_busy) return;
    await _take(_bridge.state);
  }

  /// Something the owner asked for: shown as such, and said when it fails.
  Future<bool> _do(Future<BridgeState> Function() step) async {
    if (_busy) return false;
    setState(() => _busy = true);
    final done = await _take(step, aloud: true);
    if (mounted) setState(() => _busy = false);
    return done;
  }

  Future<bool> _take(Future<BridgeState> Function() step, {bool aloud = false}) async {
    _next?.cancel();
    final asked = ++_asked;
    try {
      final state = await step();
      if (!mounted || asked != _asked) return false;
      final paired = state.stage == BridgeStage.paired;
      final arrived = paired && (_state?.stage.isUnderWay ?? false);
      if (arrived) unawaited(HapticFeedback.mediumImpact());
      setState(() {
        _state = state;
        _offline = false;
        _justPaired = paired && (_justPaired || arrived);
      });
      if (state.stage.isUnderWay) {
        _ask(_soon);
      } else if (state.stage == BridgeStage.paired) {
        _ask(_later);
      }
      return true;
    } on BridgeException catch (e) {
      if (!mounted || asked != _asked) return false;
      setState(() => _offline = e.isOffline);
      _ask((_state?.stage.isUnderWay ?? false) ? _soon : _retry);
      if (aloud) {
        final l10n = AppLocalizations.of(context)!;
        _say(e.isOffline ? l10n.bridgeOffline : l10n.bridgeFailed);
      }
      return false;
    }
  }

  void _ask(Duration after, [Future<void> Function()? step]) {
    _next?.cancel();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle == AppLifecycleState.hidden || lifecycle == AppLifecycleState.paused) return;
    _next = Timer(after, step ?? _refresh);
  }

  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _start(BridgePhone self, Future<BridgeState> Function() step) => _do(() async {
        await _bridge.describe(self.name, sends: self.sends, receives: self.receives);
        return step();
      });

  Future<void> _choose(BridgeChoice choice) async {
    final before = _choice;
    setState(() => _choice = choice);
    try {
      await _bridge.choose(choice);
    } on BridgeException {
      if (!mounted) return;
      setState(() => _choice = before);
      _say(AppLocalizations.of(context)!.bridgeFailed);
    }
  }

  /// Takes as long as the other phone does. Meanwhile the screen is there for everything else.
  Future<void> _test() async {
    setState(() {
      _testing = true;
      _tested = null;
    });
    BridgeTest? outcome;
    try {
      outcome = await _bridge.test();
    } on BridgeException {
      if (mounted) _say(AppLocalizations.of(context)!.bridgeFailed);
    }
    if (!mounted) return;
    setState(() {
      _testing = false;
      _tested = outcome;
    });
    if (outcome == BridgeTest.ended) {
      _say(AppLocalizations.of(context)!.bridgeEnded);
      await _refresh();
    }
  }

  Future<void> _editSelf(BridgePhone self) async {
    final changed = await showDialog<BridgePhone>(context: context, builder: (_) => _SelfDialog(self: self));
    if (changed == null) return;
    await _do(() => _bridge.describe(changed.name, sends: changed.sends, receives: changed.receives));
  }

  Future<void> _unpair() async {
    final l10n = AppLocalizations.of(context)!;
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.bridgeUnpairQuestion),
        content: Text(l10n.bridgeUnpairBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancelAction)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: ctx.colors.error),
            child: Text(l10n.bridgeUnpair),
          ),
        ],
      ),
    );
    if (sure == true) await _do(_bridge.leave);
  }

  BridgeLight? get _light => switch (_state?.stage) {
        BridgeStage.waiting => BridgeLight.calling,
        BridgeStage.connecting => BridgeLight.finding,
        BridgeStage.comparing => BridgeLight.comparing,
        BridgeStage.confirmed => BridgeLight.confirmed,
        BridgeStage.paired when _justPaired => BridgeLight.joined,
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = _state;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant, height: 1.5);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.bridgeTitle),
        bottom: _busy
            ? const PreferredSize(preferredSize: Size.fromHeight(4), child: LinearProgressIndicator())
            : null,
      ),
      body: _available == null || _available! && state == null && !_offline
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding:
                  EdgeInsets.fromLTRB(Space.page, Space.sm, Space.page, Space.xl + MediaQuery.paddingOf(context).bottom),
              children: [
                if (_offline) ...[
                  _Note(icon: Icons.cloud_off_rounded, text: l10n.bridgeOffline),
                  const SizedBox(height: Space.md),
                ],
                if (_light case final light?)
                  Padding(
                    // Goes on where it was when a note comes above it.
                    key: const ValueKey('art'),
                    padding: const EdgeInsets.only(bottom: Space.lg),
                    child: Center(
                      // Smaller where the code needs the height.
                      child: BridgeArt(light: light, width: MediaQuery.sizeOf(context).height < 700 ? 180 : 280),
                    ),
                  ),
                ...switch (state?.stage) {
                  null => [
                      Text(l10n.bridgeIntro, style: context.text.bodyLarge),
                      if (!_available!) ...[
                        const SizedBox(height: Space.lg),
                        _Note(icon: Icons.power_off_rounded, text: l10n.bridgeNotSetUp),
                      ],
                    ],
                  BridgeStage.unpaired => _unpaired(l10n, state!),
                  BridgeStage.waiting => _waiting(l10n, state!),
                  BridgeStage.connecting => _connecting(l10n),
                  BridgeStage.comparing || BridgeStage.confirmed => _comparing(l10n, state!),
                  BridgeStage.paired => _paired(l10n, state!),
                  BridgeStage.failed => _failed(l10n, state!),
                },
                const SizedBox(height: Space.lg),
                Text(l10n.bridgePrivacy, style: muted),
              ],
            ),
    );
  }

  List<Widget> _unpaired(AppLocalizations l10n, BridgeState state) => [
        Text(l10n.bridgeIntro, style: context.text.bodyLarge),
        const SizedBox(height: Space.lg),
        _PairForm(
          self: state.self,
          busy: _busy,
          onOffer: (self) => _start(self, _bridge.offer),
          onJoin: (self, code) => _start(self, () => _bridge.join(code)),
        ),
      ];

  Widget _cancel(AppLocalizations l10n) => Center(
        child: TextButton(onPressed: _busy ? null : () => _do(_bridge.leave), child: Text(l10n.cancelAction)),
      );

  List<Widget> _connecting(AppLocalizations l10n) => [
        AppCard(
          child: Semantics(
            liveRegion: true,
            child: Text(l10n.bridgeConnecting, style: context.text.titleMedium, textAlign: TextAlign.center),
          ),
        ),
        const SizedBox(height: Space.md),
        _cancel(l10n),
      ];

  List<Widget> _waiting(AppLocalizations l10n, BridgeState state) => [
        AppCard(
          key: const ValueKey('code'),
          child: Column(
            children: [
              Text(l10n.bridgeCodeTitle, style: context.text.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: Space.md),
              if (state.code case final code?) CodeDigits(code, key: ValueKey(code)),
              const SizedBox(height: Space.lg),
              if (state.until case final until?) _TimeLeft(until: until),
            ],
          ),
        ),
        const SizedBox(height: Space.md),
        _cancel(l10n),
      ];

  List<Widget> _comparing(AppLocalizations l10n, BridgeState state) {
    final confirmed = state.stage == BridgeStage.confirmed;
    return [
      AppCard(
        key: const ValueKey('number'),
        child: Column(
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                confirmed ? l10n.bridgeConfirmed : l10n.bridgeCompareTitle,
                style: context.text.titleMedium,
                textAlign: TextAlign.center,
              ),
            ),
            if (state.number case final number?) ...[
              const SizedBox(height: Space.md),
              CodeDigits(number, key: ValueKey(number)),
            ],
            if (!confirmed) ...[
              const SizedBox(height: Space.md),
              Text(
                l10n.bridgeCompareBody,
                style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: Space.lg),
      if (confirmed)
        _cancel(l10n)
      else ...[
        FilledButton.icon(
          onPressed: _busy ? null : () => _do(_bridge.confirm),
          icon: const Icon(Icons.check_rounded),
          label: Text(l10n.bridgeSame),
        ),
        const SizedBox(height: Space.sm),
        OutlinedButton(onPressed: _busy ? null : () => _do(_bridge.leave), child: Text(l10n.bridgeDifferent)),
      ],
    ];
  }

  List<Widget> _failed(AppLocalizations l10n, BridgeState state) => [
        _Note(
          icon: Icons.link_off_rounded,
          text: switch (state.failure) {
            BridgeFailure.wrongCode => l10n.bridgeWrongCode,
            BridgeFailure.tooMany => l10n.bridgeTooMany,
            BridgeFailure.expired => l10n.bridgeExpired,
            BridgeFailure.tampered => l10n.bridgeTampered,
            _ => l10n.bridgeEnded,
          },
        ),
        const SizedBox(height: Space.lg),
        FilledButton(onPressed: _busy ? null : () => _do(_bridge.state), child: Text(l10n.bridgeStartAgain)),
      ];

  List<Widget> _paired(AppLocalizations l10n, BridgeState state) {
    final cs = context.colors;
    final self = state.self;
    final peer = state.peer;
    final now = DateTime.now();
    // Only of one that sends: an iPhone tells nothing until something comes for it.
    final silent = (peer?.sends ?? true) && state.isSilent(now);
    final low = peer?.isRunningOut ?? false;
    final seen = state.seen;
    final battery = peer?.battery;
    final locale = Localizations.localeOf(context).toString();
    final archive = context.watch<NotificationProvider>();
    final picked = archive.hiddenShown ? _choice.apps : _choice.apps.difference(archive.hiddenApps);

    final needed = [
      if (self.sends && _choice.sms && _missing.contains(BridgePermission.sms))
        (Icons.sms_outlined, l10n.bridgeSms, l10n.bridgeSmsPermission, BridgePermission.sms),
      if (self.sends && _choice.calls && _missing.contains(BridgePermission.calls))
        (Icons.call_outlined, l10n.bridgeCalls, l10n.bridgeCallsPermission, BridgePermission.calls),
      if (self.sends && (_choice.sms || _choice.calls) && _missing.contains(BridgePermission.contacts))
        (Icons.contacts_outlined, l10n.bridgeContacts, l10n.bridgeContactsPermission, BridgePermission.contacts),
      if (_missing.contains(BridgePermission.battery))
        (Icons.battery_saver_rounded, l10n.bridgeBatteryPermission, l10n.bridgeBatteryPermissionNote, BridgePermission.battery),
    ];
    final alerts = self.receives && !_alertsAllowed;

    return [
      AppCard(
        padding: const EdgeInsets.symmetric(vertical: Space.sm),
        child: ListTile(
          leading: TileIcon(
            low ? Icons.battery_alert_rounded : Icons.phonelink_rounded,
            tone: low
                ? TileTone.danger
                : silent
                    ? TileTone.warning
                    : TileTone.active,
          ),
          title: Text(l10n.bridgePairedWith(_nameOf(peer, l10n))),
          subtitle: Text.rich(
            TextSpan(children: [
              if (battery != null)
                TextSpan(
                  text: '${peer!.charging ? l10n.bridgeBatteryCharging(battery) : l10n.bridgeBattery(battery)}\n',
                  style: low ? TextStyle(color: cs.error, fontWeight: FontWeight.w700) : null,
                ),
              TextSpan(
                text: seen == null
                    ? l10n.bridgeSeenNever
                    : l10n.bridgeSeen(NotificationCard.relativeTime(l10n, locale, seen, now)),
              ),
              if (silent)
                TextSpan(text: '\n${l10n.bridgeSilent}', style: TextStyle(color: context.tokens.recalled)),
            ]),
          ),
        ),
      ),
      if (state.isIdle) ...[
        const SizedBox(height: Space.md),
        _Note(icon: Icons.sync_problem_rounded, text: l10n.bridgeIdle),
      ],
      if (self.sends && (peer?.receives ?? true)) ...[
        const SizedBox(height: Space.md),
        FilledButton.tonalIcon(
          onPressed: _testing || _busy ? null : _test,
          icon: _testing
              ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.send_rounded),
          label: Text(_testing ? l10n.bridgeTesting : l10n.bridgeTest),
        ),
        const SizedBox(height: Space.sm),
        Semantics(
          liveRegion: true,
          child: Text(
            switch (_tested) {
              BridgeTest.arrived => l10n.bridgeTestArrived,
              BridgeTest.sent => l10n.bridgeTestSent,
              BridgeTest.offline => l10n.bridgeTestOffline,
              BridgeTest.ended || null => l10n.bridgeTestNote,
            },
            style: context.text.bodySmall?.copyWith(color: cs.onSurfaceVariant, height: 1.5),
            textAlign: TextAlign.center,
          ),
        ),
      ],
      if (needed.isNotEmpty || alerts) ...[
        SectionHeader(title: l10n.bridgePermissions),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: Space.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (icon, title, why, permission) in needed)
                _PermissionRow(
                  icon: icon,
                  title: title,
                  why: why,
                  onAllow: () => _bridge.ask(permission),
                ),
              if (alerts)
                _PermissionRow(
                  icon: Icons.notifications_off_outlined,
                  title: l10n.bridgeAlertsPermission,
                  why: l10n.bridgeAlertsPermissionNote,
                  onAllow: () async {
                    await allowNotifications(context);
                    await _readPermissions();
                  },
                ),
              if (needed.any((n) => n.$4 == BridgePermission.sms || n.$4 == BridgePermission.calls))
                Padding(
                  padding: const EdgeInsets.fromLTRB(Space.lg, Space.sm, Space.lg, 0),
                  child: Text(
                    l10n.bridgeRestricted,
                    style: context.text.bodySmall?.copyWith(color: cs.onSurfaceVariant, height: 1.5),
                  ),
                ),
              if (needed.any((n) => n.$4 != BridgePermission.battery))
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.sm),
                  child: TextButton(onPressed: openAppSettings, child: Text(l10n.appSettingsAction)),
                ),
            ],
          ),
        ),
      ],
      if (self.sends) ...[
        SectionHeader(title: l10n.bridgeWhatGoes),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: Space.xs),
          child: Column(
            children: [
              SwitchListTile(
                secondary: TileIcon(Icons.sms_outlined, tone: _choice.sms ? TileTone.active : TileTone.neutral),
                title: Text(l10n.bridgeSms),
                subtitle: Text(l10n.bridgeSmsNote),
                value: _choice.sms,
                onChanged: (on) => _choose(_choice.copyWith(sms: on)),
              ),
              if (_choice.sms)
                SwitchListTile(
                  secondary: TileIcon(Icons.key_rounded, tone: _choice.codesOnly ? TileTone.active : TileTone.neutral),
                  title: Text(l10n.bridgeCodesOnly),
                  value: _choice.codesOnly,
                  onChanged: (on) => _choose(_choice.copyWith(codesOnly: on)),
                ),
              SwitchListTile(
                secondary: TileIcon(Icons.call_outlined, tone: _choice.calls ? TileTone.active : TileTone.neutral),
                title: Text(l10n.bridgeCalls),
                subtitle: Text(l10n.bridgeCallsNote),
                value: _choice.calls,
                onChanged: (on) => _choose(_choice.copyWith(calls: on)),
              ),
              SettingsTile(
                icon: Icons.apps_rounded,
                title: l10n.bridgeApps,
                subtitle: switch ((_choice.onlyListed, picked.length)) {
                  (true, 0) => l10n.bridgeAppsNone,
                  (true, final count) => l10n.bridgeAppsCount(count),
                  (false, 0) => l10n.bridgeAppsAll,
                  (false, final count) => l10n.bridgeAppsAllBut(count),
                },
                onTap: () => BridgeAppsScreen.open(context, _choice, _choose),
              ),
            ],
          ),
        ),
      ],
      SectionHeader(title: l10n.bridgeThisPhone),
      AppCard(
        padding: const EdgeInsets.symmetric(vertical: Space.xs),
        child: SettingsTile(
          icon: Icons.smartphone_rounded,
          title: self.name.isEmpty ? l10n.bridgeEditSelf : self.name,
          subtitle: _roleNote(l10n, self),
          onTap: () => _editSelf(self),
        ),
      ),
      const SizedBox(height: Space.lg),
      OutlinedButton.icon(
        onPressed: _busy ? null : _unpair,
        style: OutlinedButton.styleFrom(foregroundColor: cs.error),
        icon: const Icon(Icons.link_off_rounded),
        label: Text(l10n.bridgeUnpair),
      ),
    ];
  }

  static String _nameOf(BridgePhone? phone, AppLocalizations l10n) =>
      phone == null || phone.name.isEmpty ? l10n.bridgeOtherPhone : phone.name;
}

String _roleNote(AppLocalizations l10n, BridgePhone phone) => phone.sends && phone.receives
    ? l10n.bridgeRoleBothNote
    : phone.sends
        ? l10n.bridgeRoleSendsNote
        : l10n.bridgeRoleReceivesNote;

/// What this phone is called and does, before it is paired and after.
class _SelfFields extends StatelessWidget {
  final TextEditingController name;
  final BridgePhone role;
  final bool enabled;
  final ValueChanged<BridgePhone> onRole;

  const _SelfFields({required this.name, required this.role, required this.onRole, this.enabled = true});

  /// As the other phone keeps it (see PhoneStatus.kt).
  static const nameLength = 40;

  static const sends = BridgePhone(receives: false);
  static const receives = BridgePhone(sends: false);
  static const both = BridgePhone();

  static BridgePhone roleOf(BridgePhone phone) => phone.sends && phone.receives
      ? both
      : phone.sends
          ? sends
          : receives;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: name,
          enabled: enabled,
          inputFormatters: [LengthLimitingTextInputFormatter(nameLength)],
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: l10n.bridgeNameLabel,
            hintText: l10n.bridgeNameHint,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: Space.md),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<BridgePhone>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: sends, label: Text(l10n.bridgeRoleSends)),
              ButtonSegment(value: receives, label: Text(l10n.bridgeRoleReceives)),
              ButtonSegment(value: both, label: Text(l10n.bridgeRoleBoth)),
            ],
            selected: {role},
            onSelectionChanged: enabled ? (roles) => onRole(roles.first) : null,
          ),
        ),
        const SizedBox(height: Space.sm),
        Text(_roleNote(l10n, role), style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
      ],
    );
  }
}

class _SelfDialog extends StatefulWidget {
  final BridgePhone self;

  const _SelfDialog({required this.self});

  @override
  State<_SelfDialog> createState() => _SelfDialogState();
}

class _SelfDialogState extends State<_SelfDialog> {
  late final _name = TextEditingController(text: widget.self.name);
  late BridgePhone _role = _SelfFields.roleOf(widget.self);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.bridgeThisPhone),
      scrollable: true,
      content: _SelfFields(name: _name, role: _role, onRole: (role) => setState(() => _role = role)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancelAction)),
        TextButton(
          onPressed: () => Navigator.pop(
            context,
            BridgePhone(name: _name.text.trim(), sends: _role.sends, receives: _role.receives),
          ),
          child: Text(l10n.bridgeSave),
        ),
      ],
    );
  }
}

/// Who this phone is, and the two ways to begin.
class _PairForm extends StatefulWidget {
  final BridgePhone self;
  final bool busy;
  final ValueChanged<BridgePhone> onOffer;
  final void Function(BridgePhone self, String code) onJoin;

  const _PairForm({required this.self, required this.busy, required this.onOffer, required this.onJoin});

  @override
  State<_PairForm> createState() => _PairFormState();
}

class _PairFormState extends State<_PairForm> {
  late final _name = TextEditingController(text: widget.self.name);
  final _code = TextEditingController();
  late BridgePhone _role = _SelfFields.roleOf(widget.self);

  /// The other phone shows the code; it is entered here.
  bool _entering = false;
  bool _incomplete = false;

  @override
  void initState() {
    super.initState();
    if (widget.self.name.isEmpty) _suggestName();
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _suggestName() async {
    try {
      final model = (await DeviceInfoPlugin().androidInfo).model;
      if (mounted && _name.text.isEmpty) _name.text = model;
    } catch (_) {
      // Its owner names it, or it goes without one.
    }
  }

  BridgePhone get _self => BridgePhone(name: _name.text.trim(), sends: _role.sends, receives: _role.receives);

  void _join() {
    final complete = _code.text.length == 6;
    setState(() => _incomplete = !complete);
    if (complete) widget.onJoin(_self, _code.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final busy = widget.busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SelfFields(name: _name, role: _role, enabled: !busy, onRole: (role) => setState(() => _role = role)),
        const SizedBox(height: Space.xl),
        if (_entering) ...[
          TextField(
            controller: _code,
            enabled: !busy,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _join(),
            style: context.text.headlineSmall?.copyWith(
              letterSpacing: 6,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              labelText: l10n.bridgeCodeField,
              errorText: _incomplete ? l10n.bridgeCodeIncomplete : null,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: Space.md),
          FilledButton(onPressed: busy ? null : _join, child: Text(l10n.bridgeConnect)),
          const SizedBox(height: Space.xs),
          TextButton(onPressed: busy ? null : () => setState(() => _entering = false), child: Text(l10n.cancelAction)),
        ] else ...[
          FilledButton.icon(
            onPressed: busy ? null : () => widget.onOffer(_self),
            icon: const Icon(Icons.pin_outlined),
            label: Text(l10n.bridgeShowCode),
          ),
          const SizedBox(height: Space.sm),
          OutlinedButton.icon(
            onPressed: busy ? null : () => setState(() => _entering = true),
            icon: const Icon(Icons.keyboard_alt_outlined),
            label: Text(l10n.bridgeEnterCode),
          ),
        ],
        const SizedBox(height: Space.md),
        Text(l10n.bridgePairNote, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
      ],
    );
  }
}

class _TimeLeft extends StatefulWidget {
  final DateTime until;

  const _TimeLeft({required this.until});

  @override
  State<_TimeLeft> createState() => _TimeLeftState();
}

class _TimeLeftState extends State<_TimeLeft> {
  /// How long a code lasts, in seconds.
  static const _whole = 300;

  late final Timer _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _tick;
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The server's clock set the time; a phone that is behind shows no more than it can be.
    final left = widget.until.difference(DateTime.now()).inSeconds.clamp(0, _whole);
    final short = left <= 60;
    return Column(
      children: [
        // The text says the same, and better.
        ExcludeSemantics(
          child: LinearProgressIndicator(
            value: left / _whole,
            color: short ? context.tokens.recalled : context.colors.primary,
            backgroundColor: context.colors.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(Radii.sm),
          ),
        ),
        const SizedBox(height: Space.md),
        Text(
          AppLocalizations.of(context)!.bridgeCodeLeft('${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}'),
          style: context.text.bodyMedium?.copyWith(
            color: short ? context.tokens.recalled : context.colors.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Something that is not as it should be, and stays so until it is seen to.
class _Note extends StatelessWidget {
  final IconData icon;
  final String text;

  const _Note({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Semantics(
      liveRegion: true,
      child: AppCard(
        color: tokens.recalledContainer,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: tokens.onRecalledContainer),
            const SizedBox(width: Space.md),
            Expanded(
              child: Text(text, style: context.text.bodyMedium?.copyWith(color: tokens.onRecalledContainer)),
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String why;
  final VoidCallback onAllow;

  const _PermissionRow({required this.icon, required this.title, required this.why, required this.onAllow});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListTile(
      leading: TileIcon(icon, tone: TileTone.warning),
      title: Text(title),
      subtitle: Text(why),
      trailing: TextButton(
        onPressed: onAllow,
        // "Allow" alone does not say what, when it is read out.
        child: Text(l10n.alertsAllowAction, semanticsLabel: '$title: ${l10n.alertsAllowAction}'),
      ),
    );
  }
}
