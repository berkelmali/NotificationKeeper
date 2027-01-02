import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import '../providers/notification_provider.dart';
import '../providers/app_list_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/stats_provider.dart';
import '../providers/vault_provider.dart';
import 'vault_setup_screen.dart';
import '../widgets/confirm_pin.dart';
import '../theme/app_tokens.dart';
import '../widgets/app_card.dart';
import '../widgets/progress_dialog.dart';
import '../widgets/settings_tile.dart';
import 'downloaded_media_screen.dart';
import 'gallery_screen.dart';
import 'hidden_apps_screen.dart';
import 'auto_backup_screen.dart';
import 'bridge_screen.dart';
import 'capture_log_screen.dart';
import 'digest_screen.dart';
import 'rules_screen.dart';
import '../../data/repositories/notification_repository.dart';
import '../../data/repositories/tools_repository.dart';
import 'package:permission_handler/permission_handler.dart' show openAppSettings;
import '../../data/services/alert_permission.dart';
import '../../data/services/device_quirks.dart';
import '../../data/services/backup_service.dart';
import '../../domain/models/chat_book.dart';
import '../../l10n/generated/app_localizations.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = NotificationRepository();
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(title: Text(l10n.settingsTitle)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Space.page, 0, Space.page, Space.xxl),
            sliver: SliverList.list(
              children: [
                SectionHeader(title: l10n.sectionPrivacy),
                const _VaultCard(),
                const SizedBox(height: Space.md),
                Consumer<SettingsProvider>(
                  builder: (context, settings, _) {
                    final isOn = settings.otpShredMinutes > 0;
                    return AppCard(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          ListTile(
                            leading: TileIcon(
                              Icons.local_fire_department_rounded,
                              tone: isOn ? TileTone.danger : TileTone.neutral,
                            ),
                            title: Text(l10n.codeShredTitle),
                            subtitle: Text(
                              isOn ? _shredWindowLabel(l10n, settings.otpShredMinutes) : l10n.codeShredSubtitle,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => _showShredWindowDialog(context, settings, repo),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                            child: Text(
                              l10n.codeShredExplainer,
                              style: Theme.of(
                                context,
                              ).textTheme.bodySmall?.copyWith(color: context.colors.onSurfaceVariant, height: 1.5),
                            ),
                          ),
                          const _ClearClipboardSwitch(),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: Space.md),
                const _BlockScreenshotsCard(),
                const SizedBox(height: Space.md),
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: SettingsTile(
                    icon: Icons.notifications_active_rounded,
                    title: l10n.notificationAccessTitle,
                    subtitle: l10n.notificationAccessSubtitle,
                    onTap: () => repo.openNotificationSettings(),
                  ),
                ),
                const SizedBox(height: Space.md),
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: SettingsTile(
                    icon: Icons.help_outline_rounded,
                    title: l10n.captureLogTitle,
                    subtitle: l10n.captureLogSubtitle,
                    onTap: () => CaptureLogScreen.open(context),
                  ),
                ),
                const _KeepRunningCard(),
                SectionHeader(title: l10n.sectionAlerts),
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: SettingsTile(
                    icon: Icons.phonelink_rounded,
                    title: l10n.bridgeTitle,
                    subtitle: l10n.bridgeSubtitle,
                    onTap: () => BridgeScreen.open(context),
                  ),
                ),
                const SizedBox(height: Space.md),
                _KeywordRadarCard(repo: repo),
                const SizedBox(height: 12),

                // New feature: instant local alerts for captured codes/priority matches
                Consumer<SettingsProvider>(
                  builder: (context, settings, _) {
                    return AppCard(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          SwitchListTile(
                            secondary: TileIcon(
                              Icons.notifications_active_rounded,
                              tone: settings.alertsBlocked
                                  ? TileTone.danger
                                  : settings.instantAlertsEnabled
                                      ? TileTone.active
                                      : TileTone.neutral,
                            ),
                            title: Text(l10n.instantAlertsTitle),
                            subtitle: Text(l10n.instantAlertsSubtitle, style: Theme.of(context).textTheme.bodySmall),
                            value: settings.instantAlertsEnabled,
                            onChanged: (value) async {
                              await settings.setInstantAlertsEnabled(value);
                              unawaited(repo.setInstantAlertsEnabled(value));
                              // Switched on: Android has to agree before any alert shows.
                              if (value) await settings.askForAlertPermission();
                            },
                          ),
                          if (settings.alertsBlocked) _AlertsBlockedNote(onAllow: () => _allowAlerts(settings, repo)),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: Space.md),
                Consumer<SettingsProvider>(
                  builder: (context, settings, _) {
                    return AppCard(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          SwitchListTile(
                            secondary: TileIcon(
                              Icons.do_not_disturb_on_rounded,
                              tone: settings.quietHoursEnabled ? TileTone.warning : TileTone.neutral,
                            ),
                            title: Text(l10n.enableQuietHours),
                            subtitle: Text(
                              settings.quietHoursEnabled
                                  ? l10n.quietHoursActiveRange(
                                      _formatTime(settings.quietHoursStart),
                                      _formatTime(settings.quietHoursEnd),
                                    )
                                  : l10n.quietHoursSubtitle,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            value: settings.quietHoursEnabled,
                            // BUG FIX: the toggle only ever wrote to Flutter's own
                            // SharedPreferences - the native listener reads a
                            // different store and was only ever updated by the two
                            // time pickers below. Turning Quiet Hours on (or off)
                            // without also touching a time therefore did nothing at
                            // all natively. Push the whole window here too.
                            onChanged: (value) {
                              settings.setQuietHoursEnabled(value);
                              repo.setQuietHours(
                                value,
                                settings.quietHoursStart.hour,
                                settings.quietHoursStart.minute,
                                settings.quietHoursEnd.hour,
                                settings.quietHoursEnd.minute,
                              );
                            },
                          ),
                          if (settings.quietHoursEnabled) ...[
                            Divider(height: 1, color: context.colors.outlineVariant, indent: 72),
                            ListTile(
                              leading: const TileIcon(Icons.bedtime_rounded),
                              title: Text(l10n.startTime),
                              trailing: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: context.colors.primary.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  _formatTime(settings.quietHoursStart),
                                  style: TextStyle(
                                    color: context.colors.primary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              onTap: () async {
                                final time = await showTimePicker(
                                  context: context,
                                  initialTime: settings.quietHoursStart,
                                  builder: (context, child) {
                                    return Theme(
                                      data: Theme.of(context).copyWith(
                                        timePickerTheme: TimePickerThemeData(
                                          backgroundColor: context.colors.surfaceContainerHigh,
                                        ),
                                      ),
                                      child: child!,
                                    );
                                  },
                                );
                                if (time != null) {
                                  unawaited(settings.setQuietHoursStart(time));
                                  unawaited(repo.setQuietHours(
                                    settings.quietHoursEnabled,
                                    time.hour,
                                    time.minute,
                                    settings.quietHoursEnd.hour,
                                    settings.quietHoursEnd.minute,
                                  ));
                                }
                              },
                            ),
                            Divider(height: 1, color: context.colors.outlineVariant, indent: 72),
                            ListTile(
                              leading: const TileIcon(Icons.wb_sunny_rounded),
                              title: Text(l10n.endTime),
                              trailing: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: context.colors.tertiary.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  _formatTime(settings.quietHoursEnd),
                                  style: TextStyle(
                                    color: context.colors.tertiary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              onTap: () async {
                                final time = await showTimePicker(
                                  context: context,
                                  initialTime: settings.quietHoursEnd,
                                  builder: (context, child) {
                                    return Theme(
                                      data: Theme.of(context).copyWith(
                                        timePickerTheme: TimePickerThemeData(
                                          backgroundColor: context.colors.surfaceContainerHigh,
                                        ),
                                      ),
                                      child: child!,
                                    );
                                  },
                                );
                                if (time != null) {
                                  unawaited(settings.setQuietHoursEnd(time));
                                  unawaited(repo.setQuietHours(
                                    settings.quietHoursEnabled,
                                    settings.quietHoursStart.hour,
                                    settings.quietHoursStart.minute,
                                    time.hour,
                                    time.minute,
                                  ));
                                }
                              },
                            ),
                            // Status indicator
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: settings.isQuietHoursActive
                                      ? context.tokens.recalled.withValues(alpha: 0.1)
                                      : context.tokens.success.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: settings.isQuietHoursActive
                                        ? context.tokens.recalled.withValues(alpha: 0.3)
                                        : context.tokens.success.withValues(alpha: 0.3),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      settings.isQuietHoursActive
                                          ? Icons.do_not_disturb_on_rounded
                                          : Icons.notifications_active_rounded,
                                      size: 18,
                                      color: settings.isQuietHoursActive
                                          ? context.tokens.recalled
                                          : context.tokens.success,
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      settings.isQuietHoursActive ? l10n.quietHoursActiveNote : l10n.captureActiveNote,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: settings.isQuietHoursActive
                                            ? context.tokens.recalled
                                            : context.tokens.success,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
                SectionHeader(title: l10n.sectionNoise),
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      SettingsTile(
                        icon: Icons.rule_rounded,
                        title: l10n.rulesTitle,
                        subtitle: l10n.rulesSubtitle,
                        onTap: () => RulesScreen.open(context),
                      ),
                      SettingsTile(
                        icon: Icons.inbox_rounded,
                        title: l10n.digestTitle,
                        subtitle: l10n.digestSubtitle,
                        onTap: () => DigestScreen.open(context),
                      ),
                    ],
                  ),
                ),
                SectionHeader(title: l10n.sectionCards),
                const _CardsCard(),
                SectionHeader(title: l10n.sectionPhotos),
                _PhotoVaultCard(repo: repo),
                SectionHeader(title: l10n.sectionStorage),
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      SettingsTile(
                        icon: Icons.cleaning_services_rounded,
                        title: l10n.clearOldNotificationsTitle,
                        subtitle: l10n.clearOldNotificationsSubtitle,
                        onTap: () => _showCleanupDialog(context, repo),
                      ),
                      Divider(height: 1, color: context.colors.outlineVariant, indent: 72),
                      // Merged from base.apk (BurnerWorker): automatic recurring cleanup
                      Consumer<SettingsProvider>(
                        builder: (context, settings, _) {
                          return SettingsTile(
                            icon: Icons.auto_delete_outlined,
                            title: l10n.automaticCleanupTitle,
                            subtitle: settings.retentionDays == 0
                                ? l10n.automaticCleanupOff
                                : l10n.automaticCleanupOn(settings.retentionDays),
                            onTap: () => _showRetentionDialog(context, settings, repo),
                          );
                        },
                      ),
                      Divider(height: 1, color: context.colors.outlineVariant, indent: 72),
                      SettingsTile(
                        icon: Icons.file_download_outlined,
                        title: l10n.exportNotificationsTitle,
                        subtitle: l10n.exportNotificationsSubtitle,
                        onTap: () => _showExportDialog(context, repo),
                      ),
                      Divider(height: 1, color: context.colors.outlineVariant, indent: 72),
                      // Feature 1 (Unique): Clear search history
                      SettingsTile(
                        icon: Icons.manage_search_rounded,
                        title: l10n.clearSearchHistoryTitle,
                        subtitle: l10n.clearSearchHistorySubtitle,
                        onTap: () {
                          Provider.of<SettingsProvider>(context, listen: false).clearSearchHistory();
                          ScaffoldMessenger.of(
                            context,
                          ).showSnackBar(SnackBar(content: Text(l10n.searchHistoryCleared)));
                        },
                      ),
                      Divider(height: 1, color: context.colors.outlineVariant, indent: 72),
                      SettingsTile(
                        icon: Icons.delete_forever_rounded,
                        title: l10n.deleteAllNotificationsTitle,
                        subtitle: l10n.deleteAllNotificationsSubtitle,
                        destructive: true,
                        onTap: () => _showDeleteAllDialog(context, repo),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Space.md),
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      SettingsTile(
                        icon: Icons.backup_outlined,
                        title: l10n.backupNowTitle,
                        subtitle: l10n.backupNowSubtitle,
                        onTap: () async {
                          if (await mayBackUp(context) && context.mounted) _showBackupDialog(context, repo);
                        },
                      ),
                      Divider(height: 1, color: context.colors.outlineVariant, indent: 72),
                      SettingsTile(
                        icon: Icons.restore_outlined,
                        title: l10n.restoreFromBackupTitle,
                        subtitle: l10n.restoreFromBackupSubtitle,
                        onTap: () => _showRestoreDialog(context, repo),
                      ),
                      Divider(height: 1, color: context.colors.outlineVariant, indent: 72),
                      SettingsTile(
                        icon: Icons.update_rounded,
                        title: l10n.autoBackupTitle,
                        subtitle: l10n.autoBackupSubtitle,
                        onTap: () async {
                          if (await mayBackUp(context) && context.mounted) await AutoBackupScreen.open(context);
                        },
                      ),
                    ],
                  ),
                ),
                SectionHeader(title: l10n.sectionAppearance),
                const _AppearanceCard(),
                SectionHeader(title: l10n.sectionAbout),
                const _AboutCard(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  void _showCleanupDialog(BuildContext context, NotificationRepository repo) {
    final l10n = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(l10n.clearOldNotificationsTitle),
        content: Text(l10n.chooseCleanupPeriod),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _deleteOlderThan(context, repo, 7);
            },
            child: Text(l10n.keep7Days),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _deleteOlderThan(context, repo, 30);
            },
            child: Text(l10n.keep30Days),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _deleteOlderThan(context, repo, 90);
            },
            child: Text(l10n.keep90Days),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancelAction)),
        ],
      ),
    );
  }

  /// Settings changes the archive behind the other tabs' backs (clearing,
  /// deleting, restoring): reload what they show, or they keep showing rows
  /// that are gone and miss rows that arrived.
  void _reloadArchive(BuildContext context) {
    context.read<NotificationProvider>().fetchNotifications(silent: true);
    context.read<StatsProvider>().fetchStats();
  }

  void _deleteOlderThan(BuildContext context, NotificationRepository repo, int days) async {
    final l10n = AppLocalizations.of(context)!;
    final success = await repo.deleteOlderThan(days);
    if (context.mounted) {
      if (success) _reloadArchive(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(success ? l10n.notificationsDeletedCount(days) : l10n.failedToDeleteNotifications)),
      );
    }
  }

  void _showDeleteAllDialog(BuildContext context, NotificationRepository repo) {
    final l10n = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(l10n.deleteAllQuestion),
        content: Text(l10n.deleteAllConfirmBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancelAction)),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final success = await repo.deleteAllNotifications();
              if (context.mounted) {
                if (success) {
                  unawaited(context.read<NotificationProvider>().arrangeChats(const ChatBook()));
                  _reloadArchive(context);
                }
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(success ? l10n.allNotificationsDeleted : l10n.failedToDelete)));
              }
            },
            child: Text(l10n.deleteAllAction, style: TextStyle(color: context.colors.error)),
          ),
        ],
      ),
    );
  }

  /// New feature: real backup with optional passphrase encryption.
  void _showBackupDialog(BuildContext context, NotificationRepository repo) async {
    final l10n = AppLocalizations.of(context)!;
    final passphraseController = TextEditingController();
    final kept = await repo.getPhotoStorageStats();
    var withFiles = kept.count > 0;
    if (!context.mounted) return;

    unawaited(showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(l10n.backupNowTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.backupPassphraseHint),
            const SizedBox(height: 12),
            TextField(
              controller: passphraseController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: l10n.passphraseOptionalLabel,
                isDense: true,
                border: const OutlineInputBorder(),
              ),
            ),
            if (kept.count > 0) ...[
              const SizedBox(height: 12),
              StatefulBuilder(
                builder: (ctx, setState) => SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.backupFilesTitle),
                  subtitle: Text(l10n.backupFilesSize(kept.count, kept.formattedSize)),
                  value: withFiles,
                  onChanged: (on) => setState(() => withFiles = on),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancelAction)),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final passphrase = passphraseController.text.trim();
              final backupService = BackupService(repo);
              final settingsToKeep = context.read<SettingsProvider>().backupSettings;
              final chatsToKeep = context.read<NotificationProvider>().book;
              try {
                final path = await withProgress(
                  context,
                  l10n.backupWorking,
                  () => withFiles
                      ? backupService.createBackupWithFiles(passphrase: passphrase.isEmpty ? null : passphrase)
                      : backupService.createBackup(
                          passphrase: passphrase.isEmpty ? null : passphrase,
                          settings: settingsToKeep,
                          chats: chatsToKeep,
                        ),
                );
                if (!context.mounted) return;
                if (path == null) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.backupNoRoom)));
                } else {
                  await Share.shareXFiles([XFile(path)], subject: l10n.appTitle);
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.backupFailed(e.toString()))));
                }
              }
            },
            child: Text(l10n.createBackupAction),
          ),
        ],
      ),
    ));
  }

  /// New feature: restore from a previously created backup file.
  void _showRestoreDialog(BuildContext context, NotificationRepository repo) async {
    final l10n = AppLocalizations.of(context)!;
    final result = await FilePicker.platform.pickFiles(type: FileType.any, dialogTitle: l10n.selectBackupFileTitle);
    if (result == null || result.files.single.path == null) return;
    final filePath = result.files.single.path!;

    if (!context.mounted) return;
    final passphraseController = TextEditingController();

    unawaited(showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(l10n.restoreFromBackupTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.restoreExplanation),
            const SizedBox(height: 12),
            TextField(
              controller: passphraseController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: l10n.passphraseIfEncryptedLabel,
                isDense: true,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancelAction)),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final passphrase = passphraseController.text.trim();
              final backupService = BackupService(repo);
              final hideAlso = context.read<NotificationProvider>().hideAlso;
              final restoreResult = await withProgress(
                context,
                l10n.restoreWorking,
                () => backupService.restoreBackup(
                  filePath: filePath,
                  passphrase: passphrase.isEmpty ? null : passphrase,
                  hideApps: hideAlso,
                ),
              );
              // The picker made a copy of it, as large as the backup is.
              if (restoreResult.isSuccess) await _forgetPickedFile();
              final restoredSettings = restoreResult.settings;
              if (restoreResult.isSuccess && restoredSettings != null && context.mounted) {
                await context.read<SettingsProvider>().applyBackup(restoredSettings, repo);
              }
              if (context.mounted) {
                if (restoreResult.isSuccess) {
                  final archive = context.read<NotificationProvider>();
                  unawaited(archive.arrangeChats(archive.book.plus(restoreResult.chats)));
                  _reloadArchive(context);
                  // The backup switched its kept apps back on.
                  unawaited(context.read<AppListProvider>().fetchApps());
                }
                final hasPin = context.read<VaultProvider>().hasPin;
                final offerVault = restoreResult.hiddenApps.isNotEmpty && !hasPin;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(_restoreMessage(l10n, restoreResult, hasPin: hasPin)),
                    duration: Duration(seconds: offerVault ? 12 : 4),
                    persist: false,
                    action: offerVault
                        ? SnackBarAction(label: l10n.vaultSetUpAction, onPressed: () => _setUpVault(context))
                        : null,
                  ),
                );
              }
            },
            child: Text(l10n.restoreAction),
          ),
        ],
      ),
    ));
  }

  Future<void> _forgetPickedFile() async {
    try {
      await FilePicker.platform.clearTemporaryFiles();
    } catch (e) {
      debugPrint('The picked file stays for the hourly cleanup: $e');
    }
  }

  Future<void> _allowAlerts(SettingsProvider settings, NotificationRepository repo) async {
    final answer = await settings.askForAlertPermission();
    if (answer == AlertPermission.blocked) await repo.openOwnNotificationSettings();
  }

  void _showExportDialog(BuildContext context, NotificationRepository repo) {
    final l10n = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(l10n.exportNotificationsTitle),
        content: Text(l10n.chooseExportFormat),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _exportNotifications(context, repo, 'json');
            },
            child: Text(l10n.exportFormatJson),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _exportNotifications(context, repo, 'csv');
            },
            child: Text(l10n.exportFormatCsv),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancelAction)),
        ],
      ),
    );
  }

  void _exportNotifications(BuildContext context, NotificationRepository repo, String format) async {
    final l10n = AppLocalizations.of(context)!;
    final path = await repo.exportNotifications(format: format);
    if (path != null && context.mounted) {
      await Share.shareXFiles([XFile(path)], subject: l10n.appTitle);
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.failedToExportNotifications)));
    }
  }

  /// Merged from base.apk (com.example.fluter): "Data Hygiene" / BurnerWorker.
  /// Sets how many days of history the automatic background cleanup keeps;
  /// 0 disables it entirely (keep forever).
  void _showRetentionDialog(BuildContext context, SettingsProvider settings, NotificationRepository repo) {
    final l10n = AppLocalizations.of(context)!;
    Future<void> apply(int days) async {
      Navigator.pop(context);
      await settings.setRetentionDays(days);
      await repo.setRetentionDays(days);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(days == 0 ? l10n.automaticCleanupOffToast : l10n.automaticCleanupOnToast(days))),
        );
      }
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(l10n.automaticCleanupTitle),
        content: Text(l10n.automaticCleanupExplanation),
        actions: [
          TextButton(onPressed: () => apply(3), child: Text(l10n.days3Short)),
          TextButton(onPressed: () => apply(7), child: Text(l10n.days7Short)),
          TextButton(onPressed: () => apply(30), child: Text(l10n.days30Short)),
          TextButton(onPressed: () => apply(90), child: Text(l10n.days90Short)),
          TextButton(onPressed: () => apply(0), child: Text(l10n.cleanupOff)),
        ],
      ),
    );
  }

  /// New feature B: Code Shredder. Human label for the currently selected window.
  String _shredWindowLabel(AppLocalizations l10n, int minutes) {
    if (minutes <= 0) return l10n.codeShredOff;
    if (minutes >= 1440) return l10n.codeShredDay;
    if (minutes >= 60) return l10n.codeShredHour;
    return l10n.codeShredMinutes(minutes);
  }

  /// New feature B: how long a captured verification code may survive before
  /// its digits are destroyed. 0 keeps codes forever (the old behavior).
  void _showShredWindowDialog(BuildContext context, SettingsProvider settings, NotificationRepository repo) {
    final l10n = AppLocalizations.of(context)!;

    Future<void> apply(int minutes) async {
      Navigator.pop(context);
      await settings.setOtpShredMinutes(minutes);
      // The native side wipes anything that is already past the new window and
      // reports how much it destroyed, so shortening the window has a visible,
      // immediate effect rather than waiting for the next worker tick.
      final shredded = await repo.setOtpShredMinutes(minutes);
      if (context.mounted && shredded > 0) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.codeShredDone(shredded))));
      }
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(l10n.codeShredTitle),
        content: Text(l10n.codeShredExplainer),
        actions: [
          TextButton(onPressed: () => apply(5), child: Text(l10n.codeShredMinutes(5))),
          TextButton(onPressed: () => apply(15), child: Text(l10n.codeShredMinutes(15))),
          TextButton(onPressed: () => apply(60), child: Text(l10n.codeShredHour)),
          TextButton(onPressed: () => apply(1440), child: Text(l10n.codeShredDay)),
          TextButton(onPressed: () => apply(0), child: Text(l10n.codeShredOff)),
        ],
      ),
    );
  }
}

