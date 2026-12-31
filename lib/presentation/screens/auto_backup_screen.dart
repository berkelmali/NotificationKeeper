import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../data/repositories/tools_repository.dart';
import '../../l10n/generated/app_localizations.dart';
import '../theme/app_tokens.dart';
import '../widgets/app_card.dart';
import '../widgets/settings_tile.dart';

/// A backup every so often, into a folder the user picks, without the app
/// being open.
class AutoBackupScreen extends StatefulWidget {
  const AutoBackupScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AutoBackupScreen()));

  /// Short enough to be typed on a new phone, long enough not to be guessed.
  static const minPassword = 8;

  @override
  State<AutoBackupScreen> createState() => _AutoBackupScreenState();
}

class _AutoBackupScreenState extends State<AutoBackupScreen> {
  final _tools = const ToolsRepository();
  final _password = TextEditingController();
  final _again = TextEditingController();
  AutoBackup? _state;
  int _days = 7;
  bool _files = false;

  /// The form is open: it is off, or the folder or the password is to change.
  bool _setUp = false;
  bool _busy = false;
  bool _hide = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final state = await _tools.autoBackup();
    if (!mounted) return;
    setState(() {
      _state = state;
      _days = state.days;
      _files = state.files;
    });
  }

  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<T> _while<T>(Future<T> work) async {
    setState(() => _busy = true);
    try {
      return await work;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _start() async {
    final l10n = AppLocalizations.of(context)!;
    // As it is read when restoring: a space at the end is seldom meant.
    final password = _password.text.trim();
    final problem = password.length < AutoBackupScreen.minPassword
        ? l10n.autoBackupPasswordShort(AutoBackupScreen.minPassword)
        : password != _again.text.trim()
            ? l10n.autoBackupPasswordDiffers
            : null;
    setState(() => _error = problem);
    if (problem != null) return;
    final written = await _while(_tools.startAutoBackup(password, _days));
    if (!mounted || written == null) return; // No folder picked: the form stays.
    if (written) {
      _password.clear();
      _again.clear();
      setState(() => _setUp = false);
    }
    _say(written ? l10n.autoBackupDone : l10n.autoBackupFolderFailed);
    await _load();
  }

  Future<void> _now() async {
    final l10n = AppLocalizations.of(context)!;
    final written = await _while(_tools.backUpNow());
    if (!mounted) return;
    _say(written ? l10n.autoBackupDone : l10n.autoBackupFolderFailed);
    await _load();
  }

  Future<void> _stop() async {
    final l10n = AppLocalizations.of(context)!;
    await _tools.stopAutoBackup();
    if (!mounted) return;
    _say(l10n.autoBackupStopped);
    await _load();
  }

  Future<void> _setFiles(bool on) async {
    setState(() => _files = on);
    await _tools.setAutoBackupFiles(on);
  }

  Future<void> _setDays(int days) async {
    setState(() => _days = days);
    if (_state?.on ?? false) await _tools.setAutoBackupDays(days);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = _state;
    final cs = context.colors;
    final locale = Localizations.localeOf(context).toString();
    final muted = context.text.bodySmall?.copyWith(color: cs.onSurfaceVariant, height: 1.5);

    final interval = SizedBox(
      width: double.infinity,
      child: SegmentedButton<int>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(value: 1, label: Text(l10n.autoBackupDaily)),
          ButtonSegment(value: 7, label: Text(l10n.autoBackupWeekly)),
          ButtonSegment(value: 30, label: Text(l10n.autoBackupMonthly)),
        ],
        selected: {_days},
        onSelectionChanged: _busy ? null : (days) => _setDays(days.first),
      ),
    );

    final files = SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(l10n.backupFilesTitle),
      subtitle: Text(l10n.autoBackupFilesNote, style: muted),
      value: _files,
      onChanged: _busy ? null : _setFiles,
    );

    Widget field(TextEditingController controller, String label, {String? error, VoidCallback? onSubmitted}) => TextField(
          controller: controller,
          obscureText: _hide,
          enableSuggestions: false,
          autocorrect: false,
          enabled: !_busy,
          onSubmitted: onSubmitted == null ? null : (_) => onSubmitted(),
          textInputAction: onSubmitted == null ? TextInputAction.next : TextInputAction.done,
          decoration: InputDecoration(
            labelText: label,
            errorText: error,
            errorMaxLines: 3,
            border: const OutlineInputBorder(),
            suffixIcon: onSubmitted != null
                ? null
                : IconButton(
                    tooltip: _hide ? l10n.showPassword : l10n.hidePassword,
                    icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
          ),
        );

    final List<Widget> body;
    if (state == null) {
      body = const [];
    } else if (state.on && !_setUp) {
      final last = state.last;
      body = [
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: Space.xs),
          child: Column(
            children: [
              ListTile(
                leading: TileIcon(
                  state.failed ? Icons.sync_problem_rounded : Icons.cloud_done_outlined,
                  tone: state.failed ? TileTone.danger : TileTone.active,
                ),
                title: Text(state.failed ? l10n.autoBackupFailed : l10n.autoBackupOn),
                subtitle: Text([
                  if (last != null)
                    l10n.autoBackupLast(DateFormat.yMMMd(locale).add_Hm().format(last), _size(locale, state.size)),
                  if (state.folder case final folder?) l10n.autoBackupFolder(folder),
                ].join('\n')),
              ),
              SettingsTile(
                icon: Icons.backup_outlined,
                title: l10n.backupNowTitle,
                subtitle: l10n.autoBackupNowSubtitle,
                onTap: _busy ? () {} : _now,
              ),
              SettingsTile(
                icon: Icons.drive_folder_upload_outlined,
                title: l10n.autoBackupChange,
                subtitle: l10n.autoBackupChangeSubtitle,
                onTap: () => setState(() => _setUp = true),
              ),
            ],
          ),
        ),
        const SizedBox(height: Space.lg),
        interval,
        const SizedBox(height: Space.sm),
        files,
        const SizedBox(height: Space.lg),
        OutlinedButton(onPressed: _busy ? null : _stop, child: Text(l10n.autoBackupStop)),
      ];
    } else {
      body = [
        field(_password, l10n.autoBackupPassword, error: _error),
        const SizedBox(height: Space.md),
        field(_again, l10n.autoBackupPasswordAgain, onSubmitted: _start),
        const SizedBox(height: Space.sm),
        Text(l10n.autoBackupPasswordNote, style: context.text.bodyMedium?.copyWith(color: cs.error)),
        const SizedBox(height: Space.lg),
        interval,
        const SizedBox(height: Space.sm),
        files,
        const SizedBox(height: Space.lg),
        FilledButton.icon(
          onPressed: _busy ? null : _start,
          icon: const Icon(Icons.folder_open_rounded),
          label: Text(l10n.autoBackupStart),
        ),
        if (state.on) TextButton(onPressed: () => setState(() => _setUp = false), child: Text(l10n.cancelAction)),
      ];
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.autoBackupTitle),
        bottom: _busy
            ? const PreferredSize(preferredSize: Size.fromHeight(4), child: LinearProgressIndicator())
            : null,
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(Space.page, Space.sm, Space.page, Space.xl + MediaQuery.paddingOf(context).bottom),
        children: [
          Text(l10n.autoBackupIntro, style: context.text.bodyLarge),
          const SizedBox(height: Space.lg),
          ...body,
          const SizedBox(height: Space.lg),
          Text(l10n.autoBackupNote, style: muted),
        ],
      ),
    );
  }

  static String _size(String locale, int bytes) => bytes < 1024 * 1024
      ? '${NumberFormat('0', locale).format((bytes / 1024).ceil())} KB'
      : '${NumberFormat('0.0', locale).format(bytes / (1024 * 1024))} MB';
}
