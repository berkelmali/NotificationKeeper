// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Notification Keeper';

  @override
  String get biometricAuthReason =>
      'Verify your identity to open Notification Keeper';

  @override
  String get biometricAuthCancelled =>
      'Authentication was cancelled or failed.';

  @override
  String get biometricNotEnrolled =>
      'No fingerprint, face, or device PIN enrolled.\nGo to your phone\'s Settings → Security to add one.';

  @override
  String get biometricLockedOut =>
      'Too many failed attempts.\nWait a moment and try again.';

  @override
  String get biometricNotAvailable =>
      'Biometric hardware is not available on this device.';

  @override
  String get lockedTitle => 'LOCKED';

  @override
  String get awaitingVerification => 'AWAITING VERIFICATION...';

  @override
  String get archiveProtectedMessage =>
      'Your notification archive is protected.\nTap the button to unlock.';

  @override
  String get retryButton => 'RETRY';

  @override
  String get tapToUnlock => 'TAP TO UNLOCK';

  @override
  String get recentCodesTitle => 'Recent codes';

  @override
  String get tapToCopy => 'Tap to copy';

  @override
  String get codeCopied => 'Code copied';

  @override
  String get dashboardTitle => 'Dashboard';

  @override
  String get dashboardSubtitle => 'Your notification overview';

  @override
  String get quietHoursActiveBadge => 'Active';

  @override
  String get quietHoursBadge => 'Quiet';

  @override
  String get statTotal => 'Total';

  @override
  String get statToday => 'Today';

  @override
  String get statThisWeek => 'This week';

  @override
  String get statUnread => 'Unread';

  @override
  String get statCodesToday => 'Codes today';

  @override
  String get weeklyTrend => 'Weekly trend';

  @override
  String get activityHeatmap => 'Activity by hour';

  @override
  String get topApps => 'Top apps';

  @override
  String get recentSectionTitle => 'Recent';

  @override
  String get emptyStateTitle => 'No notifications yet';

  @override
  String get emptyStateSubtitle =>
      'Notifications will appear here once captured';

  @override
  String get archiveTitle => 'Archive';

  @override
  String get searchHint => 'Search notifications...';

  @override
  String get recentSearches => 'Recent searches';

  @override
  String get clearAction => 'Clear';

  @override
  String get dateGroupToday => 'Today';

  @override
  String get dateGroupYesterday => 'Yesterday';

  @override
  String get dateGroupThisWeek => 'This week';

  @override
  String get dateGroupLast30Days => 'Last 30 days';

  @override
  String get dateGroupOlder => 'Older';

  @override
  String get noNotificationsFound => 'No notifications found';

  @override
  String get tryDifferentSearchTerm => 'Try a different search term';

  @override
  String get capturedNotificationsAppearHere =>
      'Captured notifications will appear here';

  @override
  String get notificationDeleted => 'Notification deleted';

  @override
  String get undoAction => 'UNDO';

  @override
  String get copiedToClipboard => 'Copied to clipboard';

  @override
  String get filterByDateRange => 'Filter by date range';

  @override
  String get snoozeTooltip => 'Pause saving';

  @override
  String get snooze1Hour => 'Pause for 1 hour';

  @override
  String get snooze8Hours => 'Pause for 8 hours';

  @override
  String get snooze24Hours => 'Pause for 24 hours';

  @override
  String get cancelSnooze => 'Resume saving';

  @override
  String get statStarred => 'Starred';

  @override
  String get noNotifications => 'No notifications';

  @override
  String appUnsnoozed(String appName) {
    return '$appName is being saved again';
  }

  @override
  String appSnoozed(String appName) {
    return '$appName is paused. Nothing from it is saved meanwhile.';
  }

  @override
  String get settingsTitle => 'Settings';

  @override
  String get sectionAppearance => 'Appearance';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeLight => 'Light';

  @override
  String get themeSystem => 'System';

  @override
  String get sectionSecurity => 'Security';

  @override
  String get biometricLockTitle => 'Biometric Lock';

  @override
  String get biometricLockSubtitleOn =>
      'Fingerprint, face, or device PIN required to open the app';

  @override
  String get biometricLockSubtitleOff =>
      'Require authentication before viewing your archive';

  @override
  String get enableQuietHours => 'Quiet hours';

  @override
  String get quietHoursSubtitle =>
      'Keep everything, but hold back alerts during set hours';

  @override
  String get startTime => 'Start time';

  @override
  String get endTime => 'End time';

  @override
  String get quietHoursActiveNote =>
      'Quiet hours are on now — notifications are still kept, alerts wait';

  @override
  String get captureActiveNote => 'Notification capture is active';

  @override
  String get sectionKeywordRadar => 'Keyword radar';

  @override
  String get instantAlertsTitle => 'Instant alerts';

  @override
  String get instantAlertsSubtitle =>
      'Notify me immediately when a code or priority keyword is captured';

  @override
  String get clearOldNotificationsTitle => 'Clear old notifications';

  @override
  String get clearOldNotificationsSubtitle =>
      'Remove notifications older than a set period, right now. Starred ones stay.';

  @override
  String get automaticCleanupTitle => 'Automatic cleanup';

  @override
  String get automaticCleanupOff => 'Off — notifications are kept forever';

  @override
  String automaticCleanupOn(int days) {
    return 'Auto-deletes notifications older than $days days, checked daily';
  }

  @override
  String get exportNotificationsTitle => 'Export notifications';

  @override
  String get exportNotificationsSubtitle =>
      'Export all notifications as JSON or CSV';

  @override
  String get clearSearchHistoryTitle => 'Clear search history';

  @override
  String get clearSearchHistorySubtitle => 'Remove all saved search queries';

  @override
  String get searchHistoryCleared => 'Search history cleared';

  @override
  String get deleteAllNotificationsTitle => 'Delete all notifications';

  @override
  String get deleteAllNotificationsSubtitle =>
      'Permanently remove all stored notifications';

  @override
  String get backupNowTitle => 'Back up now';

  @override
  String get backupNowSubtitle =>
      'Save everything to a file you can store or share';

  @override
  String get restoreFromBackupTitle => 'Restore from backup';

  @override
  String get restoreFromBackupSubtitle =>
      'Add notifications and settings from a backup file';

  @override
  String get sectionService => 'Service';

  @override
  String get notificationAccessTitle => 'Notification access';

  @override
  String get notificationAccessSubtitle =>
      'Manage notification listener permission';

  @override
  String get sectionAbout => 'About';

  @override
  String versionLabel(String version) {
    return 'Version $version';
  }

  @override
  String get featureHeatmap => 'Heatmap';

  @override
  String get featureTags => 'Tags';

  @override
  String get featureCopy => 'Copy';

  @override
  String get featureAutoCleanup => 'Auto-Cleanup';

  @override
  String get sectionLanguage => 'Language';

  @override
  String get chooseCleanupPeriod =>
      'Choose how far back to keep notifications.';

  @override
  String get keep7Days => 'Keep 7 days';

  @override
  String get keep30Days => 'Keep 30 days';

  @override
  String get keep90Days => 'Keep 90 days';

  @override
  String get cancelAction => 'Cancel';

  @override
  String notificationsDeletedCount(int days) {
    return 'Notifications older than $days days deleted';
  }

  @override
  String get failedToDeleteNotifications => 'Failed to delete notifications';

  @override
  String get deleteAllQuestion => 'Delete all?';

  @override
  String get deleteAllConfirmBody =>
      'This permanently removes every stored notification, and with them how you named, merged, pinned or hid your chats. This can\'t be undone.';

  @override
  String get allNotificationsDeleted => 'All notifications deleted';

  @override
  String get failedToDelete => 'Failed to delete';

  @override
  String get deleteAllAction => 'Delete all';

  @override
  String get backupPassphraseHint =>
      'Optionally protect the backup with a passphrase. Leave blank for an unencrypted file.';

  @override
  String get passphraseOptionalLabel => 'Passphrase (optional)';

  @override
  String get createBackupAction => 'Create backup';

  @override
  String backupFailed(String error) {
    return 'Backup failed: $error';
  }

  @override
  String get selectBackupFileTitle =>
      'Select a Notification Keeper backup file';

  @override
  String get restoreExplanation =>
      'This adds the backup\'s notifications to your current archive (nothing is removed first); the ones already here are skipped. Leave the passphrase blank if this backup wasn\'t encrypted.';

  @override
  String get passphraseIfEncryptedLabel => 'Passphrase (if encrypted)';

  @override
  String restoredCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'notifications',
      one: 'notification',
    );
    return 'Restored $count $_temp0';
  }

  @override
  String get restoreFailedGeneric => 'Restore failed';

  @override
  String get restoreAction => 'Restore';

  @override
  String get chooseExportFormat => 'Choose a format to export and share.';

  @override
  String get exportFormatJson => 'JSON';

  @override
  String get exportFormatCsv => 'CSV';

  @override
  String get failedToExportNotifications => 'Failed to export notifications';

  @override
  String get automaticCleanupOffToast => 'Automatic cleanup turned off';

  @override
  String automaticCleanupOnToast(int days) {
    return 'Notifications older than $days days will be auto-deleted daily';
  }

  @override
  String get automaticCleanupExplanation =>
      'A background task checks daily and permanently deletes notifications older than this. Starred notifications are always kept.';

  @override
  String get cleanupOff => 'Off';

  @override
  String get keywordRadarExplanation =>
      'Notifications containing these words are flagged as priority so you can spot them at a glance.';

  @override
  String get keywordHint => 'e.g. urgent, invoice';

  @override
  String get addAction => 'Add';

  @override
  String get days3Short => '3 days';

  @override
  String get days7Short => '7 days';

  @override
  String get days30Short => '30 days';

  @override
  String get days90Short => '90 days';

  @override
  String get navAppsLabel => 'Apps';

  @override
  String get appsSearchHint => 'Search apps...';

  @override
  String get filterAll => 'All';

  @override
  String get filterMonitored => 'Monitored';

  @override
  String get filterOff => 'Off';

  @override
  String get selectAllAction => 'Select all';

  @override
  String get deselectAllAction => 'Deselect all';

  @override
  String get noAppsFound => 'No apps found';

  @override
  String get onboardTitle1 => 'Never miss a notification';

  @override
  String get onboardDesc1 =>
      'Notification Keeper captures and archives every notification you receive, so you can review them anytime.';

  @override
  String get onboardTitle2 => 'Complete history';

  @override
  String get onboardDesc2 =>
      'Search, filter, and organize your notification history. Find that important message you accidentally dismissed.';

  @override
  String get onboardTitle3 => 'One permission needed';

  @override
  String get onboardDesc3 =>
      'To capture notifications, we need \"Notification Access\" permission. Your data stays on-device and is never shared.';

  @override
  String get openSettingsAction => 'Open settings';

  @override
  String get iHaveEnabledIt => 'I have enabled it';

  @override
  String get nextAction => 'Next';

  @override
  String get skipAction => 'Skip';

  @override
  String get permissionStillNotEnabled =>
      'Notification access isn\'t showing as enabled yet. Make sure you switched it on for Notification Keeper in the list, then come back.';

  @override
  String get checkingPermission => 'Checking...';

  @override
  String get iosNotSupportedTitle => 'iOS not supported';

  @override
  String get iosNotSupportedBody =>
      'iOS does not allow reading notifications from other apps due to system-level restrictions. This feature is only available on Android.';

  @override
  String get justNow => 'Just now';

  @override
  String minutesAgo(int minutes) {
    return '${minutes}m ago';
  }

  @override
  String hoursAgo(int hours) {
    return '${hours}h ago';
  }

  @override
  String daysAgo(int days) {
    return '${days}d ago';
  }

  @override
  String get noTitle => 'No title';

  @override
  String get noContent => 'No content';

  @override
  String get copiedLabel => 'Copied';

  @override
  String categoryLabel(String category) {
    return 'Category: $category';
  }

  @override
  String get tagsLabel => 'Tags';

  @override
  String get starAction => 'Star';

  @override
  String get unstarAction => 'Unstar';

  @override
  String get copyAction => 'Copy';

  @override
  String get deleteAction => 'Delete';

  @override
  String get tagImportant => 'Important';

  @override
  String get tagWork => 'Work';

  @override
  String get tagPersonal => 'Personal';

  @override
  String get tagShopping => 'Shopping';

  @override
  String get tagSocial => 'Social';

  @override
  String get tagNews => 'News';

  @override
  String get tagFinance => 'Finance';

  @override
  String get tagTravel => 'Travel';

  @override
  String get addTagTitle => 'Add tag';

  @override
  String get enterTagNameHint => 'Enter tag name...';

  @override
  String get suggestionsLabel => 'Suggestions';

  @override
  String get heatmapLess => 'Less';

  @override
  String get heatmapMore => 'More';

  @override
  String heatmapPeak(String time) {
    return 'Peak: $time';
  }

  @override
  String heatmapTooltip(String time, int count) {
    return '$time: $count notifications';
  }

  @override
  String get filterTagged => 'Tagged';

  @override
  String appsMonitoredCount(int monitored, int total) {
    return '$monitored / $total monitored';
  }

  @override
  String quietHoursActiveRange(String start, String end) {
    return 'Active: $start - $end';
  }

  @override
  String quietHoursCapturedToday(int count) {
    return '$count notifications captured quietly during quiet hours today';
  }

  @override
  String get filterRecalled => 'Deleted by sender';

  @override
  String get statRecalled => 'Deleted by sender';

  @override
  String get recalledBadge => 'Deleted by sender';

  @override
  String get recalledExplanation =>
      'This message disappeared from the app\'s notification after it arrived, so its sender most likely deleted it. Your copy stays here.';

  @override
  String recalledAtLabel(String time) {
    return 'Deleted at $time';
  }

  @override
  String get recalledEmptyState => 'No sender has deleted a message yet';

  @override
  String get codeShredTitle => 'Auto-shred codes';

  @override
  String get codeShredSubtitle =>
      'Destroy captured verification codes once they expire';

  @override
  String get codeShredExplainer =>
      'A one-time code is useless a minute after it arrives but stays dangerous forever. When the window passes, the digits are wiped from the archive, from exports and from any later backup. The notification itself is kept. Only a parcel\'s delivery code stays for three days: the courier asks for it at the door.';

  @override
  String get codeShredOff => 'Keep codes';

  @override
  String codeShredMinutes(int minutes) {
    return 'After $minutes minutes';
  }

  @override
  String get codeShredHour => 'After 1 hour';

  @override
  String get codeShredDay => 'After 1 day';

  @override
  String codeShredDone(int count) {
    return '$count codes shredded';
  }

  @override
  String get codeShreddedLabel => 'Code shredded';

  @override
  String get filterPhotos => 'Photos';

  @override
  String get sectionPhotos => 'Photos and files';

  @override
  String get capturePhotosTitle => 'Keep photos from messages';

  @override
  String get capturePhotosSubtitle =>
      'A private copy stays here even if the sender deletes the message';

  @override
  String photoStorageUsage(int count, String size) {
    return '$count photos and files · $size';
  }

  @override
  String get photoPrivacyNote =>
      'Copies are stored privately on this phone. Photos are made smaller, and their location and other hidden data removed.';

  @override
  String get deleteAllPhotosTitle => 'Delete all photos and files';

  @override
  String get deleteAllPhotosBody =>
      'Every stored photo, video, voice message and document will be removed. The notifications themselves stay in the archive.';

  @override
  String get photosDeleted => 'Photos and files deleted';

  @override
  String get photoKeptAfterRecall =>
      'The sender deleted this message. The photo is still here.';

  @override
  String get sharePhoto => 'Share photo';

  @override
  String get closeAction => 'Close';

  @override
  String get showSystemApps => 'Show system apps';

  @override
  String get vaultLockedTitle => 'Vault locked';

  @override
  String get vaultEnterPin => 'Enter your vault PIN';

  @override
  String get vaultUnlock => 'Unlock';

  @override
  String vaultWrongPin(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Wrong PIN. $count attempts left',
      one: 'Wrong PIN. 1 attempt left',
    );
    return '$_temp0';
  }

  @override
  String vaultLockedOut(String time) {
    return 'Too many attempts. Try again in $time';
  }

  @override
  String get vaultForgotPin => 'Forgot PIN?';

  @override
  String get vaultForgotPinReason => 'Confirm it\'s you to set a new vault PIN';

  @override
  String get vaultBiometricChanged =>
      'The fingerprints on this phone changed since you turned on fingerprint unlock. Enter your PIN to use them again.';

  @override
  String get vaultUseFingerprint => 'Use fingerprint';

  @override
  String get vaultBiometricReason => 'Unlock Notification Keeper';

  @override
  String get deleteDigit => 'Delete';

  @override
  String get vaultSetupTitle => 'Create your vault PIN';

  @override
  String get vaultSetupSubtitle =>
      '4 to 8 digits. You will use it to open the archive.';

  @override
  String get vaultConfirmTitle => 'Enter it again';

  @override
  String get vaultPinMismatch => 'The PINs did not match. Try again.';

  @override
  String get vaultContinue => 'Continue';

  @override
  String get vaultBiometricOfferTitle => 'Unlock with fingerprint?';

  @override
  String get vaultBiometricOfferBody =>
      'Every fingerprint saved on this phone will open the vault. If someone adds a new one, the vault notices and asks for your PIN first.';

  @override
  String get vaultBiometricYes => 'Use fingerprint';

  @override
  String get vaultBiometricNo => 'PIN only';

  @override
  String get vaultNoBiometricEnrolled =>
      'No fingerprint is saved on this phone yet. Add one in Android settings, then come back.';

  @override
  String get vaultAddFingerprint => 'Add a fingerprint';

  @override
  String get vaultSetupDone => 'Vault is on';

  @override
  String get vaultLockTitle => 'Vault lock';

  @override
  String get vaultLockOnSubtitle => 'A PIN is needed to open the archive';

  @override
  String get vaultLockOffSubtitle =>
      'Anyone holding your unlocked phone can open the archive';

  @override
  String get vaultChangePin => 'Change PIN';

  @override
  String get vaultFingerprintUnlock => 'Unlock with fingerprint';

  @override
  String get vaultManageFingerprints => 'Add or manage fingerprints';

  @override
  String get vaultManageFingerprintsSubtitle =>
      'Opens Android\'s fingerprint settings. Every finger saved there unlocks the vault.';

  @override
  String get vaultExplainer =>
      'Fingerprints never leave Android\'s secure hardware: this app cannot see or store them. A forgotten PIN can be reset with the phone\'s own PIN, pattern or password, never with a fingerprint or face, so the vault is as strong as that screen lock. The archive is kept in the app\'s private storage and is not separately encrypted.';

  @override
  String get vaultConfirmPinTitle => 'Enter your current PIN';

  @override
  String get vaultPinChanged => 'PIN changed';

  @override
  String get vaultTurnedOff => 'Vault turned off';

  @override
  String get vaultUpgradeTitle => 'Add a vault PIN';

  @override
  String get vaultUpgradeBody =>
      'Your lock currently relies on the phone\'s screen lock. A PIN of the vault\'s own is stronger.';

  @override
  String get laterAction => 'Later';

  @override
  String get vaultNewPinTitle => 'Choose a new PIN';

  @override
  String get vaultUsePin => 'Use PIN';

  @override
  String get vaultFingerprintLockedOut =>
      'Too many fingerprint tries. Use your PIN.';

  @override
  String get vaultForgotBiometricsOnPhone =>
      'On this version of Android a fingerprint or face would do too, and the vault does not take those here. Remove them in the phone\'s settings, then try again.';

  @override
  String get vaultForgotNeedsScreenLock =>
      'Resetting the PIN needs your phone\'s screen lock, and this phone has none. Set one in Android settings first.';

  @override
  String get appPickerTitle => 'Pick the apps to keep';

  @override
  String get appPickerSubtitle =>
      'Chat apps and your SMS app are already ticked, so messages and codes are kept from the start. You can change this any time under Apps.';

  @override
  String get appPickerSuggested => 'Suggested';

  @override
  String get appPickerOthers => 'Other apps';

  @override
  String get appPickerSmsHint =>
      'Your SMS app - verification codes arrive here';

  @override
  String appPickerKeep(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Keep $count apps',
      one: 'Keep 1 app',
    );
    return '$_temp0';
  }

  @override
  String get appPickerNone => 'Tick at least one app';

  @override
  String get appPickerSkip => 'Skip for now';

  @override
  String get noisePopTitle => 'Pop the noise';

  @override
  String get noisePopCardSubtitle =>
      'Your noisiest apps, as bubbles. Burst them.';

  @override
  String get noisePopHint => 'Tap the bubbles';

  @override
  String noisePopPopped(int count) {
    return '$count popped';
  }

  @override
  String noisePopBubbleLabel(String app, int count) {
    return '$app: $count';
  }

  @override
  String get noisePopDoneTitle => 'All quiet!';

  @override
  String noisePopDoneBody(int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'You popped $total notifications.',
      one: 'You popped 1 notification.',
    );
    return '$_temp0';
  }

  @override
  String noisePopLoudest(String app, int count) {
    return 'Loudest: $app ($count)';
  }

  @override
  String noisePopTurnDown(String app) {
    return 'Turn down $app';
  }

  @override
  String noisePopTurnDownNote(String app) {
    return 'Opens $app\'s notification settings in Android. Turned off there, they won\'t reach the archive either.';
  }

  @override
  String get noisePopAgain => 'Play again';

  @override
  String get noisePopDone => 'Done';

  @override
  String get noisePopEmpty =>
      'Nothing to pop yet. Once notifications come in, the noisiest apps float here.';

  @override
  String get navChats => 'Chats';

  @override
  String get navNotifications => 'Notifications';

  @override
  String get chatsSearchHint => 'Search chats';

  @override
  String get chatsEmptyTitle => 'No chats yet';

  @override
  String get chatsEmptyBody =>
      'Messages from the chat apps you keep - WhatsApp, Telegram, SMS - gather here, one conversation per person.';

  @override
  String get chatsChooseApps => 'Choose apps';

  @override
  String chatsNoMatch(String query) {
    return 'No chats match \"$query\"';
  }

  @override
  String chatDeletedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count deleted',
      one: '1 deleted',
    );
    return '$_temp0';
  }

  @override
  String chatUnreadCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unread',
      one: '1 unread',
    );
    return '$_temp0';
  }

  @override
  String chatMessageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages',
      one: '1 message',
    );
    return '$_temp0';
  }

  @override
  String get chatPhoto => 'Photo';

  @override
  String get chatDeletedBySender => 'Deleted by sender';

  @override
  String chatCopyCode(String code) {
    return 'Copy $code';
  }

  @override
  String get statisticsTitle => 'Statistics';

  @override
  String get statisticsSubtitle => 'Busiest hours, days and apps';

  @override
  String statComparedYesterday(int count) {
    return '$count yesterday';
  }

  @override
  String appsTodaySummary(int today, int yesterday) {
    return '$today today · $yesterday yesterday';
  }

  @override
  String get sectionPrivacy => 'Privacy & security';

  @override
  String get sectionAlerts => 'Alerts';

  @override
  String get sectionStorage => 'Storage & backup';

  @override
  String get aboutTagline =>
      'Every notification, the codes inside it and the messages senders delete - kept on this phone, never uploaded.';

  @override
  String appsNotificationCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notifications kept',
      one: '1 notification kept',
    );
    return '$_temp0';
  }

  @override
  String get appsNothingKeptYet => 'Nothing kept yet';

  @override
  String get statTrendUp => 'More than yesterday';

  @override
  String get statTrendDown => 'Fewer than yesterday';

  @override
  String get statTrendSame => 'Same as yesterday';

  @override
  String get themeLabel => 'Theme';

  @override
  String appsKeepToggle(String app) {
    return 'Keep $app';
  }

  @override
  String activityLoudestOverall(String app, int count) {
    return 'Loudest overall: $app ($count)';
  }

  @override
  String get alertsBlockedBody =>
      'Android is blocking this app\'s notifications, so codes and deleted messages arrive without an alert.';

  @override
  String get alertsAllowAction => 'Allow';

  @override
  String restoreSkippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count were already here',
      one: '1 was already here',
    );
    return '$_temp0';
  }

  @override
  String get restoreFailFileNotFound => 'That file could not be found.';

  @override
  String get restoreFailPassphraseNeeded =>
      'This backup is encrypted. Enter its passphrase to restore it.';

  @override
  String get restoreFailWrongPassphrase =>
      'Wrong passphrase, or the file was changed or damaged.';

  @override
  String get restoreFailNotABackup =>
      'This is not a Notification Keeper backup.';

  @override
  String get restoreFailUnreadable =>
      'This backup is damaged and cannot be read.';

  @override
  String get listenerDownTitle => 'Notifications aren\'t reaching the app';

  @override
  String get listenerDownBody =>
      'Android stopped delivering notifications to Notification Keeper, so nothing new is being kept. Try again; if it keeps happening, switch notification access off and on.';

  @override
  String get listenerDownBodyXiaomi =>
      'Xiaomi stopped Notification Keeper in the background, so nothing new is being kept. In app settings, turn on Autostart and set Battery saver to No restrictions, then try again.';

  @override
  String get listenerRetryAction => 'Try again';

  @override
  String get appSettingsAction => 'App settings';

  @override
  String get keepRunningTitle => 'Keep running on Xiaomi';

  @override
  String get keepRunningBody =>
      'Turn on Autostart and set Battery saver to No restrictions in app settings. Otherwise Xiaomi stops the app in the background and notifications stop being kept.';

  @override
  String get chatSticker => 'Sticker';

  @override
  String chatDeletedAfter(String duration) {
    return 'Deleted by sender after $duration';
  }

  @override
  String durationSeconds(int count) {
    return '$count s';
  }

  @override
  String durationMinutes(int count) {
    return '$count min';
  }

  @override
  String durationHours(int count) {
    return '$count h';
  }

  @override
  String get chatSearchAction => 'Search in this chat';

  @override
  String chatSearchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages found',
      one: '1 message found',
    );
    return '$_temp0';
  }

  @override
  String chatSearchNone(String query) {
    return '\"$query\" is not in this chat';
  }

  @override
  String chatPhotoCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '1 photo',
    );
    return '$_temp0';
  }

  @override
  String get chatShareAction => 'Share as text';

  @override
  String get chatShareFailed => 'The chat could not be shared';

  @override
  String get showInChatAction => 'Show in chat';

  @override
  String openAppAction(String app) {
    return 'Open $app';
  }

  @override
  String appNotOpened(String app) {
    return '$app could not be opened. It may no longer be on this phone.';
  }

  @override
  String get markAllReadAction => 'Mark all as read';

  @override
  String markedReadCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count marked as read',
      one: '1 marked as read',
    );
    return '$_temp0';
  }

  @override
  String pausedUntil(String time) {
    return 'Paused until $time';
  }

  @override
  String get pauseExplained => 'Nothing from it is saved while it is paused.';

  @override
  String get vaultRelockTitle => 'Lock after leaving the app';

  @override
  String get vaultRelockAtOnce => 'At once';

  @override
  String vaultRelockSeconds(int count) {
    return 'After $count seconds';
  }

  @override
  String vaultRelockMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'After $count minutes',
      one: 'After 1 minute',
    );
    return '$_temp0';
  }

  @override
  String get vaultLockNow => 'Lock now';

  @override
  String chatYou(String message) {
    return 'You: $message';
  }

  @override
  String chatOwnTime(String time) {
    return 'You, $time';
  }

  @override
  String get chatEdited => 'Edited · See original';

  @override
  String chatEditedFrom(String text) {
    return 'edited, before: $text';
  }

  @override
  String get editedBadge => 'Edited';

  @override
  String get editedTitle => 'Edited by sender';

  @override
  String get editedOriginal => 'Original';

  @override
  String editedVersion(int number) {
    return 'Edit $number';
  }

  @override
  String get editedBefore => 'Before the edit';

  @override
  String get ownReplyLabel => 'Your reply from the notification';

  @override
  String get chatToLatest => 'Go to the latest message';

  @override
  String get chatArrangeAction => 'Rename, pin, merge…';

  @override
  String get chatRenameAction => 'Rename';

  @override
  String get chatRenameTitle => 'Name of this chat';

  @override
  String chatRenameHint(String title) {
    return 'Leave it empty to go back to “$title”.';
  }

  @override
  String get chatPinAction => 'Pin to the top';

  @override
  String get chatUnpinAction => 'Unpin';

  @override
  String get chatPinned => 'Pinned';

  @override
  String get chatMergeAction => 'Merge with another chat';

  @override
  String get chatMergeHint =>
      'For one person who writes from several apps or numbers';

  @override
  String chatMergeTitle(String name) {
    return 'Which chat belongs to “$name” as well?';
  }

  @override
  String chatMerged(String other, String name) {
    return '“$other” is part of “$name” now';
  }

  @override
  String get chatSeparateAction => 'Separate again';

  @override
  String chatSeparated(String name) {
    return '“$name” is separated again';
  }

  @override
  String get chatHideAction => 'Hide from the list';

  @override
  String get chatHideHint =>
      'Its messages are still saved, and a search finds them. Hidden chats are at the end of the list.';

  @override
  String get chatUnhideAction => 'Show in the list again';

  @override
  String chatHidden(String name) {
    return '“$name” is hidden now';
  }

  @override
  String chatsHiddenCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hidden chats',
      one: '1 hidden chat',
    );
    return '$_temp0';
  }

  @override
  String get chatNoneDeletedTitle => 'No deleted message seen';

  @override
  String get chatNoneDeletedBody =>
      'A message its sender deletes can only be noticed while its notification is still showing. Opening the chat in the chat app, or clearing the notification, ends that: Android says nothing about what is deleted later. The message itself stays here either way.';

  @override
  String get chatDeletedMessages => 'Deleted messages';

  @override
  String get chatLinks => 'Links';

  @override
  String get chatVideo => 'Video';

  @override
  String get fileVoice => 'Voice message';

  @override
  String get fileDocument => 'Document';

  @override
  String get filePlaying => 'Playing';

  @override
  String get fileNoApp => 'No app on this phone can open this file';

  @override
  String get fileNotSaved => 'Could not be saved. You can share it instead.';

  @override
  String filesSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files saved to the phone',
      one: 'Saved to the phone',
    );
    return '$_temp0';
  }

  @override
  String get fileSaveAction => 'Save to phone';

  @override
  String fileMatchedByTime(String name) {
    return '$name. Taken from the chat app\'s folder; matched to this message by its time, or chosen by you.';
  }

  @override
  String get galleryTitle => 'Gallery';

  @override
  String get galleryVideos => 'Videos';

  @override
  String get galleryFiles => 'Voice and documents';

  @override
  String get galleryEmpty =>
      'Nothing here yet. Photos, videos, voice messages and documents that are kept appear here.';

  @override
  String galleryDeleteTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count files?',
      one: 'Delete this file?',
    );
    return '$_temp0';
  }

  @override
  String get galleryDeleteBody =>
      'Only the photo or file is deleted. The message stays in the archive. This cannot be undone.';

  @override
  String galleryDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files deleted',
      one: '1 file deleted',
    );
    return '$_temp0';
  }

  @override
  String selectedCount(int count) {
    return '$count selected';
  }

  @override
  String missingMediaBody(String app) {
    return '$app did not put this picture or file into its notification. Pick its folder, and copies of what it downloads are kept here; what came today is looked for too.';
  }

  @override
  String get missingMediaDismiss => 'No thanks';

  @override
  String get missingMediaPick => 'Pick the folder';

  @override
  String get findMediaAction => 'Find the picture or file';

  @override
  String get findMediaHint => 'A picture or file here could not be found.';

  @override
  String get findMediaChoose =>
      'Which of these came with the message? They were downloaded after it.';

  @override
  String findMediaNothing(String app) {
    return '$app has saved nothing for this message in its folder. It may not have downloaded it yet: open it there once, then search again.';
  }

  @override
  String findMediaNoFolder(String app) {
    return '$app did not put it into the notification. If you have it on the phone, you can add it here.';
  }

  @override
  String findMediaFolder(String folder) {
    return 'Folder: $folder';
  }

  @override
  String get findMediaFailed => 'This file could not be read. Try another one.';

  @override
  String get findMediaAgain => 'Search again';

  @override
  String get findMediaOtherFolder => 'Pick another folder';

  @override
  String get findMediaFromPhone => 'Choose from the phone';

  @override
  String get downloadedMediaTitle => 'Videos, voice messages, documents';

  @override
  String get downloadedMediaSubtitle =>
      'Off. Keep a copy of what chat apps download';

  @override
  String downloadedMediaApps(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'On for $count apps',
      one: 'On for 1 app',
    );
    return '$_temp0';
  }

  @override
  String get downloadedMediaIntro =>
      'Chat apps leave videos, voice messages and documents out of their notifications, and some photos and stickers. They download them to a folder of their own. Choose that folder, and a copy is kept here as soon as something arrives, even if the sender deletes it for everyone.';

  @override
  String get downloadedMediaNoApps =>
      'No chat app was found that keeps its downloads where another app may read them.';

  @override
  String get downloadedMediaOff => 'Off';

  @override
  String get downloadedMediaOn => 'On. Everything it downloads is kept';

  @override
  String get downloadedMediaLost =>
      'The folder can no longer be read. Turn this on again.';

  @override
  String get downloadedMediaStepFolder =>
      'Android\'s folder picker opens at the app\'s own folder. Tap “Use this folder”, then “Allow”.';

  @override
  String get downloadedMediaStepAuto =>
      'Only what is downloaded can be kept. Turn on automatic download in the chat app. In WhatsApp it is under Settings > Storage and data.';

  @override
  String get downloadedMediaStepTime =>
      'A file is matched to its message by its time. If two chats get one at the same moment, they can be mixed up.';

  @override
  String get downloadedMediaStepPrivate =>
      'Nothing else on the phone can be read, and nothing leaves it. What you send yourself is left out.';

  @override
  String get mediaLimitTitle => 'Storage limit for photos and files';

  @override
  String get mediaLimitBody =>
      'When it is reached, the oldest go first. What is starred or was deleted by its sender stays, and so do the messages.';

  @override
  String get mediaLimitNone => 'No limit';

  @override
  String get deleteAllPhotosSubtitle => 'The messages stay';

  @override
  String get shareAction => 'Share';

  @override
  String get sectionNoise => 'Less noise';

  @override
  String get rulesTitle => 'Rules';

  @override
  String get rulesSubtitle =>
      'Clear, hold back, star or tag certain notifications';

  @override
  String get rulesIntro =>
      'A rule does something with every notification it fits, as soon as it arrives. A notification with a verification code is never cleared or left out, and neither is one with a keyword you follow.';

  @override
  String get rulesEmpty =>
      'No rules yet. Start with one of these, or make your own.';

  @override
  String get ruleNew => 'New rule';

  @override
  String get ruleEdit => 'Edit rule';

  @override
  String get ruleSave => 'Save';

  @override
  String get ruleName => 'Name (optional)';

  @override
  String get ruleWhen => 'When a notification…';

  @override
  String get ruleThen => '…then';

  @override
  String get ruleApps => 'is from one of these apps';

  @override
  String get ruleAnyApp => 'Any app';

  @override
  String get ruleWords => 'says one of these words';

  @override
  String get ruleWordsHint => 'Add a word';

  @override
  String get ruleWordsHelp => '“kargo” also finds “kargonuz” and “kargoya”';

  @override
  String get ruleTime => 'arrives between';

  @override
  String get ruleAnyTime => 'At any time';

  @override
  String get ruleTag => 'and add this tag (optional)';

  @override
  String get ruleTagNeeded => 'and add this tag';

  @override
  String get ruleActionTag => 'Only add a tag';

  @override
  String get ruleActionTagHelp => 'It stays where it is.';

  @override
  String get ruleActionStar => 'Star it';

  @override
  String get ruleActionStarHelp => 'Starred ones are never cleaned up.';

  @override
  String get ruleActionAlert => 'Always alert me';

  @override
  String get ruleActionAlertHelp => 'In quiet hours too.';

  @override
  String get ruleActionSweep =>
      'Keep it, and clear it from the phone\'s notifications';

  @override
  String get ruleActionSweepHelp =>
      'It is only here then. If its sender deletes it later, that can no longer be noticed.';

  @override
  String get ruleActionDigest => 'Hold it back for the digest';

  @override
  String get ruleActionDigestHelp =>
      'Kept and cleared, then listed with the others at the times you choose.';

  @override
  String get ruleActionDiscard => 'Do not keep it';

  @override
  String get ruleActionDiscardHelp =>
      'It stays in the phone\'s notifications, but never gets into the archive. This cannot be undone.';

  @override
  String ruleFits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Fits $count notifications in the archive',
      one: 'Fits 1 notification in the archive',
      zero: 'Fits none of what is in the archive',
    );
    return '$_temp0';
  }

  @override
  String get ruleNeedsMore => 'Choose an app, a word or a time';

  @override
  String get ruleNeedsTag => 'Write the tag to add';

  @override
  String get ruleDelete => 'Delete rule';

  @override
  String get ruleDeleted => 'Rule deleted';

  @override
  String get ruleTemplateCargo => 'Deliveries';

  @override
  String get ruleTemplateAds => 'Offers and ads';

  @override
  String get ruleTemplateMoney => 'Spending';

  @override
  String get ruleTemplateNight => 'Nights';

  @override
  String get ruleTemplateCargoWords =>
      'delivery,courier,shipment,parcel,package';

  @override
  String get ruleTemplateAdsWords => 'sale,discount,offer,deal,coupon';

  @override
  String get ruleTemplateMoneyWords => 'spent,purchase,payment,transaction';

  @override
  String get ruleTemplateCargoTag => 'delivery';

  @override
  String get ruleTemplateMoneyTag => 'spending';

  @override
  String get digestTitle => 'Digest';

  @override
  String get digestSubtitle => 'What rules held back, a few times a day';

  @override
  String get digestTimesTitle => 'Given at';

  @override
  String get digestAddTime => 'Add a time';

  @override
  String get digestWaiting => 'Waiting for the next digest';

  @override
  String get digestEmpty =>
      'Nothing was held back. Make a rule that holds notifications back, and they are listed here a few times a day instead of ringing one by one.';

  @override
  String get digestMakeRule => 'Go to the rules';

  @override
  String get remindMeAction => 'Remind me';

  @override
  String remindAtLabel(String time) {
    return 'Reminder: $time';
  }

  @override
  String get remindCancel => 'Cancel the reminder';

  @override
  String get remindHalfHour => 'In 30 minutes';

  @override
  String get remindTwoHours => 'In 2 hours';

  @override
  String get remindTonight => 'Tonight at 20:00';

  @override
  String get remindTomorrow => 'Tomorrow at 09:00';

  @override
  String get remindPick => 'Pick a time';

  @override
  String get filterReminders => 'Reminders';

  @override
  String get captureLogTitle => 'Why was it not kept?';

  @override
  String get captureLogSubtitle =>
      'The connection, a test, and what became of the last notifications';

  @override
  String get captureLogIntro =>
      'The last 200 notifications this app was told about, without their text. It is not stored: it starts over when the app does. One that is missing here never reached the app.';

  @override
  String get captureLogEmpty => 'Nothing has arrived since the app started.';

  @override
  String get captureKept => 'Kept';

  @override
  String get captureKnown => 'Already in the archive';

  @override
  String get captureNotMonitored =>
      'Not kept: this app is switched off under Apps';

  @override
  String get capturePaused => 'Not kept: this app is paused';

  @override
  String get captureOngoing =>
      'Not kept: something in progress, such as a call or a download';

  @override
  String get captureSummary => 'Not kept: only the heading of a group';

  @override
  String get capturePlayer => 'Not kept: a music player\'s controls';

  @override
  String get captureEmpty => 'Not kept: it had no text';

  @override
  String get captureDiscarded => 'Not kept: one of your rules says so';

  @override
  String get captureSwept =>
      'Cleared from the phone\'s notifications by a rule';

  @override
  String get searchFilters =>
      'app: from: is:unread is:starred is:deleted has:photo has:voice has:link has:code before: after:';

  @override
  String get pickedLabel => 'Selected';

  @override
  String get copyTextAction => 'Copy text';

  @override
  String get markUnreadAction => 'Mark as unread';

  @override
  String selectionDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notifications deleted',
      one: '1 notification deleted',
    );
    return '$_temp0';
  }

  @override
  String get shredAllAction => 'Destroy all codes now';

  @override
  String shredAllTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Destroy $count codes?',
      one: 'Destroy 1 code?',
    );
    return '$_temp0';
  }

  @override
  String get shredAllBody =>
      'The digits are removed from the archive for good. The messages stay.';

  @override
  String get shredAllDone => 'Codes destroyed';

  @override
  String codeMinutesLeft(int minutes) {
    return '$minutes min left';
  }

  @override
  String get replyHint => 'Reply';

  @override
  String get replySend => 'Send';

  @override
  String get replyFailed =>
      'Not sent: the notification is gone. Open the chat to answer.';

  @override
  String weekHeatmapTitle(int days) {
    return 'The week, over the last $days days';
  }

  @override
  String weekHeatmapPeak(String day, String hour) {
    return 'Busiest: $day at $hour';
  }

  @override
  String get weekHeatmapEmpty => 'Nothing in the last 30 days.';

  @override
  String get blackThemeTitle => 'True black';

  @override
  String get blackThemeSubtitle =>
      'For the dark theme. Saves power on OLED screens.';

  @override
  String get wallpaperColorTitle => 'Colours from the wallpaper';

  @override
  String get wallpaperColorSubtitle => 'Instead of the app\'s own indigo';

  @override
  String get clearClipboardTitle => 'Empty the clipboard after a code';

  @override
  String get clearClipboardSubtitle =>
      'A minute after a code was copied. Android does not let the app see what is on the clipboard by then, so something copied since goes too.';

  @override
  String get keepRunningSamsung =>
      'In app settings, open Battery and choose Unrestricted. Then add the app to “Never sleeping apps” under Settings > Battery > Background usage limits. Otherwise the phone may put it to sleep and notifications stop being kept.';

  @override
  String get keepRunningHuawei =>
      'In the phone\'s settings, open Apps > App launch, switch off automatic management for Notification Keeper, and allow Auto-launch and Run in background. Otherwise the phone may stop it and notifications stop being kept.';

  @override
  String get keepRunningOppo =>
      'In app settings, open Battery usage and allow background activity and auto-launch. Otherwise the phone may stop the app and notifications stop being kept.';

  @override
  String get keepRunningVivo =>
      'In the phone\'s settings, allow Autostart for Notification Keeper, and high background power use under Battery. Otherwise the phone may stop it and notifications stop being kept.';

  @override
  String get listenerDownBodyMaker =>
      'The phone stopped Notification Keeper in the background, so nothing new is being kept.';

  @override
  String get appDeleteAllAction => 'Delete all from this app';

  @override
  String appDeleteAllTitle(String app) {
    return 'Delete everything from $app?';
  }

  @override
  String appDeleteAllBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notifications go for good, with their photos and files.',
      one: '1 notification goes for good, with what it brought.',
    );
    return '$_temp0 New ones are still kept.';
  }

  @override
  String get linkNotOpened => 'No app for it here, so it was copied.';

  @override
  String get sectionCards => 'Put together for you';

  @override
  String get parcelsTitle => 'Parcels';

  @override
  String get parcelsSubtitle =>
      'What carriers write about a parcel, in one row at the top of Notifications';

  @override
  String get parcelPreparing => 'Being prepared';

  @override
  String get parcelShipped => 'On its way';

  @override
  String get parcelOutForDelivery => 'Out for delivery';

  @override
  String get parcelNotDelivered => 'Not delivered';

  @override
  String get parcelDelivered => 'Delivered';

  @override
  String parcelCode(String code) {
    return 'Code for the courier: $code';
  }

  @override
  String get parcelCopyNumber => 'Copy the tracking number';

  @override
  String showAllCount(int count) {
    return 'Show all $count';
  }

  @override
  String get showLessAction => 'Show fewer';

  @override
  String get spendingTitle => 'Spending';

  @override
  String get spendingSubtitle =>
      'This month\'s total from your banks\' notifications, in Statistics';

  @override
  String get spendingNone => 'No spending seen this month.';

  @override
  String spendingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments this month',
      one: '1 payment this month',
    );
    return '$_temp0';
  }

  @override
  String spendingLastMonth(String sum) {
    return 'Last month: $sum';
  }

  @override
  String get spendingNote =>
      'Read from notifications, on this phone only. A payment your bank does not write about is missing here, so your statement is what counts.';

  @override
  String get hiddenAppsTitle => 'Hidden apps';

  @override
  String get hiddenAppsSubtitle => 'Shown nowhere until you enter the PIN';

  @override
  String get hiddenAppsIntro =>
      'What these apps send is kept, but it is not in Chats, Notifications, Statistics, the gallery, a search, the widgets or an export. Alerts say only that something came.';

  @override
  String get hiddenAppsShow => 'Show them for now';

  @override
  String get hiddenAppsShowSubtitle =>
      'Until you leave the app or lock the vault';

  @override
  String get hiddenAppsLimits =>
      'The phone itself still shows their notifications; that is up to Android\'s settings. A backup has them in it, and restoring it keeps them hidden. Turning the vault off shows them again.';

  @override
  String hiddenAppsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count apps are hidden',
      one: '1 app is hidden',
    );
    return '$_temp0';
  }

  @override
  String hiddenAppsNoPin(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count apps are hidden. Set up the vault to see them.',
      one: '1 app is hidden. Set up the vault to see it.',
    );
    return '$_temp0';
  }

  @override
  String get vaultSetUpAction => 'Set up';

  @override
  String get vaultFailuresTitle => 'Wrong PINs';

  @override
  String vaultFailuresLast(String time) {
    return 'Last one: $time';
  }

  @override
  String vaultWrongPins(int count, String time) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'A wrong PIN was entered $count times since you were last here, last on $time',
      one: 'A wrong PIN was entered since you were last here: $time',
    );
    return '$_temp0';
  }

  @override
  String get autoBackupTitle => 'Automatic backup';

  @override
  String get autoBackupSubtitle => 'Encrypted, into a folder you choose';

  @override
  String get autoBackupIntro =>
      'Writes the whole archive into a folder you choose, without the app being open. The backup itself is never sent anywhere: to have a copy elsewhere, choose a folder that your cloud or computer app keeps in step.';

  @override
  String get autoBackupNote =>
      'The last five are kept, older ones are deleted. Restore one with “Restore from backup”.';

  @override
  String get autoBackupPassword => 'Password';

  @override
  String get autoBackupPasswordAgain => 'The same again';

  @override
  String get autoBackupPasswordNote =>
      'Write it down: without it nobody can open the backup, not even you.';

  @override
  String autoBackupPasswordShort(int count) {
    return 'At least $count characters';
  }

  @override
  String get autoBackupPasswordDiffers => 'The two are not the same';

  @override
  String get showPassword => 'Show the password';

  @override
  String get hidePassword => 'Hide the password';

  @override
  String get autoBackupDaily => 'Daily';

  @override
  String get autoBackupWeekly => 'Weekly';

  @override
  String get autoBackupMonthly => 'Monthly';

  @override
  String get autoBackupStart => 'Choose a folder and start';

  @override
  String get autoBackupDone => 'Backup written';

  @override
  String get autoBackupFolderFailed =>
      'The folder could not be written to. Choose another one.';

  @override
  String get autoBackupOn => 'On';

  @override
  String get autoBackupFailed => 'The last backup could not be written';

  @override
  String autoBackupLast(String time, String size) {
    return 'Last one: $time, $size';
  }

  @override
  String autoBackupFolder(String name) {
    return 'Folder: $name';
  }

  @override
  String get autoBackupNowSubtitle =>
      'Into the same folder, with the same password';

  @override
  String get autoBackupChange => 'Change the folder or the password';

  @override
  String get autoBackupChangeSubtitle =>
      'The backups there now keep the old password';

  @override
  String get autoBackupStop => 'Stop the automatic backup';

  @override
  String get autoBackupStopped => 'Off. The backups in the folder stay there.';

  @override
  String get notificationsBlockedTitle => 'Notifications are blocked';

  @override
  String get notificationsBlockedBody =>
      'Android does not let this app show notifications, so reminders and the digest cannot appear. They wait until you allow it.';

  @override
  String get deleteFailed => 'Not deleted: something went wrong';

  @override
  String get bridgeTitle => 'Device Bridge';

  @override
  String get bridgeSubtitle => 'See on this phone what arrives on another one';

  @override
  String bridgePairedWith(String name) {
    return 'Paired with $name';
  }

  @override
  String get bridgeIntro =>
      'Leave a phone at home and see its notifications, SMS codes and calls on the one you carry.';

  @override
  String get bridgePrivacy =>
      'Everything is encrypted on the phone before it is sent. The server sees neither what it says, nor the app, nor what the phones are called.';

  @override
  String get bridgeNotSetUp =>
      'The bridge is off in this build: it was made without a server. How to build it with a free Supabase project of your own is in supabase/README.md.';

  @override
  String get bridgeOffline =>
      'The server cannot be reached. Trying again on its own.';

  @override
  String get bridgeFailed => 'Something went wrong. Try again.';

  @override
  String get bridgeThisPhone => 'This phone';

  @override
  String get bridgeOtherPhone => 'The other phone';

  @override
  String get bridgeNameLabel => 'Name of this phone';

  @override
  String get bridgeNameHint => 'e.g. Phone at home';

  @override
  String get bridgeRoleSends => 'Sends';

  @override
  String get bridgeRoleReceives => 'Receives';

  @override
  String get bridgeRoleBoth => 'Both';

  @override
  String get bridgeRoleSendsNote =>
      'What arrives here goes to the other phone.';

  @override
  String get bridgeRoleReceivesNote => 'Shows what arrives on the other phone.';

  @override
  String get bridgeRoleBothNote =>
      'The two phones send each other what arrives.';

  @override
  String get bridgePairNote =>
      'Show the code on one phone and enter it on the other. An iPhone can only receive, with the code shown here: Apple lets no app read SMS or the notifications of others.';

  @override
  String get bridgeShowCode => 'Show a code';

  @override
  String get bridgeEnterCode => 'Enter a code';

  @override
  String get bridgeCodeField => '6-digit code';

  @override
  String get bridgeConnect => 'Connect';

  @override
  String get bridgeCodeTitle => 'Enter this code on the other phone';

  @override
  String bridgeCodeLeft(String time) {
    return 'Valid for another $time';
  }

  @override
  String get bridgeConnecting => 'The phones are finding each other…';

  @override
  String get bridgeCompareTitle => 'Do both screens show this number?';

  @override
  String get bridgeCompareBody =>
      'If they do, nobody is in between. If not, do not pair: somebody may be reading along.';

  @override
  String get bridgeSame => 'Yes, the same';

  @override
  String get bridgeDifferent => 'No, different';

  @override
  String get bridgeConfirmed => 'Now confirm on the other phone too.';

  @override
  String get bridgeWrongCode => 'That code is wrong or no longer valid.';

  @override
  String get bridgeTooMany =>
      'Too many tries. Wait ten minutes, then try again.';

  @override
  String get bridgeExpired => 'The time ran out. Start again.';

  @override
  String get bridgeEnded => 'The other phone ended the pairing.';

  @override
  String get bridgeTampered =>
      'The keys do not match, so nothing was paired. Start again on a network you trust.';

  @override
  String bridgeSeen(String when) {
    return 'Last heard of: $when';
  }

  @override
  String get bridgeSeenNever => 'Not heard of yet';

  @override
  String get bridgeSilent =>
      'Silent for over an hour. It may be off or without internet.';

  @override
  String bridgeBattery(int percent) {
    return 'Battery $percent%';
  }

  @override
  String bridgeBatteryCharging(int percent) {
    return 'Battery $percent%, charging';
  }

  @override
  String get bridgeTest => 'Send a test';

  @override
  String get bridgeTesting => 'Waiting for the other phone…';

  @override
  String get bridgeTestNote =>
      'Shows a test alert on the other phone, the way a code would arrive.';

  @override
  String get bridgeTestArrived =>
      'The test arrived. The other phone shows it now.';

  @override
  String get bridgeTestSent =>
      'The test is on the server, but the other phone has not picked it up yet. While its screen is off that can take minutes; it shows as soon as the screen turns on.';

  @override
  String get bridgeTestOffline =>
      'The test was not sent: the server cannot be reached.';

  @override
  String get bridgeWhatGoes => 'What goes from here';

  @override
  String get bridgeSms => 'SMS';

  @override
  String get bridgeSmsNote => 'With their codes, the moment they arrive';

  @override
  String get bridgeCodesOnly => 'Only those with a code';

  @override
  String get bridgeCalls => 'Calls';

  @override
  String get bridgeCallsNote => 'Ringing, missed and answered';

  @override
  String get bridgeApps => 'App notifications';

  @override
  String get bridgeAppsNone => 'None picked';

  @override
  String get bridgeAppsAll => 'All that the archive keeps';

  @override
  String bridgeAppsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count apps',
      one: '1 app',
    );
    return '$_temp0';
  }

  @override
  String bridgeAppsAllBut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'All but $count apps',
      one: 'All but 1 app',
    );
    return '$_temp0';
  }

  @override
  String get bridgeAppsIntro =>
      'Only apps that the archive keeps are listed: switch others on in the Apps tab first.';

  @override
  String get bridgeAppsOnly => 'Only these';

  @override
  String get bridgeAppsExcept => 'All but these';

  @override
  String get bridgeAppsHidden =>
      'Apps hidden behind the PIN are not listed here, and only go if they were picked while shown.';

  @override
  String get bridgePermissions => 'Permissions it needs';

  @override
  String get bridgeSmsPermission =>
      'Without it, codes come from the SMS app\'s notification, where Android may hide them.';

  @override
  String get bridgeCallsPermission => 'To tell of calls, and who is calling.';

  @override
  String get bridgeContacts => 'Contacts';

  @override
  String get bridgeContactsPermission => 'For a name in place of the number.';

  @override
  String get bridgeBatteryPermission => 'Run in the background';

  @override
  String get bridgeBatteryPermissionNote =>
      'Or Android may stop the bridge after a while.';

  @override
  String get bridgeAlertsPermission => 'Notifications';

  @override
  String get bridgeAlertsPermissionNote =>
      'Without it nothing is shown when something arrives.';

  @override
  String get bridgeRestricted =>
      'Greyed out? In the app\'s settings, open ⋮ and choose “Allow restricted settings”.';

  @override
  String get bridgeUnpair => 'Unpair';

  @override
  String get bridgeUnpairQuestion => 'Unpair the phones?';

  @override
  String get bridgeUnpairBody =>
      'The keys are deleted here at once; the other phone finds out when it next connects. What has already arrived stays.';

  @override
  String get filterRemote => 'Other phone';

  @override
  String fromDevice(String name) {
    return 'From $name';
  }

  @override
  String get titleOnlyTitle => 'Keep only the title';

  @override
  String get titleOnlySubtitle =>
      'No text, photo, file or code of its notifications is stored. What is here already stays.';

  @override
  String get appRetentionTitle => 'Keep for';

  @override
  String get appRetentionExplained =>
      'Older notifications of this app are deleted in the daily cleanup. Starred ones and those with a reminder stay.';

  @override
  String get keepForever => 'Forever';

  @override
  String get blockScreenshotsTitle => 'Block screenshots';

  @override
  String get blockScreenshotsSubtitle =>
      'No screenshots or screen recordings of this app, and nothing of it among the recent apps';

  @override
  String get backupFilesTitle => 'Photos and files too';

  @override
  String get autoBackupFilesNote =>
      'Each of the last five backups then takes up that much more room.';

  @override
  String get backupWorking => 'Writing the backup…';

  @override
  String get restoreWorking => 'Restoring…';

  @override
  String get backupNoRoom =>
      'Not enough free space on the phone for a backup with photos and files.';

  @override
  String get readingRest => 'Reading older notifications';

  @override
  String get noText => 'No text';

  @override
  String keepDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String appRetentionLikeAll(String period) {
    return 'As for all apps ($period)';
  }

  @override
  String backupFilesSize(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0, $size';
  }

  @override
  String restoredFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos and files',
      one: '1 photo or file',
    );
    return '$_temp0 restored';
  }

  @override
  String restoreFilesMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0 could not be restored';
  }

  @override
  String get bridgeIdle =>
      'With these roles nothing goes between the phones: one has to send and the other to receive.';

  @override
  String get bridgeEditSelf => 'Name and role';

  @override
  String get bridgeStartAgain => 'Start again';

  @override
  String get bridgeSave => 'Save';

  @override
  String get bridgeCodeIncomplete => 'Enter all 6 digits';

  @override
  String get bridgeAppsEmpty =>
      'No app is kept yet. Switch some on in the Apps tab first.';

  @override
  String healthWeek(String percent) {
    return 'Connection over the last 7 days: $percent';
  }

  @override
  String healthSince(String date, String percent) {
    return 'Connection since $date: $percent';
  }

  @override
  String get healthNoGaps => 'No interruptions. Android delivered all along.';

  @override
  String get healthGaps =>
      'Interrupted, the latest first. What was still in the shade afterwards was kept then.';

  @override
  String healthGapNow(String from) {
    return '$from – now';
  }

  @override
  String healthMoreGaps(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'and $count earlier ones',
      one: 'and 1 earlier one',
    );
    return '$_temp0';
  }

  @override
  String healthHoursMinutes(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String get selfTestAction => 'Send a test notification';

  @override
  String selfTestArrived(String seconds) {
    return 'It arrived after $seconds s: Android delivers notifications to this app.';
  }

  @override
  String get selfTestLost =>
      'It did not arrive: Android is not delivering notifications to this app.';

  @override
  String get selfTestNoAccess =>
      'Notification access is off, so nothing reaches this app.';

  @override
  String get selfTestNotAllowed =>
      'This app is not allowed to show notifications, so it cannot send itself one. Those of other apps are kept all the same.';
}