/// Forbids screenshots of this app. Whoever knows the vault's PIN may allow them
/// again, no one else.
class _BlockScreenshotsCard extends StatelessWidget {
  const _BlockScreenshotsCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsProvider>();
    final on = settings.blockScreenshots;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: SwitchListTile(
        secondary: TileIcon(Icons.no_photography_outlined, tone: on ? TileTone.active : TileTone.neutral),
        title: Text(l10n.blockScreenshotsTitle),
        subtitle: Text(l10n.blockScreenshotsSubtitle, style: context.text.bodySmall),
        value: on,
        onChanged: (value) async {
          if (!value && context.read<VaultProvider>().hasPin && !await confirmVaultPin(context)) return;
          await settings.setBlockScreenshots(value);
        },
      ),
    );
  }
}

/// What the app can put together from several notifications. Off until chosen.
class _CardsCard extends StatelessWidget {
  const _CardsCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsProvider>();
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          SwitchListTile(
            secondary: TileIcon(
              Icons.local_shipping_outlined,
              tone: settings.parcelsCard ? TileTone.active : TileTone.neutral,
            ),
            title: Text(l10n.parcelsTitle),
            subtitle: Text(l10n.parcelsSubtitle, style: Theme.of(context).textTheme.bodySmall),
            value: settings.parcelsCard,
            onChanged: settings.setParcelsCard,
          ),
          SwitchListTile(
            secondary: TileIcon(
              Icons.payments_outlined,
              tone: settings.spendingCard ? TileTone.active : TileTone.neutral,
            ),
            title: Text(l10n.spendingTitle),
            subtitle: Text(l10n.spendingSubtitle, style: Theme.of(context).textTheme.bodySmall),
            value: settings.spendingCard,
            onChanged: settings.setSpendingCard,
          ),
        ],
      ),
    );
  }
}

/// Theme and language, each as one segmented choice - every option visible,
/// one tap to change, instead of two lists of radio rows.
class _AppearanceCard extends StatelessWidget {
  const _AppearanceCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsProvider>();
    final label = context.text.labelLarge?.copyWith(color: context.colors.onSurfaceVariant);
    final language = settings.appLocale?.languageCode ?? 'system';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.themeLabel, style: label),
          const SizedBox(height: Space.sm),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: const Icon(Icons.brightness_auto_rounded),
                  label: Text(l10n.themeSystem),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: const Icon(Icons.dark_mode_rounded),
                  label: Text(l10n.themeDark),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: const Icon(Icons.light_mode_rounded),
                  label: Text(l10n.themeLight),
                ),
              ],
              selected: {settings.themeMode},
              onSelectionChanged: (selection) => settings.setThemeMode(selection.first),
            ),
          ),
          if (settings.themeMode != ThemeMode.light)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.blackThemeTitle),
              subtitle: Text(l10n.blackThemeSubtitle),
              value: settings.blackTheme,
              onChanged: settings.setBlackTheme,
            ),
          if (settings.hasSystemColor)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.wallpaperColorTitle),
              subtitle: Text(l10n.wallpaperColorSubtitle),
              value: settings.useWallpaperColor,
              onChanged: settings.setUseWallpaperColor,
            ),
          const SizedBox(height: Space.lg),
          Text(l10n.sectionLanguage, style: label),
          const SizedBox(height: Space.sm),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 'system', label: Text(l10n.themeSystem)),
                const ButtonSegment(value: 'en', label: Text('English')),
                const ButtonSegment(value: 'tr', label: Text('Türkçe')),
              ],
              selected: {language},
              onSelectionChanged: (selection) {
                final code = selection.first;
                settings.setAppLocale(code == 'system' ? null : Locale(code));
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AboutCard extends StatefulWidget {
  const _AboutCard();

  @override
  State<_AboutCard> createState() => _AboutCardState();
}

class _AboutCardState extends State<_AboutCard> {
  late final Future<String?> _version = NotificationRepository().getAppVersion();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(Radii.md),
            child: Image.asset('assets/logo.png', width: 56, height: 56, fit: BoxFit.cover),
          ),
          const SizedBox(width: Space.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.appTitle, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                FutureBuilder<String?>(
                  future: _version,
                  builder: (context, snapshot) => snapshot.data == null
                      ? const SizedBox.shrink()
                      : Text(
                          l10n.versionLabel(snapshot.data!),
                          style: context.text.labelLarge?.copyWith(color: cs.onSurfaceVariant),
                        ),
                ),
                const SizedBox(height: Space.sm),
                Text(
                  l10n.aboutTagline,
                  style: context.text.bodyMedium?.copyWith(color: cs.onSurfaceVariant, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Has the user pick a PIN for the vault, and says when it is on.
Future<void> _setUpVault(BuildContext context) async {
  if (!context.mounted) return;
  final settings = context.read<SettingsProvider>();
  final vault = context.read<VaultProvider>();
  await VaultSetupScreen.open(context);
  if (!context.mounted || !vault.hasPin) return;
  // The PIN supersedes the older biometric-only lock.
  await settings.setBiometricLockEnabled(false);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.vaultSetupDone)));
}

/// The snackbar after a restore: what was added and what was already there, or
/// why nothing was.
String _restoreMessage(AppLocalizations l10n, BackupRestoreResult result, {required bool hasPin}) {
  if (result.isSuccess) {
    final hidden = result.hiddenApps.length;
    return [
      l10n.restoredCount(result.restoredCount),
      if (result.skippedCount > 0) l10n.restoreSkippedCount(result.skippedCount),
      if (result.filesRestored > 0) l10n.restoredFiles(result.filesRestored),
      if (result.filesMissing > 0) l10n.restoreFilesMissing(result.filesMissing),
      if (hidden > 0) hasPin ? l10n.hiddenAppsCount(hidden) : l10n.hiddenAppsNoPin(hidden),
    ].join(' · ');
  }
  return switch (result.failure) {
    RestoreFailure.fileNotFound => l10n.restoreFailFileNotFound,
    RestoreFailure.passphraseNeeded => l10n.restoreFailPassphraseNeeded,
    RestoreFailure.wrongPassphraseOrChanged => l10n.restoreFailWrongPassphrase,
    RestoreFailure.notABackup => l10n.restoreFailNotABackup,
    RestoreFailure.unreadable => l10n.restoreFailUnreadable,
    RestoreFailure.restoreFailed || null => l10n.restoreFailedGeneric,
  };
}

/// Shown under the instant alerts switch while Android blocks the app's
/// notifications: the alerts are on here, yet none can appear.
class _AlertsBlockedNote extends StatelessWidget {
  final VoidCallback onAllow;

  const _AlertsBlockedNote({required this.onAllow});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.lg, 0, Space.lg, Space.md),
      child: Container(
        padding: const EdgeInsets.fromLTRB(Space.md, Space.sm, Space.sm, Space.sm),
        decoration: BoxDecoration(color: cs.errorContainer, borderRadius: BorderRadius.circular(Radii.md)),
        child: Row(
          children: [
            Icon(Icons.notifications_off_rounded, color: cs.onErrorContainer),
            const SizedBox(width: Space.md),
            Expanded(
              child: Text(
                l10n.alertsBlockedBody,
                style: context.text.bodySmall?.copyWith(color: cs.onErrorContainer),
              ),
            ),
            const SizedBox(width: Space.sm),
            TextButton(
              onPressed: onAllow,
              style: TextButton.styleFrom(foregroundColor: cs.onErrorContainer),
              child: Text(l10n.alertsAllowAction),
            ),
          ],
        ),
      ),
    );
  }
}

/// Empties the clipboard a minute after a code was copied.
class _ClearClipboardSwitch extends StatefulWidget {
  const _ClearClipboardSwitch();

  @override
  State<_ClearClipboardSwitch> createState() => _ClearClipboardSwitchState();
}

class _ClearClipboardSwitchState extends State<_ClearClipboardSwitch> {
  bool _on = false;

  @override
  void initState() {
    super.initState();
    const ToolsRepository().clearClipboard().then((on) {
      if (mounted) setState(() => _on = on);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SwitchListTile(
      secondary: TileIcon(Icons.content_paste_off_rounded, tone: _on ? TileTone.active : TileTone.neutral),
      title: Text(l10n.clearClipboardTitle),
      subtitle: Text(l10n.clearClipboardSubtitle, style: context.text.bodySmall),
      value: _on,
      onChanged: (on) {
        setState(() => _on = on);
        const ToolsRepository().setClearClipboard(on);
      },
    );
  }
}

/// Only on phones whose maker stops apps in the background, and the
/// notification listener with them - access stays on, but nothing is delivered
/// any more. What to change differs by maker.
class _KeepRunningCard extends StatefulWidget {
  const _KeepRunningCard();

  @override
  State<_KeepRunningCard> createState() => _KeepRunningCardState();
}

class _KeepRunningCardState extends State<_KeepRunningCard> {
  late final Future<PhoneMaker?> _maker = const DeviceQuirks().maker();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return FutureBuilder<PhoneMaker?>(
      future: _maker,
      builder: (context, snapshot) {
        final maker = snapshot.data;
        if (maker == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: Space.md),
          child: AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: SettingsTile(
              icon: Icons.battery_charging_full_rounded,
              title: l10n.keepRunningTitle,
              subtitle: maker.whatToChange(l10n),
              onTap: openAppSettings,
            ),
          ),
        );
      },
    );
  }
}

/// Merged from base.apk (com.example.fluter): "Keyword Radar" settings UI.
/// Lets the user maintain a list of case-insensitive words; any captured
/// notification whose title/content matches one is flagged as priority
/// (isPriorityFlagged) by the native listener.
class _KeywordRadarCard extends StatefulWidget {
  final NotificationRepository repo;

  const _KeywordRadarCard({required this.repo});

  @override
  State<_KeywordRadarCard> createState() => _KeywordRadarCardState();
}

class _KeywordRadarCardState extends State<_KeywordRadarCard> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _add(SettingsProvider settings) {
    final value = _controller.text.trim();
    if (value.isEmpty) return;
    settings.addPriorityKeyword(value);
    widget.repo.updateKeywords([...settings.priorityKeywords, value]);
    _controller.clear();
  }

  void _remove(SettingsProvider settings, String keyword) {
    settings.removePriorityKeyword(keyword);
    widget.repo.updateKeywords(settings.priorityKeywords.where((k) => k != keyword).toList());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Consumer<SettingsProvider>(
      builder: (context, settings, _) {
        return AppCard(
          padding: const EdgeInsets.only(top: 4, bottom: Space.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                leading: TileIcon(
                  Icons.radar_rounded,
                  tone: settings.priorityKeywords.isEmpty ? TileTone.neutral : TileTone.active,
                ),
                title: Text(l10n.sectionKeywordRadar),
                subtitle: Text(l10n.keywordRadarExplanation, style: Theme.of(context).textTheme.bodySmall),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.lg),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(hintText: l10n.keywordHint),
                        onSubmitted: (_) => _add(settings),
                      ),
                    ),
                    const SizedBox(width: Space.sm),
                    FilledButton.tonal(onPressed: () => _add(settings), child: Text(l10n.addAction)),
                  ],
                ),
              ),
              if (settings.priorityKeywords.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(Space.lg, Space.md, Space.lg, 0),
                  child: Wrap(
                    spacing: Space.sm,
                    runSpacing: Space.xs,
                    children: [
                      for (final keyword in settings.priorityKeywords)
                        InputChip(label: Text(keyword), onDeleted: () => _remove(settings, keyword)),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Photo vault settings: the on/off switch, how much the kept photos weigh,
/// and a way to delete them all without touching the notifications.
class _PhotoVaultCard extends StatefulWidget {
  final NotificationRepository repo;

  const _PhotoVaultCard({required this.repo});

  @override
  State<_PhotoVaultCard> createState() => _PhotoVaultCardState();
}

class _PhotoVaultCardState extends State<_PhotoVaultCard> {
  PhotoStorageStats? _stats;
  int _folders = 0;
  int _limit = 0;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    final stats = await widget.repo.getPhotoStorageStats();
    final folders = await _tools.mediaFolders();
    final limit = await _tools.mediaLimit();
    if (!mounted) return;
    setState(() {
      _stats = stats;
      _folders = folders.length;
      _limit = limit;
    });
  }

  static const _tools = ToolsRepository();

  String _limitLabel(AppLocalizations l10n, int megabytes) => megabytes == 0
      ? l10n.mediaLimitNone
      : megabytes < 1024
          ? '$megabytes MB'
          : '${megabytes ~/ 1024} GB';

  Future<void> _pickLimit(AppLocalizations l10n) async {
    final messenger = ScaffoldMessenger.of(context);
    final notifications = context.read<NotificationProvider>();
    final limit = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.mediaLimitTitle),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.sm),
            child: Text(l10n.mediaLimitBody, style: ctx.text.bodyMedium?.copyWith(color: ctx.colors.onSurfaceVariant)),
          ),
          for (final megabytes in const [0, 500, 1024, 2048, 5120])
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: Space.xl),
              title: Text(_limitLabel(l10n, megabytes)),
              trailing: megabytes == _limit ? Icon(Icons.check_rounded, color: ctx.colors.primary) : null,
              onTap: () => Navigator.pop(ctx, megabytes),
            ),
        ],
      ),
    );
    if (limit == null) return;
    final gone = await _tools.setMediaLimit(limit);
    if (gone > 0) {
      await notifications.fetchNotifications(silent: true);
      messenger.showSnackBar(SnackBar(content: Text(l10n.galleryDeleted(gone))));
    }
    await _loadStats();
  }

  Future<void> _confirmDeleteAll(AppLocalizations l10n) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteAllPhotosTitle),
        content: Text(l10n.deleteAllPhotosBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancelAction)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: context.colors.error),
            child: Text(l10n.deleteAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await widget.repo.deleteAllPhotos();
    if (!mounted) return;
    // The archive still holds the old image paths in memory; reload it.
    await Provider.of<NotificationProvider>(context, listen: false).fetchNotifications();
    await _loadStats();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.photosDeleted)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final stats = _stats;

    return Consumer<SettingsProvider>(
      builder: (context, settings, _) {
        return AppCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              SwitchListTile(
                secondary: TileIcon(
                  Icons.photo_library_rounded,
                  tone: settings.capturePhotos ? TileTone.active : TileTone.neutral,
                ),
                title: Text(l10n.capturePhotosTitle),
                subtitle: Text(l10n.capturePhotosSubtitle, style: Theme.of(context).textTheme.bodySmall),
                value: settings.capturePhotos,
                onChanged: (value) {
                  settings.setCapturePhotos(value);
                  widget.repo.setCapturePhotos(value);
                },
              ),
              SettingsTile(
                icon: Icons.perm_media_outlined,
                title: l10n.downloadedMediaTitle,
                subtitle: _folders == 0 ? l10n.downloadedMediaSubtitle : l10n.downloadedMediaApps(_folders),
                onTap: () => DownloadedMediaScreen.open(context).then((_) => _loadStats()),
              ),
              if (stats != null && stats.count > 0)
                SettingsTile(
                  icon: Icons.collections_outlined,
                  title: l10n.galleryTitle,
                  subtitle: l10n.photoStorageUsage(stats.count, stats.formattedSize),
                  onTap: () => GalleryScreen.open(context).then((_) => _loadStats()),
                ),
              SettingsTile(
                icon: Icons.data_usage_rounded,
                title: l10n.mediaLimitTitle,
                subtitle: _limitLabel(l10n, _limit),
                onTap: () => _pickLimit(l10n),
              ),
              if (stats != null && stats.count > 0)
                SettingsTile(
                  icon: Icons.delete_sweep_rounded,
                  destructive: true,
                  title: l10n.deleteAllPhotosTitle,
                  subtitle: l10n.deleteAllPhotosSubtitle,
                  onTap: () => _confirmDeleteAll(l10n),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Text(
                  l10n.photoPrivacyNote,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: context.colors.onSurfaceVariant, height: 1.5),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Security settings for the vault: turning it on (PIN registration), changing
/// the PIN, fingerprint unlock, and a way into Android's own fingerprint
/// settings - the only place fingerprints can be added.
class _VaultCard extends StatefulWidget {
  const _VaultCard();

  @override
  State<_VaultCard> createState() => _VaultCardState();
}

class _VaultCardState extends State<_VaultCard> with WidgetsBindingObserver {
  /// Null until known; the fingerprint rows stay hidden on phones without a
  /// strong biometric sensor.
  BiometricStatus? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from Android's fingerprint settings: the answer may have changed.
    if (state == AppLifecycleState.resumed) _refreshStatus();
  }

  Future<void> _refreshStatus() async {
    final status = await context.read<VaultProvider>().biometricStatus();
    if (mounted) setState(() => _status = status);
  }

  void _snack(String message, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), action: action));
  }

  Future<void> _toggleVault(bool turnOn) async {
    final l10n = AppLocalizations.of(context)!;
    final settings = context.read<SettingsProvider>();
    final vault = context.read<VaultProvider>();

    if (turnOn) return _setUpVault(context);
    final archive = context.read<NotificationProvider>();
    final hadPin = vault.hasPin;
    if (hadPin && !await confirmVaultPin(context)) return;
    await vault.disable();
    await settings.setBiometricLockEnabled(false);
    // Without a PIN there is nothing to keep them behind. Those a backup brought to
    // a phone that has none stay hidden: nobody has shown that they may see them.
    if (hadPin && archive.hiddenApps.isNotEmpty) await archive.setHiddenApps({});
    if (mounted) _snack(l10n.vaultTurnedOff);
  }

  Future<void> _hiddenApps() async {
    if (await confirmVaultPin(context) && mounted) await HiddenAppsScreen.open(context);
  }

  void _showFailures(List<DateTime> failures) {
    final l10n = AppLocalizations.of(context)!;
    final format = DateFormat.yMMMMd(Localizations.localeOf(context).toString()).add_Hms();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.vaultFailuresTitle),
        content: SingleChildScrollView(child: Text([for (final at in failures) format.format(at)].join('\n'))),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.closeAction))],
      ),
    );
  }

  Future<void> _changePin() async {
    final l10n = AppLocalizations.of(context)!;
    if (!await confirmVaultPin(context) || !mounted) return;
    final changed = await VaultSetupScreen.open(context, mode: VaultSetupMode.change);
    if (changed == true && mounted) _snack(l10n.vaultPinChanged);
  }

  static String _relockLabel(AppLocalizations l10n, Duration after) {
    if (after == Duration.zero) return l10n.vaultRelockAtOnce;
    return after.inSeconds < 60 ? l10n.vaultRelockSeconds(after.inSeconds) : l10n.vaultRelockMinutes(after.inMinutes);
  }

  Future<void> _chooseRelock(VaultProvider vault) async {
    final l10n = AppLocalizations.of(context)!;
    final chosen = await showDialog<Duration>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.vaultRelockTitle),
        children: [
          for (final after in VaultProvider.relockChoices)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: Space.xl),
              title: Text(_relockLabel(l10n, after)),
              trailing: after == vault.relockAfter ? Icon(Icons.check_rounded, color: ctx.colors.primary) : null,
              selected: after == vault.relockAfter,
              onTap: () => Navigator.pop(ctx, after),
            ),
        ],
      ),
    );
    if (chosen != null) await vault.setRelockAfter(chosen);
  }

  Future<void> _toggleBiometric(bool on) async {
    final l10n = AppLocalizations.of(context)!;
    final vault = context.read<VaultProvider>();
    if (!on) return vault.disableBiometric();
    if (await vault.enableBiometric() || !mounted) return;
    _snack(
      l10n.vaultNoBiometricEnrolled,
      action: SnackBarAction(label: l10n.vaultAddFingerprint, onPressed: vault.openEnrollment),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final vault = context.watch<VaultProvider>();
    final settings = context.watch<SettingsProvider>();
    final on = vault.hasPin || settings.biometricLockEnabled;
    // Brought by a backup, to a phone without a PIN to see them with.
    final hiddenAway = vault.hasPin ? 0 : context.select<NotificationProvider, int>((n) => n.hiddenApps.length);
    final fingerprints = vault.hasPin && _status != null && _status != BiometricStatus.unsupported;

    Widget icon(IconData data, bool active) => TileIcon(data, tone: active ? TileTone.active : TileTone.neutral);

    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          SwitchListTile(
            secondary: icon(Icons.lock_rounded, on),
            title: Text(l10n.vaultLockTitle),
            subtitle: Text(
              hiddenAway > 0
                  ? l10n.hiddenAppsNoPin(hiddenAway)
                  : on
                      ? l10n.vaultLockOnSubtitle
                      : l10n.vaultLockOffSubtitle,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            value: on,
            onChanged: _toggleVault,
          ),
          if (on) ...[
            ListTile(
              leading: icon(Icons.lock_clock_rounded, true),
              title: Text(l10n.vaultRelockTitle),
              subtitle: Text(
                _relockLabel(l10n, vault.relockAfter),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _chooseRelock(vault),
            ),
            ListTile(
              leading: icon(Icons.lock_outline_rounded, true),
              title: Text(l10n.vaultLockNow),
              onTap: vault.lockNow,
            ),
          ],
          if (vault.hasPin)
            ListTile(
              leading: icon(Icons.visibility_off_outlined, true),
              title: Text(l10n.hiddenAppsTitle),
              subtitle: Text(l10n.hiddenAppsSubtitle, style: Theme.of(context).textTheme.bodySmall),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _hiddenApps,
            ),
          if (vault.failures case final failures when vault.hasPin && failures.isNotEmpty)
            ListTile(
              leading: icon(Icons.gpp_maybe_outlined, false),
              title: Text(l10n.vaultFailuresTitle),
              subtitle: Text(
                l10n.vaultFailuresLast(
                  DateFormat.MMMd(Localizations.localeOf(context).toString()).add_Hm().format(failures.first),
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _showFailures(failures),
            ),
          if (vault.hasPin)
            ListTile(
              leading: icon(Icons.pin_rounded, true),
              title: Text(l10n.vaultChangePin),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _changePin,
            ),
          if (fingerprints) ...[
            SwitchListTile(
              secondary: icon(Icons.fingerprint_rounded, vault.biometricEnabled),
              title: Text(l10n.vaultFingerprintUnlock),
              value: vault.biometricEnabled,
              onChanged: _toggleBiometric,
            ),
            ListTile(
              leading: icon(Icons.add_circle_outline_rounded, false),
              title: Text(l10n.vaultManageFingerprints),
              subtitle: Text(l10n.vaultManageFingerprintsSubtitle, style: Theme.of(context).textTheme.bodySmall),
              trailing: const Icon(Icons.open_in_new_rounded, size: 18),
              onTap: vault.openEnrollment,
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Text(
              l10n.vaultExplainer,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: context.colors.onSurfaceVariant, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}
