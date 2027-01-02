import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('tr'),
  ];

  /// The app's name, shown in the OS task switcher etc.
  ///
  /// In en, this message translates to:
  /// **'Notification Keeper'**
  String get appTitle;

  /// No description provided for @biometricAuthReason.
  ///
  /// In en, this message translates to:
  /// **'Verify your identity to open Notification Keeper'**
  String get biometricAuthReason;

  /// No description provided for @biometricAuthCancelled.
  ///
  /// In en, this message translates to:
  /// **'Authentication was cancelled or failed.'**
  String get biometricAuthCancelled;

  /// No description provided for @biometricNotEnrolled.
  ///
  /// In en, this message translates to:
  /// **'No fingerprint, face, or device PIN enrolled.\nGo to your phone\'s Settings → Security to add one.'**
  String get biometricNotEnrolled;

  /// No description provided for @biometricLockedOut.
  ///
  /// In en, this message translates to:
  /// **'Too many failed attempts.\nWait a moment and try again.'**
  String get biometricLockedOut;

  /// No description provided for @biometricNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Biometric hardware is not available on this device.'**
  String get biometricNotAvailable;

  /// No description provided for @lockedTitle.
  ///
  /// In en, this message translates to:
  /// **'LOCKED'**
  String get lockedTitle;

  /// No description provided for @awaitingVerification.
  ///
  /// In en, this message translates to:
  /// **'AWAITING VERIFICATION...'**
  String get awaitingVerification;

  /// No description provided for @archiveProtectedMessage.
  ///
  /// In en, this message translates to:
  /// **'Your notification archive is protected.\nTap the button to unlock.'**
  String get archiveProtectedMessage;

  /// No description provided for @retryButton.
  ///
  /// In en, this message translates to:
  /// **'RETRY'**
  String get retryButton;

  /// No description provided for @tapToUnlock.
  ///
  /// In en, this message translates to:
  /// **'TAP TO UNLOCK'**
  String get tapToUnlock;

  /// No description provided for @recentCodesTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent codes'**
  String get recentCodesTitle;

  /// No description provided for @tapToCopy.
  ///
  /// In en, this message translates to:
  /// **'Tap to copy'**
  String get tapToCopy;

  /// No description provided for @codeCopied.
  ///
  /// In en, this message translates to:
  /// **'Code copied'**
  String get codeCopied;

  /// No description provided for @dashboardTitle.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboardTitle;

  /// No description provided for @dashboardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your notification overview'**
  String get dashboardSubtitle;

  /// No description provided for @quietHoursActiveBadge.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get quietHoursActiveBadge;

  /// No description provided for @quietHoursBadge.
  ///
  /// In en, this message translates to:
  /// **'Quiet'**
  String get quietHoursBadge;

  /// No description provided for @statTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get statTotal;

  /// No description provided for @statToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get statToday;

  /// No description provided for @statThisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get statThisWeek;

  /// No description provided for @statUnread.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get statUnread;

  /// No description provided for @statCodesToday.
  ///
  /// In en, this message translates to:
  /// **'Codes today'**
  String get statCodesToday;

  /// No description provided for @weeklyTrend.
  ///
  /// In en, this message translates to:
  /// **'Weekly trend'**
  String get weeklyTrend;

  /// No description provided for @activityHeatmap.
  ///
  /// In en, this message translates to:
  /// **'Activity by hour'**
  String get activityHeatmap;

  /// No description provided for @topApps.
  ///
  /// In en, this message translates to:
  /// **'Top apps'**
  String get topApps;

  /// No description provided for @recentSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get recentSectionTitle;

  /// No description provided for @emptyStateTitle.
  ///
  /// In en, this message translates to:
  /// **'No notifications yet'**
  String get emptyStateTitle;

  /// No description provided for @emptyStateSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications will appear here once captured'**
  String get emptyStateSubtitle;

  /// No description provided for @archiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archiveTitle;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search notifications...'**
  String get searchHint;

  /// No description provided for @recentSearches.
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get recentSearches;

  /// No description provided for @clearAction.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearAction;

  /// No description provided for @dateGroupToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get dateGroupToday;

  /// No description provided for @dateGroupYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get dateGroupYesterday;

  /// No description provided for @dateGroupThisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get dateGroupThisWeek;

  /// No description provided for @dateGroupLast30Days.
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get dateGroupLast30Days;

  /// No description provided for @dateGroupOlder.
  ///
  /// In en, this message translates to:
  /// **'Older'**
  String get dateGroupOlder;

  /// No description provided for @noNotificationsFound.
  ///
  /// In en, this message translates to:
  /// **'No notifications found'**
  String get noNotificationsFound;

  /// No description provided for @tryDifferentSearchTerm.
  ///
  /// In en, this message translates to:
  /// **'Try a different search term'**
  String get tryDifferentSearchTerm;

  /// No description provided for @capturedNotificationsAppearHere.
  ///
  /// In en, this message translates to:
  /// **'Captured notifications will appear here'**
  String get capturedNotificationsAppearHere;

  /// No description provided for @notificationDeleted.
  ///
  /// In en, this message translates to:
  /// **'Notification deleted'**
  String get notificationDeleted;

  /// No description provided for @undoAction.
  ///
  /// In en, this message translates to:
  /// **'UNDO'**
  String get undoAction;

  /// No description provided for @copiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get copiedToClipboard;

  /// No description provided for @filterByDateRange.
  ///
  /// In en, this message translates to:
  /// **'Filter by date range'**
  String get filterByDateRange;

  /// No description provided for @snoozeTooltip.
  ///
  /// In en, this message translates to:
  /// **'Pause saving'**
  String get snoozeTooltip;

  /// No description provided for @snooze1Hour.
  ///
  /// In en, this message translates to:
  /// **'Pause for 1 hour'**
  String get snooze1Hour;

  /// No description provided for @snooze8Hours.
  ///
  /// In en, this message translates to:
  /// **'Pause for 8 hours'**
  String get snooze8Hours;

  /// No description provided for @snooze24Hours.
  ///
  /// In en, this message translates to:
  /// **'Pause for 24 hours'**
  String get snooze24Hours;

  /// No description provided for @cancelSnooze.
  ///
  /// In en, this message translates to:
  /// **'Resume saving'**
  String get cancelSnooze;

  /// No description provided for @statStarred.
  ///
  /// In en, this message translates to:
  /// **'Starred'**
  String get statStarred;

  /// No description provided for @noNotifications.
  ///
  /// In en, this message translates to:
  /// **'No notifications'**
  String get noNotifications;

  /// No description provided for @appUnsnoozed.
  ///
  /// In en, this message translates to:
  /// **'{appName} is being saved again'**
  String appUnsnoozed(String appName);

  /// No description provided for @appSnoozed.
  ///
  /// In en, this message translates to:
  /// **'{appName} is paused. Nothing from it is saved meanwhile.'**
  String appSnoozed(String appName);

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @sectionAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get sectionAppearance;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @sectionSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get sectionSecurity;

  /// No description provided for @biometricLockTitle.
  ///
  /// In en, this message translates to:
  /// **'Biometric Lock'**
  String get biometricLockTitle;

  /// No description provided for @biometricLockSubtitleOn.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint, face, or device PIN required to open the app'**
  String get biometricLockSubtitleOn;

  /// No description provided for @biometricLockSubtitleOff.
  ///
  /// In en, this message translates to:
  /// **'Require authentication before viewing your archive'**
  String get biometricLockSubtitleOff;

  /// No description provided for @enableQuietHours.
  ///
  /// In en, this message translates to:
  /// **'Quiet hours'**
  String get enableQuietHours;

  /// No description provided for @quietHoursSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keep everything, but hold back alerts during set hours'**
  String get quietHoursSubtitle;

  /// No description provided for @startTime.
  ///
  /// In en, this message translates to:
  /// **'Start time'**
  String get startTime;

  /// No description provided for @endTime.
  ///
  /// In en, this message translates to:
  /// **'End time'**
  String get endTime;

  /// No description provided for @quietHoursActiveNote.
  ///
  /// In en, this message translates to:
  /// **'Quiet hours are on now — notifications are still kept, alerts wait'**
  String get quietHoursActiveNote;

  /// No description provided for @captureActiveNote.
  ///
  /// In en, this message translates to:
  /// **'Notification capture is active'**
  String get captureActiveNote;

  /// No description provided for @sectionKeywordRadar.
  ///
  /// In en, this message translates to:
  /// **'Keyword radar'**
  String get sectionKeywordRadar;

  /// No description provided for @instantAlertsTitle.
  ///
  /// In en, this message translates to:
  /// **'Instant alerts'**
  String get instantAlertsTitle;

  /// No description provided for @instantAlertsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Notify me immediately when a code or priority keyword is captured'**
  String get instantAlertsSubtitle;

  /// No description provided for @clearOldNotificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear old notifications'**
  String get clearOldNotificationsTitle;

  /// No description provided for @clearOldNotificationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Remove notifications older than a set period, right now. Starred ones stay.'**
  String get clearOldNotificationsSubtitle;

  /// No description provided for @automaticCleanupTitle.
  ///
  /// In en, this message translates to:
  /// **'Automatic cleanup'**
  String get automaticCleanupTitle;

  /// No description provided for @automaticCleanupOff.
  ///
  /// In en, this message translates to:
  /// **'Off — notifications are kept forever'**
  String get automaticCleanupOff;

  /// No description provided for @automaticCleanupOn.
  ///
  /// In en, this message translates to:
  /// **'Auto-deletes notifications older than {days} days, checked daily'**
  String automaticCleanupOn(int days);

  /// No description provided for @exportNotificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Export notifications'**
  String get exportNotificationsTitle;

  /// No description provided for @exportNotificationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Export all notifications as JSON or CSV'**
  String get exportNotificationsSubtitle;

  /// No description provided for @clearSearchHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear search history'**
  String get clearSearchHistoryTitle;

  /// No description provided for @clearSearchHistorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Remove all saved search queries'**
  String get clearSearchHistorySubtitle;

  /// No description provided for @searchHistoryCleared.
  ///
  /// In en, this message translates to:
  /// **'Search history cleared'**
  String get searchHistoryCleared;

  /// No description provided for @deleteAllNotificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete all notifications'**
  String get deleteAllNotificationsTitle;

  /// No description provided for @deleteAllNotificationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Permanently remove all stored notifications'**
  String get deleteAllNotificationsSubtitle;

  /// No description provided for @backupNowTitle.
  ///
  /// In en, this message translates to:
  /// **'Back up now'**
  String get backupNowTitle;

  /// No description provided for @backupNowSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Save everything to a file you can store or share'**
  String get backupNowSubtitle;

  /// No description provided for @restoreFromBackupTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore from backup'**
  String get restoreFromBackupTitle;

  /// No description provided for @restoreFromBackupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add notifications and settings from a backup file'**
  String get restoreFromBackupSubtitle;

  /// No description provided for @sectionService.
  ///
  /// In en, this message translates to:
  /// **'Service'**
  String get sectionService;

  /// No description provided for @notificationAccessTitle.
  ///
  /// In en, this message translates to:
  /// **'Notification access'**
  String get notificationAccessTitle;

  /// No description provided for @notificationAccessSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage notification listener permission'**
  String get notificationAccessSubtitle;

  /// No description provided for @sectionAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get sectionAbout;

  /// No description provided for @versionLabel.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String versionLabel(String version);

  /// No description provided for @featureHeatmap.
  ///
  /// In en, this message translates to:
  /// **'Heatmap'**
  String get featureHeatmap;

  /// No description provided for @featureTags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get featureTags;

  /// No description provided for @featureCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get featureCopy;

  /// No description provided for @featureAutoCleanup.
  ///
  /// In en, this message translates to:
  /// **'Auto-Cleanup'**
  String get featureAutoCleanup;

  /// No description provided for @sectionLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get sectionLanguage;

  /// No description provided for @chooseCleanupPeriod.
  ///
  /// In en, this message translates to:
  /// **'Choose how far back to keep notifications.'**
  String get chooseCleanupPeriod;

  /// No description provided for @keep7Days.
  ///
  /// In en, this message translates to:
  /// **'Keep 7 days'**
  String get keep7Days;

  /// No description provided for @keep30Days.
  ///
  /// In en, this message translates to:
  /// **'Keep 30 days'**
  String get keep30Days;

  /// No description provided for @keep90Days.
  ///
  /// In en, this message translates to:
  /// **'Keep 90 days'**
  String get keep90Days;

  /// No description provided for @cancelAction.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelAction;

  /// No description provided for @notificationsDeletedCount.
  ///
  /// In en, this message translates to:
  /// **'Notifications older than {days} days deleted'**
  String notificationsDeletedCount(int days);

  /// No description provided for @failedToDeleteNotifications.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete notifications'**
  String get failedToDeleteNotifications;

  /// No description provided for @deleteAllQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete all?'**
  String get deleteAllQuestion;

  /// No description provided for @deleteAllConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This permanently removes every stored notification, and with them how you named, merged, pinned or hid your chats. This can\'t be undone.'**
  String get deleteAllConfirmBody;

  /// No description provided for @allNotificationsDeleted.
  ///
  /// In en, this message translates to:
  /// **'All notifications deleted'**
  String get allNotificationsDeleted;

  /// No description provided for @failedToDelete.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete'**
  String get failedToDelete;

  /// No description provided for @deleteAllAction.
  ///
  /// In en, this message translates to:
  /// **'Delete all'**
  String get deleteAllAction;

  /// No description provided for @backupPassphraseHint.
  ///
  /// In en, this message translates to:
  /// **'Optionally protect the backup with a passphrase. Leave blank for an unencrypted file.'**
  String get backupPassphraseHint;

  /// No description provided for @passphraseOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Passphrase (optional)'**
  String get passphraseOptionalLabel;

  /// No description provided for @createBackupAction.
  ///
  /// In en, this message translates to:
  /// **'Create backup'**
  String get createBackupAction;

  /// No description provided for @backupFailed.
  ///
  /// In en, this message translates to:
  /// **'Backup failed: {error}'**
  String backupFailed(String error);

  /// No description provided for @selectBackupFileTitle.
  ///
  /// In en, this message translates to:
  /// **'Select a Notification Keeper backup file'**
  String get selectBackupFileTitle;

  /// No description provided for @restoreExplanation.
  ///
  /// In en, this message translates to:
  /// **'This adds the backup\'s notifications to your current archive (nothing is removed first); the ones already here are skipped. Leave the passphrase blank if this backup wasn\'t encrypted.'**
  String get restoreExplanation;

  /// No description provided for @passphraseIfEncryptedLabel.
  ///
  /// In en, this message translates to:
  /// **'Passphrase (if encrypted)'**
  String get passphraseIfEncryptedLabel;

  /// No description provided for @restoredCount.
  ///
  /// In en, this message translates to:
  /// **'Restored {count} {count, plural, =1{notification} other{notifications}}'**
  String restoredCount(int count);

  /// No description provided for @restoreFailedGeneric.
  ///
  /// In en, this message translates to:
  /// **'Restore failed'**
  String get restoreFailedGeneric;

  /// No description provided for @restoreAction.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restoreAction;

  /// No description provided for @chooseExportFormat.
  ///
  /// In en, this message translates to:
  /// **'Choose a format to export and share.'**
  String get chooseExportFormat;

  /// No description provided for @exportFormatJson.
  ///
  /// In en, this message translates to:
  /// **'JSON'**
  String get exportFormatJson;

  /// No description provided for @exportFormatCsv.
  ///
  /// In en, this message translates to:
  /// **'CSV'**
  String get exportFormatCsv;

  /// No description provided for @failedToExportNotifications.
  ///
  /// In en, this message translates to:
  /// **'Failed to export notifications'**
  String get failedToExportNotifications;

  /// No description provided for @automaticCleanupOffToast.
  ///
  /// In en, this message translates to:
  /// **'Automatic cleanup turned off'**
  String get automaticCleanupOffToast;

  /// No description provided for @automaticCleanupOnToast.
  ///
  /// In en, this message translates to:
  /// **'Notifications older than {days} days will be auto-deleted daily'**
  String automaticCleanupOnToast(int days);

  /// No description provided for @automaticCleanupExplanation.
  ///
  /// In en, this message translates to:
  /// **'A background task checks daily and permanently deletes notifications older than this. Starred notifications are always kept.'**
  String get automaticCleanupExplanation;

  /// No description provided for @cleanupOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get cleanupOff;

  /// No description provided for @keywordRadarExplanation.
  ///
  /// In en, this message translates to:
  /// **'Notifications containing these words are flagged as priority so you can spot them at a glance.'**
  String get keywordRadarExplanation;

  /// No description provided for @keywordHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. urgent, invoice'**
  String get keywordHint;

  /// No description provided for @addAction.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addAction;

  /// No description provided for @days3Short.
  ///
  /// In en, this message translates to:
  /// **'3 days'**
  String get days3Short;

  /// No description provided for @days7Short.
  ///
  /// In en, this message translates to:
  /// **'7 days'**
  String get days7Short;

  /// No description provided for @days30Short.
  ///
  /// In en, this message translates to:
  /// **'30 days'**
  String get days30Short;

  /// No description provided for @days90Short.
  ///
  /// In en, this message translates to:
  /// **'90 days'**
  String get days90Short;

  /// No description provided for @navAppsLabel.
  ///
  /// In en, this message translates to:
  /// **'Apps'**
  String get navAppsLabel;

  /// No description provided for @appsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search apps...'**
  String get appsSearchHint;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @filterMonitored.
  ///
  /// In en, this message translates to:
  /// **'Monitored'**
  String get filterMonitored;

  /// No description provided for @filterOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get filterOff;

  /// No description provided for @selectAllAction.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAllAction;

  /// No description provided for @deselectAllAction.
  ///
  /// In en, this message translates to:
  /// **'Deselect all'**
  String get deselectAllAction;

  /// No description provided for @noAppsFound.
  ///
  /// In en, this message translates to:
  /// **'No apps found'**
  String get noAppsFound;

  /// No description provided for @onboardTitle1.
  ///
  /// In en, this message translates to:
  /// **'Never miss a notification'**
  String get onboardTitle1;

  /// No description provided for @onboardDesc1.
  ///
  /// In en, this message translates to:
  /// **'Notification Keeper captures and archives every notification you receive, so you can review them anytime.'**
  String get onboardDesc1;

  /// No description provided for @onboardTitle2.
  ///
  /// In en, this message translates to:
  /// **'Complete history'**
  String get onboardTitle2;

  /// No description provided for @onboardDesc2.
  ///
  /// In en, this message translates to:
  /// **'Search, filter, and organize your notification history. Find that important message you accidentally dismissed.'**
  String get onboardDesc2;

  /// No description provided for @onboardTitle3.
  ///
  /// In en, this message translates to:
  /// **'One permission needed'**
  String get onboardTitle3;

  /// No description provided for @onboardDesc3.
  ///
  /// In en, this message translates to:
  /// **'To capture notifications, we need \"Notification Access\" permission. Your data stays on-device and is never shared.'**
  String get onboardDesc3;

  /// No description provided for @openSettingsAction.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get openSettingsAction;

  /// No description provided for @iHaveEnabledIt.
  ///
  /// In en, this message translates to:
  /// **'I have enabled it'**
  String get iHaveEnabledIt;

  /// No description provided for @nextAction.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get nextAction;

  /// No description provided for @skipAction.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skipAction;

  /// No description provided for @permissionStillNotEnabled.
  ///
  /// In en, this message translates to:
  /// **'Notification access isn\'t showing as enabled yet. Make sure you switched it on for Notification Keeper in the list, then come back.'**
  String get permissionStillNotEnabled;

  /// No description provided for @checkingPermission.
  ///
  /// In en, this message translates to:
  /// **'Checking...'**
  String get checkingPermission;

  /// No description provided for @iosNotSupportedTitle.
  ///
  /// In en, this message translates to:
  /// **'iOS not supported'**
  String get iosNotSupportedTitle;

  /// No description provided for @iosNotSupportedBody.
  ///
  /// In en, this message translates to:
  /// **'iOS does not allow reading notifications from other apps due to system-level restrictions. This feature is only available on Android.'**
  String get iosNotSupportedBody;

  /// No description provided for @justNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get justNow;

  /// No description provided for @minutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m ago'**
  String minutesAgo(int minutes);

  /// No description provided for @hoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{hours}h ago'**
  String hoursAgo(int hours);

  /// No description provided for @daysAgo.
  ///
  /// In en, this message translates to:
  /// **'{days}d ago'**
  String daysAgo(int days);

  /// No description provided for @noTitle.
  ///
  /// In en, this message translates to:
  /// **'No title'**
  String get noTitle;

  /// No description provided for @noContent.
  ///
  /// In en, this message translates to:
  /// **'No content'**
  String get noContent;

  /// No description provided for @copiedLabel.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copiedLabel;

  /// No description provided for @categoryLabel.
  ///
  /// In en, this message translates to:
  /// **'Category: {category}'**
  String categoryLabel(String category);

  /// No description provided for @tagsLabel.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tagsLabel;

  /// No description provided for @starAction.
  ///
  /// In en, this message translates to:
  /// **'Star'**
  String get starAction;

  /// No description provided for @unstarAction.
  ///
  /// In en, this message translates to:
  /// **'Unstar'**
  String get unstarAction;

  /// No description provided for @copyAction.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copyAction;

  /// No description provided for @deleteAction.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteAction;

  /// No description provided for @tagImportant.
  ///
  /// In en, this message translates to:
  /// **'Important'**
  String get tagImportant;

  /// No description provided for @tagWork.
  ///
  /// In en, this message translates to:
  /// **'Work'**
  String get tagWork;

  /// No description provided for @tagPersonal.
  ///
  /// In en, this message translates to:
  /// **'Personal'**
  String get tagPersonal;

  /// No description provided for @tagShopping.
  ///
  /// In en, this message translates to:
  /// **'Shopping'**
  String get tagShopping;

  /// No description provided for @tagSocial.
  ///
  /// In en, this message translates to:
  /// **'Social'**
  String get tagSocial;

  /// No description provided for @tagNews.
  ///
  /// In en, this message translates to:
  /// **'News'**
  String get tagNews;

  /// No description provided for @tagFinance.
  ///
  /// In en, this message translates to:
  /// **'Finance'**
  String get tagFinance;

  /// No description provided for @tagTravel.
  ///
  /// In en, this message translates to:
  /// **'Travel'**
  String get tagTravel;

  /// No description provided for @addTagTitle.
  ///
  /// In en, this message translates to:
  /// **'Add tag'**
  String get addTagTitle;

  /// No description provided for @enterTagNameHint.
  ///
  /// In en, this message translates to:
  /// **'Enter tag name...'**
  String get enterTagNameHint;

  /// No description provided for @suggestionsLabel.
  ///
  /// In en, this message translates to:
  /// **'Suggestions'**
  String get suggestionsLabel;

  /// No description provided for @heatmapLess.
  ///
  /// In en, this message translates to:
  /// **'Less'**
  String get heatmapLess;

  /// No description provided for @heatmapMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get heatmapMore;

  /// No description provided for @heatmapPeak.
  ///
  /// In en, this message translates to:
  /// **'Peak: {time}'**
  String heatmapPeak(String time);

  /// No description provided for @heatmapTooltip.
  ///
  /// In en, this message translates to:
  /// **'{time}: {count} notifications'**
  String heatmapTooltip(String time, int count);

  /// No description provided for @filterTagged.
  ///
  /// In en, this message translates to:
  /// **'Tagged'**
  String get filterTagged;

  /// No description provided for @appsMonitoredCount.
  ///
  /// In en, this message translates to:
  /// **'{monitored} / {total} monitored'**
  String appsMonitoredCount(int monitored, int total);

  /// No description provided for @quietHoursActiveRange.
  ///
  /// In en, this message translates to:
  /// **'Active: {start} - {end}'**
  String quietHoursActiveRange(String start, String end);

  /// No description provided for @quietHoursCapturedToday.
  ///
  /// In en, this message translates to:
  /// **'{count} notifications captured quietly during quiet hours today'**
  String quietHoursCapturedToday(int count);

  /// No description provided for @filterRecalled.
  ///
  /// In en, this message translates to:
  /// **'Deleted by sender'**
  String get filterRecalled;

  /// No description provided for @statRecalled.
  ///
  /// In en, this message translates to:
  /// **'Deleted by sender'**
  String get statRecalled;

  /// No description provided for @recalledBadge.
  ///
  /// In en, this message translates to:
  /// **'Deleted by sender'**
  String get recalledBadge;

  /// No description provided for @recalledExplanation.
  ///
  /// In en, this message translates to:
  /// **'This message disappeared from the app\'s notification after it arrived, so its sender most likely deleted it. Your copy stays here.'**
  String get recalledExplanation;

  /// No description provided for @recalledAtLabel.
  ///
  /// In en, this message translates to:
  /// **'Deleted at {time}'**
  String recalledAtLabel(String time);

  /// No description provided for @recalledEmptyState.
  ///
  /// In en, this message translates to:
  /// **'No sender has deleted a message yet'**
  String get recalledEmptyState;

  /// No description provided for @codeShredTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-shred codes'**
  String get codeShredTitle;

  /// No description provided for @codeShredSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Destroy captured verification codes once they expire'**
  String get codeShredSubtitle;

  /// No description provided for @codeShredExplainer.
  ///
  /// In en, this message translates to:
  /// **'A one-time code is useless a minute after it arrives but stays dangerous forever. When the window passes, the digits are wiped from the archive, from exports and from any later backup. The notification itself is kept. Only a parcel\'s delivery code stays for three days: the courier asks for it at the door.'**
  String get codeShredExplainer;

  /// No description provided for @codeShredOff.
  ///
  /// In en, this message translates to:
  /// **'Keep codes'**
  String get codeShredOff;

  /// No description provided for @codeShredMinutes.
  ///
  /// In en, this message translates to:
  /// **'After {minutes} minutes'**
  String codeShredMinutes(int minutes);

  /// No description provided for @codeShredHour.
  ///
  /// In en, this message translates to:
  /// **'After 1 hour'**
  String get codeShredHour;

  /// No description provided for @codeShredDay.
  ///
  /// In en, this message translates to:
  /// **'After 1 day'**
  String get codeShredDay;

  /// No description provided for @codeShredDone.
  ///
  /// In en, this message translates to:
  /// **'{count} codes shredded'**
  String codeShredDone(int count);

  /// No description provided for @codeShreddedLabel.
  ///
  /// In en, this message translates to:
  /// **'Code shredded'**
  String get codeShreddedLabel;

  /// No description provided for @filterPhotos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get filterPhotos;

  /// No description provided for @sectionPhotos.
  ///
  /// In en, this message translates to:
  /// **'Photos and files'**
  String get sectionPhotos;

  /// No description provided for @capturePhotosTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep photos from messages'**
  String get capturePhotosTitle;

  /// No description provided for @capturePhotosSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A private copy stays here even if the sender deletes the message'**
  String get capturePhotosSubtitle;

  /// No description provided for @photoStorageUsage.
  ///
  /// In en, this message translates to:
  /// **'{count} photos and files · {size}'**
  String photoStorageUsage(int count, String size);

  /// No description provided for @photoPrivacyNote.
  ///
  /// In en, this message translates to:
  /// **'Copies are stored privately on this phone. Photos are made smaller, and their location and other hidden data removed.'**
  String get photoPrivacyNote;

  /// No description provided for @deleteAllPhotosTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete all photos and files'**
  String get deleteAllPhotosTitle;

  /// No description provided for @deleteAllPhotosBody.
  ///
  /// In en, this message translates to:
  /// **'Every stored photo, video, voice message and document will be removed. The notifications themselves stay in the archive.'**
  String get deleteAllPhotosBody;

  /// No description provided for @photosDeleted.
  ///
  /// In en, this message translates to:
  /// **'Photos and files deleted'**
  String get photosDeleted;

  /// No description provided for @photoKeptAfterRecall.
  ///
  /// In en, this message translates to:
  /// **'The sender deleted this message. The photo is still here.'**
  String get photoKeptAfterRecall;

  /// No description provided for @sharePhoto.
  ///
  /// In en, this message translates to:
  /// **'Share photo'**
  String get sharePhoto;

  /// No description provided for @closeAction.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get closeAction;

  /// No description provided for @showSystemApps.
  ///
  /// In en, this message translates to:
  /// **'Show system apps'**
  String get showSystemApps;

  /// No description provided for @vaultLockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Vault locked'**
  String get vaultLockedTitle;

  /// No description provided for @vaultEnterPin.
  ///
  /// In en, this message translates to:
  /// **'Enter your vault PIN'**
  String get vaultEnterPin;

  /// No description provided for @vaultUnlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get vaultUnlock;

  /// No description provided for @vaultWrongPin.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Wrong PIN. 1 attempt left} other{Wrong PIN. {count} attempts left}}'**
  String vaultWrongPin(int count);

  /// No description provided for @vaultLockedOut.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again in {time}'**
  String vaultLockedOut(String time);

  /// No description provided for @vaultForgotPin.
  ///
  /// In en, this message translates to:
  /// **'Forgot PIN?'**
  String get vaultForgotPin;

  /// No description provided for @vaultForgotPinReason.
  ///
  /// In en, this message translates to:
  /// **'Confirm it\'s you to set a new vault PIN'**
  String get vaultForgotPinReason;

  /// No description provided for @vaultBiometricChanged.
  ///
  /// In en, this message translates to:
  /// **'The fingerprints on this phone changed since you turned on fingerprint unlock. Enter your PIN to use them again.'**
  String get vaultBiometricChanged;

  /// No description provided for @vaultUseFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Use fingerprint'**
  String get vaultUseFingerprint;

  /// No description provided for @vaultBiometricReason.
  ///
  /// In en, this message translates to:
  /// **'Unlock Notification Keeper'**
  String get vaultBiometricReason;

  /// No description provided for @deleteDigit.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteDigit;

  /// No description provided for @vaultSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Create your vault PIN'**
  String get vaultSetupTitle;

  /// No description provided for @vaultSetupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'4 to 8 digits. You will use it to open the archive.'**
  String get vaultSetupSubtitle;

  /// No description provided for @vaultConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter it again'**
  String get vaultConfirmTitle;

  /// No description provided for @vaultPinMismatch.
  ///
  /// In en, this message translates to:
  /// **'The PINs did not match. Try again.'**
  String get vaultPinMismatch;

  /// No description provided for @vaultContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get vaultContinue;

  /// No description provided for @vaultBiometricOfferTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock with fingerprint?'**
  String get vaultBiometricOfferTitle;

  /// No description provided for @vaultBiometricOfferBody.
  ///
  /// In en, this message translates to:
  /// **'Every fingerprint saved on this phone will open the vault. If someone adds a new one, the vault notices and asks for your PIN first.'**
  String get vaultBiometricOfferBody;

  /// No description provided for @vaultBiometricYes.
  ///
  /// In en, this message translates to:
  /// **'Use fingerprint'**
  String get vaultBiometricYes;

  /// No description provided for @vaultBiometricNo.
  ///
  /// In en, this message translates to:
  /// **'PIN only'**
  String get vaultBiometricNo;

  /// No description provided for @vaultNoBiometricEnrolled.
  ///
  /// In en, this message translates to:
  /// **'No fingerprint is saved on this phone yet. Add one in Android settings, then come back.'**
  String get vaultNoBiometricEnrolled;

  /// No description provided for @vaultAddFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Add a fingerprint'**
  String get vaultAddFingerprint;

  /// No description provided for @vaultSetupDone.
  ///
  /// In en, this message translates to:
  /// **'Vault is on'**
  String get vaultSetupDone;

  /// No description provided for @vaultLockTitle.
  ///
  /// In en, this message translates to:
  /// **'Vault lock'**
  String get vaultLockTitle;

  /// No description provided for @vaultLockOnSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A PIN is needed to open the archive'**
  String get vaultLockOnSubtitle;

  /// No description provided for @vaultLockOffSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Anyone holding your unlocked phone can open the archive'**
  String get vaultLockOffSubtitle;

  /// No description provided for @vaultChangePin.
  ///
  /// In en, this message translates to:
  /// **'Change PIN'**
  String get vaultChangePin;

  /// No description provided for @vaultFingerprintUnlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock with fingerprint'**
  String get vaultFingerprintUnlock;

  /// No description provided for @vaultManageFingerprints.
  ///
  /// In en, this message translates to:
  /// **'Add or manage fingerprints'**
  String get vaultManageFingerprints;

  /// No description provided for @vaultManageFingerprintsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Opens Android\'s fingerprint settings. Every finger saved there unlocks the vault.'**
  String get vaultManageFingerprintsSubtitle;

  /// No description provided for @vaultExplainer.
  ///
  /// In en, this message translates to:
  /// **'Fingerprints never leave Android\'s secure hardware: this app cannot see or store them. A forgotten PIN can be reset with the phone\'s own PIN, pattern or password, never with a fingerprint or face, so the vault is as strong as that screen lock. The archive is kept in the app\'s private storage and is not separately encrypted.'**
  String get vaultExplainer;

  /// No description provided for @vaultConfirmPinTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your current PIN'**
  String get vaultConfirmPinTitle;

  /// No description provided for @vaultPinChanged.
  ///
  /// In en, this message translates to:
  /// **'PIN changed'**
  String get vaultPinChanged;

  /// No description provided for @vaultTurnedOff.
  ///
  /// In en, this message translates to:
  /// **'Vault turned off'**
  String get vaultTurnedOff;

  /// No description provided for @vaultUpgradeTitle.
  ///
  /// In en, this message translates to:
  /// **'Add a vault PIN'**
  String get vaultUpgradeTitle;

  /// No description provided for @vaultUpgradeBody.
  ///
  /// In en, this message translates to:
  /// **'Your lock currently relies on the phone\'s screen lock. A PIN of the vault\'s own is stronger.'**
  String get vaultUpgradeBody;

  /// No description provided for @laterAction.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get laterAction;

  /// No description provided for @vaultNewPinTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a new PIN'**
  String get vaultNewPinTitle;

  /// No description provided for @vaultUsePin.
  ///
  /// In en, this message translates to:
  /// **'Use PIN'**
  String get vaultUsePin;

  /// No description provided for @vaultFingerprintLockedOut.
  ///
  /// In en, this message translates to:
  /// **'Too many fingerprint tries. Use your PIN.'**
  String get vaultFingerprintLockedOut;

  /// No description provided for @vaultForgotBiometricsOnPhone.
  ///
  /// In en, this message translates to:
  /// **'On this version of Android a fingerprint or face would do too, and the vault does not take those here. Remove them in the phone\'s settings, then try again.'**
  String get vaultForgotBiometricsOnPhone;

  /// No description provided for @vaultForgotNeedsScreenLock.
  ///
  /// In en, this message translates to:
  /// **'Resetting the PIN needs your phone\'s screen lock, and this phone has none. Set one in Android settings first.'**
  String get vaultForgotNeedsScreenLock;

  /// No description provided for @appPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Pick the apps to keep'**
  String get appPickerTitle;

  /// No description provided for @appPickerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Chat apps and your SMS app are already ticked, so messages and codes are kept from the start. You can change this any time under Apps.'**
  String get appPickerSubtitle;

  /// No description provided for @appPickerSuggested.
  ///
  /// In en, this message translates to:
  /// **'Suggested'**
  String get appPickerSuggested;

  /// No description provided for @appPickerOthers.
  ///
  /// In en, this message translates to:
  /// **'Other apps'**
  String get appPickerOthers;

  /// No description provided for @appPickerSmsHint.
  ///
  /// In en, this message translates to:
  /// **'Your SMS app - verification codes arrive here'**
  String get appPickerSmsHint;

  /// No description provided for @appPickerKeep.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Keep 1 app} other{Keep {count} apps}}'**
  String appPickerKeep(int count);

  /// No description provided for @appPickerNone.
  ///
  /// In en, this message translates to:
  /// **'Tick at least one app'**
  String get appPickerNone;

  /// No description provided for @appPickerSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip for now'**
  String get appPickerSkip;

  /// No description provided for @noisePopTitle.
  ///
  /// In en, this message translates to:
  /// **'Pop the noise'**
  String get noisePopTitle;

  /// No description provided for @noisePopCardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your noisiest apps, as bubbles. Burst them.'**
  String get noisePopCardSubtitle;

  /// No description provided for @noisePopHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the bubbles'**
  String get noisePopHint;

  /// No description provided for @noisePopPopped.
  ///
  /// In en, this message translates to:
  /// **'{count} popped'**
  String noisePopPopped(int count);

  /// No description provided for @noisePopBubbleLabel.
  ///
  /// In en, this message translates to:
  /// **'{app}: {count}'**
  String noisePopBubbleLabel(String app, int count);

  /// No description provided for @noisePopDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'All quiet!'**
  String get noisePopDoneTitle;

  /// No description provided for @noisePopDoneBody.
  ///
  /// In en, this message translates to:
  /// **'{total, plural, =1{You popped 1 notification.} other{You popped {total} notifications.}}'**
  String noisePopDoneBody(int total);

  /// No description provided for @noisePopLoudest.
  ///
  /// In en, this message translates to:
  /// **'Loudest: {app} ({count})'**
  String noisePopLoudest(String app, int count);

  /// No description provided for @noisePopTurnDown.
  ///
  /// In en, this message translates to:
  /// **'Turn down {app}'**
  String noisePopTurnDown(String app);

  /// No description provided for @noisePopTurnDownNote.
  ///
  /// In en, this message translates to:
  /// **'Opens {app}\'s notification settings in Android. Turned off there, they won\'t reach the archive either.'**
  String noisePopTurnDownNote(String app);

  /// No description provided for @noisePopAgain.
  ///
  /// In en, this message translates to:
  /// **'Play again'**
  String get noisePopAgain;

  /// No description provided for @noisePopDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get noisePopDone;

  /// No description provided for @noisePopEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing to pop yet. Once notifications come in, the noisiest apps float here.'**
  String get noisePopEmpty;

  /// No description provided for @navChats.
  ///
  /// In en, this message translates to:
  /// **'Chats'**
  String get navChats;

  /// No description provided for @navNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get navNotifications;

  /// No description provided for @chatsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search chats'**
  String get chatsSearchHint;

  /// No description provided for @chatsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No chats yet'**
  String get chatsEmptyTitle;

  /// No description provided for @chatsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Messages from the chat apps you keep - WhatsApp, Telegram, SMS - gather here, one conversation per person.'**
  String get chatsEmptyBody;

  /// No description provided for @chatsChooseApps.
  ///
  /// In en, this message translates to:
  /// **'Choose apps'**
  String get chatsChooseApps;

  /// No description provided for @chatsNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No chats match \"{query}\"'**
  String chatsNoMatch(String query);

  /// No description provided for @chatDeletedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 deleted} other{{count} deleted}}'**
  String chatDeletedCount(int count);

  /// No description provided for @chatUnreadCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 unread} other{{count} unread}}'**
  String chatUnreadCount(int count);

  /// No description provided for @chatMessageCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 message} other{{count} messages}}'**
  String chatMessageCount(int count);

  /// No description provided for @chatPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get chatPhoto;

  /// No description provided for @chatDeletedBySender.
  ///
  /// In en, this message translates to:
  /// **'Deleted by sender'**
  String get chatDeletedBySender;

  /// No description provided for @chatCopyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy {code}'**
  String chatCopyCode(String code);

  /// No description provided for @statisticsTitle.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get statisticsTitle;

  /// No description provided for @statisticsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Busiest hours, days and apps'**
  String get statisticsSubtitle;

  /// No description provided for @statComparedYesterday.
  ///
  /// In en, this message translates to:
  /// **'{count} yesterday'**
  String statComparedYesterday(int count);

  /// No description provided for @appsTodaySummary.
  ///
  /// In en, this message translates to:
  /// **'{today} today · {yesterday} yesterday'**
  String appsTodaySummary(int today, int yesterday);

  /// No description provided for @sectionPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy & security'**
  String get sectionPrivacy;

  /// No description provided for @sectionAlerts.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get sectionAlerts;

  /// No description provided for @sectionStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage & backup'**
  String get sectionStorage;

  /// No description provided for @aboutTagline.
  ///
  /// In en, this message translates to:
  /// **'Every notification, the codes inside it and the messages senders delete - kept on this phone, never uploaded.'**
  String get aboutTagline;

  /// No description provided for @appsNotificationCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 notification kept} other{{count} notifications kept}}'**
  String appsNotificationCount(int count);

  /// No description provided for @appsNothingKeptYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing kept yet'**
  String get appsNothingKeptYet;

  /// No description provided for @statTrendUp.
  ///
  /// In en, this message translates to:
  /// **'More than yesterday'**
  String get statTrendUp;

  /// No description provided for @statTrendDown.
  ///
  /// In en, this message translates to:
  /// **'Fewer than yesterday'**
  String get statTrendDown;

  /// No description provided for @statTrendSame.
  ///
  /// In en, this message translates to:
  /// **'Same as yesterday'**
  String get statTrendSame;

  /// No description provided for @themeLabel.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get themeLabel;

  /// No description provided for @appsKeepToggle.
  ///
  /// In en, this message translates to:
  /// **'Keep {app}'**
  String appsKeepToggle(String app);

  /// No description provided for @activityLoudestOverall.
  ///
  /// In en, this message translates to:
  /// **'Loudest overall: {app} ({count})'**
  String activityLoudestOverall(String app, int count);

  /// No description provided for @alertsBlockedBody.
  ///
  /// In en, this message translates to:
  /// **'Android is blocking this app\'s notifications, so codes and deleted messages arrive without an alert.'**
  String get alertsBlockedBody;

  /// No description provided for @alertsAllowAction.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get alertsAllowAction;

  /// No description provided for @restoreSkippedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 was already here} other{{count} were already here}}'**
  String restoreSkippedCount(int count);

  /// No description provided for @restoreFailFileNotFound.
  ///
  /// In en, this message translates to:
  /// **'That file could not be found.'**
  String get restoreFailFileNotFound;

  /// No description provided for @restoreFailPassphraseNeeded.
  ///
  /// In en, this message translates to:
  /// **'This backup is encrypted. Enter its passphrase to restore it.'**
  String get restoreFailPassphraseNeeded;

  /// No description provided for @restoreFailWrongPassphrase.
  ///
  /// In en, this message translates to:
  /// **'Wrong passphrase, or the file was changed or damaged.'**
  String get restoreFailWrongPassphrase;

  /// No description provided for @restoreFailNotABackup.
  ///
  /// In en, this message translates to:
  /// **'This is not a Notification Keeper backup.'**
  String get restoreFailNotABackup;

  /// No description provided for @restoreFailUnreadable.
  ///
  /// In en, this message translates to:
  /// **'This backup is damaged and cannot be read.'**
  String get restoreFailUnreadable;

  /// No description provided for @listenerDownTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications aren\'t reaching the app'**
  String get listenerDownTitle;

  /// No description provided for @listenerDownBody.
  ///
  /// In en, this message translates to:
  /// **'Android stopped delivering notifications to Notification Keeper, so nothing new is being kept. Try again; if it keeps happening, switch notification access off and on.'**
  String get listenerDownBody;

  /// No description provided for @listenerDownBodyXiaomi.
  ///
  /// In en, this message translates to:
  /// **'Xiaomi stopped Notification Keeper in the background, so nothing new is being kept. In app settings, turn on Autostart and set Battery saver to No restrictions, then try again.'**
  String get listenerDownBodyXiaomi;

  /// No description provided for @listenerRetryAction.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get listenerRetryAction;

  /// No description provided for @appSettingsAction.
  ///
  /// In en, this message translates to:
  /// **'App settings'**
  String get appSettingsAction;

  /// No description provided for @keepRunningTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep running on Xiaomi'**
  String get keepRunningTitle;

  /// No description provided for @keepRunningBody.
  ///
  /// In en, this message translates to:
  /// **'Turn on Autostart and set Battery saver to No restrictions in app settings. Otherwise Xiaomi stops the app in the background and notifications stop being kept.'**
  String get keepRunningBody;

  /// No description provided for @chatSticker.
  ///
  /// In en, this message translates to:
  /// **'Sticker'**
  String get chatSticker;

  /// No description provided for @chatDeletedAfter.
  ///
  /// In en, this message translates to:
  /// **'Deleted by sender after {duration}'**
  String chatDeletedAfter(String duration);

  /// No description provided for @durationSeconds.
  ///
  /// In en, this message translates to:
  /// **'{count} s'**
  String durationSeconds(int count);

  /// No description provided for @durationMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String durationMinutes(int count);

  /// No description provided for @durationHours.
  ///
  /// In en, this message translates to:
  /// **'{count} h'**
  String durationHours(int count);

  /// No description provided for @chatSearchAction.
  ///
  /// In en, this message translates to:
  /// **'Search in this chat'**
  String get chatSearchAction;

  /// No description provided for @chatSearchCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 message found} other{{count} messages found}}'**
  String chatSearchCount(int count);

  /// No description provided for @chatSearchNone.
  ///
  /// In en, this message translates to:
  /// **'\"{query}\" is not in this chat'**
  String chatSearchNone(String query);

  /// No description provided for @chatPhotoCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 photo} other{{count} photos}}'**
  String chatPhotoCount(int count);

  /// No description provided for @chatShareAction.
  ///
  /// In en, this message translates to:
  /// **'Share as text'**
  String get chatShareAction;

  /// No description provided for @chatShareFailed.
  ///
  /// In en, this message translates to:
  /// **'The chat could not be shared'**
  String get chatShareFailed;

  /// No description provided for @showInChatAction.
  ///
  /// In en, this message translates to:
  /// **'Show in chat'**
  String get showInChatAction;

  /// No description provided for @openAppAction.
  ///
  /// In en, this message translates to:
  /// **'Open {app}'**
  String openAppAction(String app);

  /// No description provided for @appNotOpened.
  ///
  /// In en, this message translates to:
  /// **'{app} could not be opened. It may no longer be on this phone.'**
  String appNotOpened(String app);

  /// No description provided for @markAllReadAction.
  ///
  /// In en, this message translates to:
  /// **'Mark all as read'**
  String get markAllReadAction;

  /// No description provided for @markedReadCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 marked as read} other{{count} marked as read}}'**
  String markedReadCount(int count);

  /// No description provided for @pausedUntil.
  ///
  /// In en, this message translates to:
  /// **'Paused until {time}'**
  String pausedUntil(String time);

  /// No description provided for @pauseExplained.
  ///
  /// In en, this message translates to:
  /// **'Nothing from it is saved while it is paused.'**
  String get pauseExplained;

  /// No description provided for @vaultRelockTitle.
  ///
  /// In en, this message translates to:
  /// **'Lock after leaving the app'**
  String get vaultRelockTitle;

  /// No description provided for @vaultRelockAtOnce.
  ///
  /// In en, this message translates to:
  /// **'At once'**
  String get vaultRelockAtOnce;

  /// No description provided for @vaultRelockSeconds.
  ///
  /// In en, this message translates to:
  /// **'After {count} seconds'**
  String vaultRelockSeconds(int count);

  /// No description provided for @vaultRelockMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{After 1 minute} other{After {count} minutes}}'**
  String vaultRelockMinutes(int count);

  /// No description provided for @vaultLockNow.
  ///
  /// In en, this message translates to:
  /// **'Lock now'**
  String get vaultLockNow;

  /// No description provided for @chatYou.
  ///
  /// In en, this message translates to:
  /// **'You: {message}'**
  String chatYou(String message);

  /// No description provided for @chatOwnTime.
  ///
  /// In en, this message translates to:
  /// **'You, {time}'**
  String chatOwnTime(String time);

  /// No description provided for @chatEdited.
  ///
  /// In en, this message translates to:
  /// **'Edited · See original'**
  String get chatEdited;

  /// No description provided for @chatEditedFrom.
  ///
  /// In en, this message translates to:
  /// **'edited, before: {text}'**
  String chatEditedFrom(String text);

  /// No description provided for @editedBadge.
  ///
  /// In en, this message translates to:
  /// **'Edited'**
  String get editedBadge;

  /// No description provided for @editedTitle.
  ///
  /// In en, this message translates to:
  /// **'Edited by sender'**
  String get editedTitle;

  /// No description provided for @editedOriginal.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get editedOriginal;

  /// No description provided for @editedVersion.
  ///
  /// In en, this message translates to:
  /// **'Edit {number}'**
  String editedVersion(int number);

  /// No description provided for @editedBefore.
  ///
  /// In en, this message translates to:
  /// **'Before the edit'**
  String get editedBefore;

  /// No description provided for @ownReplyLabel.
  ///
  /// In en, this message translates to:
  /// **'Your reply from the notification'**
  String get ownReplyLabel;

  /// No description provided for @chatToLatest.
  ///
  /// In en, this message translates to:
  /// **'Go to the latest message'**
  String get chatToLatest;

  /// No description provided for @chatArrangeAction.
  ///
  /// In en, this message translates to:
  /// **'Rename, pin, merge…'**
  String get chatArrangeAction;

  /// No description provided for @chatRenameAction.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get chatRenameAction;

  /// No description provided for @chatRenameTitle.
  ///
  /// In en, this message translates to:
  /// **'Name of this chat'**
  String get chatRenameTitle;

  /// No description provided for @chatRenameHint.
  ///
  /// In en, this message translates to:
  /// **'Leave it empty to go back to “{title}”.'**
  String chatRenameHint(String title);

  /// No description provided for @chatPinAction.
  ///
  /// In en, this message translates to:
  /// **'Pin to the top'**
  String get chatPinAction;

  /// No description provided for @chatUnpinAction.
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get chatUnpinAction;

  /// No description provided for @chatPinned.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get chatPinned;

  /// No description provided for @chatMergeAction.
  ///
  /// In en, this message translates to:
  /// **'Merge with another chat'**
  String get chatMergeAction;

  /// No description provided for @chatMergeHint.
  ///
  /// In en, this message translates to:
  /// **'For one person who writes from several apps or numbers'**
  String get chatMergeHint;

  /// No description provided for @chatMergeTitle.
  ///
  /// In en, this message translates to:
  /// **'Which chat belongs to “{name}” as well?'**
  String chatMergeTitle(String name);

  /// No description provided for @chatMerged.
  ///
  /// In en, this message translates to:
  /// **'“{other}” is part of “{name}” now'**
  String chatMerged(String other, String name);

  /// No description provided for @chatSeparateAction.
  ///
  /// In en, this message translates to:
  /// **'Separate again'**
  String get chatSeparateAction;

  /// No description provided for @chatSeparated.
  ///
  /// In en, this message translates to:
  /// **'“{name}” is separated again'**
  String chatSeparated(String name);

  /// No description provided for @chatHideAction.
  ///
  /// In en, this message translates to:
  /// **'Hide from the list'**
  String get chatHideAction;

  /// No description provided for @chatHideHint.
  ///
  /// In en, this message translates to:
  /// **'Its messages are still saved, and a search finds them. Hidden chats are at the end of the list.'**
  String get chatHideHint;

  /// No description provided for @chatUnhideAction.
  ///
  /// In en, this message translates to:
  /// **'Show in the list again'**
  String get chatUnhideAction;

  /// No description provided for @chatHidden.
  ///
  /// In en, this message translates to:
  /// **'“{name}” is hidden now'**
  String chatHidden(String name);

  /// No description provided for @chatsHiddenCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hidden chat} other{{count} hidden chats}}'**
  String chatsHiddenCount(int count);

  /// No description provided for @chatNoneDeletedTitle.
  ///
  /// In en, this message translates to:
  /// **'No deleted message seen'**
  String get chatNoneDeletedTitle;

  /// No description provided for @chatNoneDeletedBody.
  ///
  /// In en, this message translates to:
  /// **'A message its sender deletes can only be noticed while its notification is still showing. Opening the chat in the chat app, or clearing the notification, ends that: Android says nothing about what is deleted later. The message itself stays here either way.'**
  String get chatNoneDeletedBody;

  /// No description provided for @chatDeletedMessages.
  ///
  /// In en, this message translates to:
  /// **'Deleted messages'**
  String get chatDeletedMessages;

  /// No description provided for @chatLinks.
  ///
  /// In en, this message translates to:
  /// **'Links'**
  String get chatLinks;

  /// No description provided for @chatVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get chatVideo;

  /// No description provided for @fileVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice message'**
  String get fileVoice;

  /// No description provided for @fileDocument.
  ///
  /// In en, this message translates to:
  /// **'Document'**
  String get fileDocument;

  /// No description provided for @filePlaying.
  ///
  /// In en, this message translates to:
  /// **'Playing'**
  String get filePlaying;

  /// No description provided for @fileNoApp.
  ///
  /// In en, this message translates to:
  /// **'No app on this phone can open this file'**
  String get fileNoApp;

  /// No description provided for @fileNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Could not be saved. You can share it instead.'**
  String get fileNotSaved;

  /// No description provided for @filesSaved.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Saved to the phone} other{{count} files saved to the phone}}'**
  String filesSaved(int count);

  /// No description provided for @fileSaveAction.
  ///
  /// In en, this message translates to:
  /// **'Save to phone'**
  String get fileSaveAction;

  /// No description provided for @fileMatchedByTime.
  ///
  /// In en, this message translates to:
  /// **'{name}. Taken from the chat app\'s folder; matched to this message by its time, or chosen by you.'**
  String fileMatchedByTime(String name);

  /// No description provided for @galleryTitle.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get galleryTitle;

  /// No description provided for @galleryVideos.
  ///
  /// In en, this message translates to:
  /// **'Videos'**
  String get galleryVideos;

  /// No description provided for @galleryFiles.
  ///
  /// In en, this message translates to:
  /// **'Voice and documents'**
  String get galleryFiles;

  /// No description provided for @galleryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet. Photos, videos, voice messages and documents that are kept appear here.'**
  String get galleryEmpty;

  /// No description provided for @galleryDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Delete this file?} other{Delete {count} files?}}'**
  String galleryDeleteTitle(int count);

  /// No description provided for @galleryDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Only the photo or file is deleted. The message stays in the archive. This cannot be undone.'**
  String get galleryDeleteBody;

  /// No description provided for @galleryDeleted.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file deleted} other{{count} files deleted}}'**
  String galleryDeleted(int count);

  /// No description provided for @selectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String selectedCount(int count);

  /// No description provided for @missingMediaBody.
  ///
  /// In en, this message translates to:
  /// **'{app} did not put this picture or file into its notification. Pick its folder, and copies of what it downloads are kept here; what came today is looked for too.'**
  String missingMediaBody(String app);

  /// No description provided for @missingMediaDismiss.
  ///
  /// In en, this message translates to:
  /// **'No thanks'**
  String get missingMediaDismiss;

  /// No description provided for @missingMediaPick.
  ///
  /// In en, this message translates to:
  /// **'Pick the folder'**
  String get missingMediaPick;

  /// No description provided for @findMediaAction.
  ///
  /// In en, this message translates to:
  /// **'Find the picture or file'**
  String get findMediaAction;

  /// No description provided for @findMediaHint.
  ///
  /// In en, this message translates to:
  /// **'A picture or file here could not be found.'**
  String get findMediaHint;

  /// No description provided for @findMediaChoose.
  ///
  /// In en, this message translates to:
  /// **'Which of these came with the message? They were downloaded after it.'**
  String get findMediaChoose;

  /// No description provided for @findMediaNothing.
  ///
  /// In en, this message translates to:
  /// **'{app} has saved nothing for this message in its folder. It may not have downloaded it yet: open it there once, then search again.'**
  String findMediaNothing(String app);

  /// No description provided for @findMediaNoFolder.
  ///
  /// In en, this message translates to:
  /// **'{app} did not put it into the notification. If you have it on the phone, you can add it here.'**
  String findMediaNoFolder(String app);

  /// No description provided for @findMediaFolder.
  ///
  /// In en, this message translates to:
  /// **'Folder: {folder}'**
  String findMediaFolder(String folder);

  /// No description provided for @findMediaFailed.
  ///
  /// In en, this message translates to:
  /// **'This file could not be read. Try another one.'**
  String get findMediaFailed;

  /// No description provided for @findMediaAgain.
  ///
  /// In en, this message translates to:
  /// **'Search again'**
  String get findMediaAgain;

  /// No description provided for @findMediaOtherFolder.
  ///
  /// In en, this message translates to:
  /// **'Pick another folder'**
  String get findMediaOtherFolder;

  /// No description provided for @findMediaFromPhone.
  ///
  /// In en, this message translates to:
  /// **'Choose from the phone'**
  String get findMediaFromPhone;

  /// No description provided for @downloadedMediaTitle.
  ///
  /// In en, this message translates to:
  /// **'Videos, voice messages, documents'**
  String get downloadedMediaTitle;

  /// No description provided for @downloadedMediaSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Off. Keep a copy of what chat apps download'**
  String get downloadedMediaSubtitle;

  /// No description provided for @downloadedMediaApps.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{On for 1 app} other{On for {count} apps}}'**
  String downloadedMediaApps(int count);

  /// No description provided for @downloadedMediaIntro.
  ///
  /// In en, this message translates to:
  /// **'Chat apps leave videos, voice messages and documents out of their notifications, and some photos and stickers. They download them to a folder of their own. Choose that folder, and a copy is kept here as soon as something arrives, even if the sender deletes it for everyone.'**
  String get downloadedMediaIntro;

  /// No description provided for @downloadedMediaNoApps.
  ///
  /// In en, this message translates to:
  /// **'No chat app was found that keeps its downloads where another app may read them.'**
  String get downloadedMediaNoApps;

  /// No description provided for @downloadedMediaOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get downloadedMediaOff;

  /// No description provided for @downloadedMediaOn.
  ///
  /// In en, this message translates to:
  /// **'On. Everything it downloads is kept'**
  String get downloadedMediaOn;

  /// No description provided for @downloadedMediaLost.
  ///
  /// In en, this message translates to:
  /// **'The folder can no longer be read. Turn this on again.'**
  String get downloadedMediaLost;

  /// No description provided for @downloadedMediaStepFolder.
  ///
  /// In en, this message translates to:
  /// **'Android\'s folder picker opens at the app\'s own folder. Tap “Use this folder”, then “Allow”.'**
  String get downloadedMediaStepFolder;

  /// No description provided for @downloadedMediaStepAuto.
  ///
  /// In en, this message translates to:
  /// **'Only what is downloaded can be kept. Turn on automatic download in the chat app. In WhatsApp it is under Settings > Storage and data.'**
  String get downloadedMediaStepAuto;

  /// No description provided for @downloadedMediaStepTime.
  ///
  /// In en, this message translates to:
  /// **'A file is matched to its message by its time. If two chats get one at the same moment, they can be mixed up.'**
  String get downloadedMediaStepTime;

  /// No description provided for @downloadedMediaStepPrivate.
  ///
  /// In en, this message translates to:
  /// **'Nothing else on the phone can be read, and nothing leaves it. What you send yourself is left out.'**
  String get downloadedMediaStepPrivate;

  /// No description provided for @mediaLimitTitle.
  ///
  /// In en, this message translates to:
  /// **'Storage limit for photos and files'**
  String get mediaLimitTitle;

  /// No description provided for @mediaLimitBody.
  ///
  /// In en, this message translates to:
  /// **'When it is reached, the oldest go first. What is starred or was deleted by its sender stays, and so do the messages.'**
  String get mediaLimitBody;

  /// No description provided for @mediaLimitNone.
  ///
  /// In en, this message translates to:
  /// **'No limit'**
  String get mediaLimitNone;

  /// No description provided for @deleteAllPhotosSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The messages stay'**
  String get deleteAllPhotosSubtitle;

  /// No description provided for @shareAction.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get shareAction;

  /// No description provided for @sectionNoise.
  ///
  /// In en, this message translates to:
  /// **'Less noise'**
  String get sectionNoise;

  /// No description provided for @rulesTitle.
  ///
  /// In en, this message translates to:
  /// **'Rules'**
  String get rulesTitle;

  /// No description provided for @rulesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Clear, hold back, star or tag certain notifications'**
  String get rulesSubtitle;

  /// No description provided for @rulesIntro.
  ///
  /// In en, this message translates to:
  /// **'A rule does something with every notification it fits, as soon as it arrives. A notification with a verification code is never cleared or left out, and neither is one with a keyword you follow.'**
  String get rulesIntro;

  /// No description provided for @rulesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No rules yet. Start with one of these, or make your own.'**
  String get rulesEmpty;

  /// No description provided for @ruleNew.
  ///
  /// In en, this message translates to:
  /// **'New rule'**
  String get ruleNew;

  /// No description provided for @ruleEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit rule'**
  String get ruleEdit;

  /// No description provided for @ruleSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get ruleSave;

  /// No description provided for @ruleName.
  ///
  /// In en, this message translates to:
  /// **'Name (optional)'**
  String get ruleName;

  /// No description provided for @ruleWhen.
  ///
  /// In en, this message translates to:
  /// **'When a notification…'**
  String get ruleWhen;

  /// No description provided for @ruleThen.
  ///
  /// In en, this message translates to:
  /// **'…then'**
  String get ruleThen;

  /// No description provided for @ruleApps.
  ///
  /// In en, this message translates to:
  /// **'is from one of these apps'**
  String get ruleApps;

  /// No description provided for @ruleAnyApp.
  ///
  /// In en, this message translates to:
  /// **'Any app'**
  String get ruleAnyApp;

  /// No description provided for @ruleWords.
  ///
  /// In en, this message translates to:
  /// **'says one of these words'**
  String get ruleWords;

  /// No description provided for @ruleWordsHint.
  ///
  /// In en, this message translates to:
  /// **'Add a word'**
  String get ruleWordsHint;

  /// No description provided for @ruleWordsHelp.
  ///
  /// In en, this message translates to:
  /// **'“kargo” also finds “kargonuz” and “kargoya”'**
  String get ruleWordsHelp;

  /// No description provided for @ruleTime.
  ///
  /// In en, this message translates to:
  /// **'arrives between'**
  String get ruleTime;

  /// No description provided for @ruleAnyTime.
  ///
  /// In en, this message translates to:
  /// **'At any time'**
  String get ruleAnyTime;

  /// No description provided for @ruleTag.
  ///
  /// In en, this message translates to:
  /// **'and add this tag (optional)'**
  String get ruleTag;

  /// No description provided for @ruleTagNeeded.
  ///
  /// In en, this message translates to:
  /// **'and add this tag'**
  String get ruleTagNeeded;

  /// No description provided for @ruleActionTag.
  ///
  /// In en, this message translates to:
  /// **'Only add a tag'**
  String get ruleActionTag;

  /// No description provided for @ruleActionTagHelp.
  ///
  /// In en, this message translates to:
  /// **'It stays where it is.'**
  String get ruleActionTagHelp;

  /// No description provided for @ruleActionStar.
  ///
  /// In en, this message translates to:
  /// **'Star it'**
  String get ruleActionStar;

  /// No description provided for @ruleActionStarHelp.
  ///
  /// In en, this message translates to:
  /// **'Starred ones are never cleaned up.'**
  String get ruleActionStarHelp;

  /// No description provided for @ruleActionAlert.
  ///
  /// In en, this message translates to:
  /// **'Always alert me'**
  String get ruleActionAlert;

  /// No description provided for @ruleActionAlertHelp.
  ///
  /// In en, this message translates to:
  /// **'In quiet hours too.'**
  String get ruleActionAlertHelp;

  /// No description provided for @ruleActionSweep.
  ///
  /// In en, this message translates to:
  /// **'Keep it, and clear it from the phone\'s notifications'**
  String get ruleActionSweep;

  /// No description provided for @ruleActionSweepHelp.
  ///
  /// In en, this message translates to:
  /// **'It is only here then. If its sender deletes it later, that can no longer be noticed.'**
  String get ruleActionSweepHelp;

  /// No description provided for @ruleActionDigest.
  ///
  /// In en, this message translates to:
  /// **'Hold it back for the digest'**
  String get ruleActionDigest;

  /// No description provided for @ruleActionDigestHelp.
  ///
  /// In en, this message translates to:
  /// **'Kept and cleared, then listed with the others at the times you choose.'**
  String get ruleActionDigestHelp;

  /// No description provided for @ruleActionDiscard.
  ///
  /// In en, this message translates to:
  /// **'Do not keep it'**
  String get ruleActionDiscard;

  /// No description provided for @ruleActionDiscardHelp.
  ///
  /// In en, this message translates to:
  /// **'It stays in the phone\'s notifications, but never gets into the archive. This cannot be undone.'**
  String get ruleActionDiscardHelp;

  /// No description provided for @ruleFits.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Fits none of what is in the archive} =1{Fits 1 notification in the archive} other{Fits {count} notifications in the archive}}'**
  String ruleFits(int count);

  /// No description provided for @ruleNeedsMore.
  ///
  /// In en, this message translates to:
  /// **'Choose an app, a word or a time'**
  String get ruleNeedsMore;

  /// No description provided for @ruleNeedsTag.
  ///
  /// In en, this message translates to:
  /// **'Write the tag to add'**
  String get ruleNeedsTag;

  /// No description provided for @ruleDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete rule'**
  String get ruleDelete;

  /// No description provided for @ruleDeleted.
  ///
  /// In en, this message translates to:
  /// **'Rule deleted'**
  String get ruleDeleted;

  /// No description provided for @ruleTemplateCargo.
  ///
  /// In en, this message translates to:
  /// **'Deliveries'**
  String get ruleTemplateCargo;

  /// No description provided for @ruleTemplateAds.
  ///
  /// In en, this message translates to:
  /// **'Offers and ads'**
  String get ruleTemplateAds;

  /// No description provided for @ruleTemplateMoney.
  ///
  /// In en, this message translates to:
  /// **'Spending'**
  String get ruleTemplateMoney;

  /// No description provided for @ruleTemplateNight.
  ///
  /// In en, this message translates to:
  /// **'Nights'**
  String get ruleTemplateNight;

  /// No description provided for @ruleTemplateCargoWords.
  ///
  /// In en, this message translates to:
  /// **'delivery,courier,shipment,parcel,package'**
  String get ruleTemplateCargoWords;

  /// No description provided for @ruleTemplateAdsWords.
  ///
  /// In en, this message translates to:
  /// **'sale,discount,offer,deal,coupon'**
  String get ruleTemplateAdsWords;

  /// No description provided for @ruleTemplateMoneyWords.
  ///
  /// In en, this message translates to:
  /// **'spent,purchase,payment,transaction'**
  String get ruleTemplateMoneyWords;

  /// No description provided for @ruleTemplateCargoTag.
  ///
  /// In en, this message translates to:
  /// **'delivery'**
  String get ruleTemplateCargoTag;

  /// No description provided for @ruleTemplateMoneyTag.
  ///
  /// In en, this message translates to:
  /// **'spending'**
  String get ruleTemplateMoneyTag;

  /// No description provided for @digestTitle.
  ///
  /// In en, this message translates to:
  /// **'Digest'**
  String get digestTitle;

  /// No description provided for @digestSubtitle.
  ///
  /// In en, this message translates to:
  /// **'What rules held back, a few times a day'**
  String get digestSubtitle;

  /// No description provided for @digestTimesTitle.
  ///
  /// In en, this message translates to:
  /// **'Given at'**
  String get digestTimesTitle;

  /// No description provided for @digestAddTime.
  ///
  /// In en, this message translates to:
  /// **'Add a time'**
  String get digestAddTime;

  /// No description provided for @digestWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the next digest'**
  String get digestWaiting;

  /// No description provided for @digestEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing was held back. Make a rule that holds notifications back, and they are listed here a few times a day instead of ringing one by one.'**
  String get digestEmpty;

  /// No description provided for @digestMakeRule.
  ///
  /// In en, this message translates to:
  /// **'Go to the rules'**
  String get digestMakeRule;

  /// No description provided for @remindMeAction.
  ///
  /// In en, this message translates to:
  /// **'Remind me'**
  String get remindMeAction;

  /// No description provided for @remindAtLabel.
  ///
  /// In en, this message translates to:
  /// **'Reminder: {time}'**
  String remindAtLabel(String time);

  /// No description provided for @remindCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel the reminder'**
  String get remindCancel;

  /// No description provided for @remindHalfHour.
  ///
  /// In en, this message translates to:
  /// **'In 30 minutes'**
  String get remindHalfHour;

  /// No description provided for @remindTwoHours.
  ///
  /// In en, this message translates to:
  /// **'In 2 hours'**
  String get remindTwoHours;

  /// No description provided for @remindTonight.
  ///
  /// In en, this message translates to:
  /// **'Tonight at 20:00'**
  String get remindTonight;

  /// No description provided for @remindTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow at 09:00'**
  String get remindTomorrow;

  /// No description provided for @remindPick.
  ///
  /// In en, this message translates to:
  /// **'Pick a time'**
  String get remindPick;

  /// No description provided for @filterReminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get filterReminders;

  /// No description provided for @captureLogTitle.
  ///
  /// In en, this message translates to:
  /// **'Why was it not kept?'**
  String get captureLogTitle;

  /// No description provided for @captureLogSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The connection, a test, and what became of the last notifications'**
  String get captureLogSubtitle;

  /// No description provided for @captureLogIntro.
  ///
  /// In en, this message translates to:
  /// **'The last 200 notifications this app was told about, without their text. It is not stored: it starts over when the app does. One that is missing here never reached the app.'**
  String get captureLogIntro;

  /// No description provided for @captureLogEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing has arrived since the app started.'**
  String get captureLogEmpty;

  /// No description provided for @captureKept.
  ///
  /// In en, this message translates to:
  /// **'Kept'**
  String get captureKept;

  /// No description provided for @captureKnown.
  ///
  /// In en, this message translates to:
  /// **'Already in the archive'**
  String get captureKnown;

  /// No description provided for @captureNotMonitored.
  ///
  /// In en, this message translates to:
  /// **'Not kept: this app is switched off under Apps'**
  String get captureNotMonitored;

  /// No description provided for @capturePaused.
  ///
  /// In en, this message translates to:
  /// **'Not kept: this app is paused'**
  String get capturePaused;

  /// No description provided for @captureOngoing.
  ///
  /// In en, this message translates to:
  /// **'Not kept: something in progress, such as a call or a download'**
  String get captureOngoing;

  /// No description provided for @captureSummary.
  ///
  /// In en, this message translates to:
  /// **'Not kept: only the heading of a group'**
  String get captureSummary;

  /// No description provided for @capturePlayer.
  ///
  /// In en, this message translates to:
  /// **'Not kept: a music player\'s controls'**
  String get capturePlayer;

  /// No description provided for @captureEmpty.
  ///
  /// In en, this message translates to:
  /// **'Not kept: it had no text'**
  String get captureEmpty;

  /// No description provided for @captureDiscarded.
  ///
  /// In en, this message translates to:
  /// **'Not kept: one of your rules says so'**
  String get captureDiscarded;

  /// No description provided for @captureSwept.
  ///
  /// In en, this message translates to:
  /// **'Cleared from the phone\'s notifications by a rule'**
  String get captureSwept;

  /// No description provided for @searchFilters.
  ///
  /// In en, this message translates to:
  /// **'app: from: is:unread is:starred is:deleted has:photo has:voice has:link has:code before: after:'**
  String get searchFilters;

  /// No description provided for @pickedLabel.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get pickedLabel;

  /// No description provided for @copyTextAction.
  ///
  /// In en, this message translates to:
  /// **'Copy text'**
  String get copyTextAction;

  /// No description provided for @markUnreadAction.
  ///
  /// In en, this message translates to:
  /// **'Mark as unread'**
  String get markUnreadAction;

  /// No description provided for @selectionDeleted.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 notification deleted} other{{count} notifications deleted}}'**
  String selectionDeleted(int count);

  /// No description provided for @shredAllAction.
  ///
  /// In en, this message translates to:
  /// **'Destroy all codes now'**
  String get shredAllAction;

  /// No description provided for @shredAllTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Destroy 1 code?} other{Destroy {count} codes?}}'**
  String shredAllTitle(int count);

  /// No description provided for @shredAllBody.
  ///
  /// In en, this message translates to:
  /// **'The digits are removed from the archive for good. The messages stay.'**
  String get shredAllBody;

  /// No description provided for @shredAllDone.
  ///
  /// In en, this message translates to:
  /// **'Codes destroyed'**
  String get shredAllDone;

  /// No description provided for @codeMinutesLeft.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min left'**
  String codeMinutesLeft(int minutes);

  /// No description provided for @replyHint.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get replyHint;

  /// No description provided for @replySend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get replySend;

  /// No description provided for @replyFailed.
  ///
  /// In en, this message translates to:
  /// **'Not sent: the notification is gone. Open the chat to answer.'**
  String get replyFailed;

  /// No description provided for @weekHeatmapTitle.
  ///
  /// In en, this message translates to:
  /// **'The week, over the last {days} days'**
  String weekHeatmapTitle(int days);

  /// No description provided for @weekHeatmapPeak.
  ///
  /// In en, this message translates to:
  /// **'Busiest: {day} at {hour}'**
  String weekHeatmapPeak(String day, String hour);

  /// No description provided for @weekHeatmapEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing in the last 30 days.'**
  String get weekHeatmapEmpty;

  /// No description provided for @blackThemeTitle.
  ///
  /// In en, this message translates to:
  /// **'True black'**
  String get blackThemeTitle;

  /// No description provided for @blackThemeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'For the dark theme. Saves power on OLED screens.'**
  String get blackThemeSubtitle;

  /// No description provided for @wallpaperColorTitle.
  ///
  /// In en, this message translates to:
  /// **'Colours from the wallpaper'**
  String get wallpaperColorTitle;

  /// No description provided for @wallpaperColorSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Instead of the app\'s own indigo'**
  String get wallpaperColorSubtitle;

  /// No description provided for @clearClipboardTitle.
  ///
  /// In en, this message translates to:
  /// **'Empty the clipboard after a code'**
  String get clearClipboardTitle;

  /// No description provided for @clearClipboardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A minute after a code was copied. Android does not let the app see what is on the clipboard by then, so something copied since goes too.'**
  String get clearClipboardSubtitle;

  /// No description provided for @keepRunningSamsung.
  ///
  /// In en, this message translates to:
  /// **'In app settings, open Battery and choose Unrestricted. Then add the app to “Never sleeping apps” under Settings > Battery > Background usage limits. Otherwise the phone may put it to sleep and notifications stop being kept.'**
  String get keepRunningSamsung;

  /// No description provided for @keepRunningHuawei.
  ///
  /// In en, this message translates to:
  /// **'In the phone\'s settings, open Apps > App launch, switch off automatic management for Notification Keeper, and allow Auto-launch and Run in background. Otherwise the phone may stop it and notifications stop being kept.'**
  String get keepRunningHuawei;

  /// No description provided for @keepRunningOppo.
  ///
  /// In en, this message translates to:
  /// **'In app settings, open Battery usage and allow background activity and auto-launch. Otherwise the phone may stop the app and notifications stop being kept.'**
  String get keepRunningOppo;

  /// No description provided for @keepRunningVivo.
  ///
  /// In en, this message translates to:
  /// **'In the phone\'s settings, allow Autostart for Notification Keeper, and high background power use under Battery. Otherwise the phone may stop it and notifications stop being kept.'**
  String get keepRunningVivo;

  /// No description provided for @listenerDownBodyMaker.
  ///
  /// In en, this message translates to:
  /// **'The phone stopped Notification Keeper in the background, so nothing new is being kept.'**
  String get listenerDownBodyMaker;

  /// No description provided for @appDeleteAllAction.
  ///
  /// In en, this message translates to:
  /// **'Delete all from this app'**
  String get appDeleteAllAction;

  /// No description provided for @appDeleteAllTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete everything from {app}?'**
  String appDeleteAllTitle(String app);

  /// No description provided for @appDeleteAllBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 notification goes for good, with what it brought.} other{{count} notifications go for good, with their photos and files.}} New ones are still kept.'**
  String appDeleteAllBody(int count);

  /// No description provided for @linkNotOpened.
  ///
  /// In en, this message translates to:
  /// **'No app for it here, so it was copied.'**
  String get linkNotOpened;

  /// No description provided for @sectionCards.
  ///
  /// In en, this message translates to:
  /// **'Put together for you'**
  String get sectionCards;

  /// No description provided for @parcelsTitle.
  ///
  /// In en, this message translates to:
  /// **'Parcels'**
  String get parcelsTitle;

  /// No description provided for @parcelsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'What carriers write about a parcel, in one row at the top of Notifications'**
  String get parcelsSubtitle;

  /// No description provided for @parcelPreparing.
  ///
  /// In en, this message translates to:
  /// **'Being prepared'**
  String get parcelPreparing;

  /// No description provided for @parcelShipped.
  ///
  /// In en, this message translates to:
  /// **'On its way'**
  String get parcelShipped;

  /// No description provided for @parcelOutForDelivery.
  ///
  /// In en, this message translates to:
  /// **'Out for delivery'**
  String get parcelOutForDelivery;

  /// No description provided for @parcelNotDelivered.
  ///
  /// In en, this message translates to:
  /// **'Not delivered'**
  String get parcelNotDelivered;

  /// No description provided for @parcelDelivered.
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get parcelDelivered;

  /// No description provided for @parcelCode.
  ///
  /// In en, this message translates to:
  /// **'Code for the courier: {code}'**
  String parcelCode(String code);

  /// No description provided for @parcelCopyNumber.
  ///
  /// In en, this message translates to:
  /// **'Copy the tracking number'**
  String get parcelCopyNumber;

  /// No description provided for @showAllCount.
  ///
  /// In en, this message translates to:
  /// **'Show all {count}'**
  String showAllCount(int count);

  /// No description provided for @showLessAction.
  ///
  /// In en, this message translates to:
  /// **'Show fewer'**
  String get showLessAction;

  /// No description provided for @spendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Spending'**
  String get spendingTitle;

  /// No description provided for @spendingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'This month\'s total from your banks\' notifications, in Statistics'**
  String get spendingSubtitle;

  /// No description provided for @spendingNone.
  ///
  /// In en, this message translates to:
  /// **'No spending seen this month.'**
  String get spendingNone;

  /// No description provided for @spendingCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment this month} other{{count} payments this month}}'**
  String spendingCount(int count);

  /// No description provided for @spendingLastMonth.
  ///
  /// In en, this message translates to:
  /// **'Last month: {sum}'**
  String spendingLastMonth(String sum);

  /// No description provided for @spendingNote.
  ///
  /// In en, this message translates to:
  /// **'Read from notifications, on this phone only. A payment your bank does not write about is missing here, so your statement is what counts.'**
  String get spendingNote;

  /// No description provided for @hiddenAppsTitle.
  ///
  /// In en, this message translates to:
  /// **'Hidden apps'**
  String get hiddenAppsTitle;

  /// No description provided for @hiddenAppsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Shown nowhere until you enter the PIN'**
  String get hiddenAppsSubtitle;

  /// No description provided for @hiddenAppsIntro.
  ///
  /// In en, this message translates to:
  /// **'What these apps send is kept, but it is not in Chats, Notifications, Statistics, the gallery, a search, the widgets or an export. Alerts say only that something came.'**
  String get hiddenAppsIntro;

  /// No description provided for @hiddenAppsShow.
  ///
  /// In en, this message translates to:
  /// **'Show them for now'**
  String get hiddenAppsShow;

  /// No description provided for @hiddenAppsShowSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Until you leave the app or lock the vault'**
  String get hiddenAppsShowSubtitle;

  /// No description provided for @hiddenAppsLimits.
  ///
  /// In en, this message translates to:
  /// **'The phone itself still shows their notifications; that is up to Android\'s settings. A backup has them in it, and restoring it keeps them hidden. Turning the vault off shows them again.'**
  String get hiddenAppsLimits;

  /// No description provided for @hiddenAppsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 app is hidden} other{{count} apps are hidden}}'**
  String hiddenAppsCount(int count);

  /// No description provided for @hiddenAppsNoPin.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 app is hidden. Set up the vault to see it.} other{{count} apps are hidden. Set up the vault to see them.}}'**
  String hiddenAppsNoPin(int count);

  /// No description provided for @vaultSetUpAction.
  ///
  /// In en, this message translates to:
  /// **'Set up'**
  String get vaultSetUpAction;

  /// No description provided for @vaultFailuresTitle.
  ///
  /// In en, this message translates to:
  /// **'Wrong PINs'**
  String get vaultFailuresTitle;

  /// No description provided for @vaultFailuresLast.
  ///
  /// In en, this message translates to:
  /// **'Last one: {time}'**
  String vaultFailuresLast(String time);

  /// No description provided for @vaultWrongPins.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{A wrong PIN was entered since you were last here: {time}} other{A wrong PIN was entered {count} times since you were last here, last on {time}}}'**
  String vaultWrongPins(int count, String time);

  /// No description provided for @autoBackupTitle.
  ///
  /// In en, this message translates to:
  /// **'Automatic backup'**
  String get autoBackupTitle;

  /// No description provided for @autoBackupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Encrypted, into a folder you choose'**
  String get autoBackupSubtitle;

  /// No description provided for @autoBackupIntro.
  ///
  /// In en, this message translates to:
  /// **'Writes the whole archive into a folder you choose, without the app being open. The backup itself is never sent anywhere: to have a copy elsewhere, choose a folder that your cloud or computer app keeps in step.'**
  String get autoBackupIntro;

  /// No description provided for @autoBackupNote.
  ///
  /// In en, this message translates to:
  /// **'The last five are kept, older ones are deleted. Restore one with “Restore from backup”.'**
  String get autoBackupNote;

  /// No description provided for @autoBackupPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get autoBackupPassword;

  /// No description provided for @autoBackupPasswordAgain.
  ///
  /// In en, this message translates to:
  /// **'The same again'**
  String get autoBackupPasswordAgain;

  /// No description provided for @autoBackupPasswordNote.
  ///
  /// In en, this message translates to:
  /// **'Write it down: without it nobody can open the backup, not even you.'**
  String get autoBackupPasswordNote;

  /// No description provided for @autoBackupPasswordShort.
  ///
  /// In en, this message translates to:
  /// **'At least {count} characters'**
  String autoBackupPasswordShort(int count);

  /// No description provided for @autoBackupPasswordDiffers.
  ///
  /// In en, this message translates to:
  /// **'The two are not the same'**
  String get autoBackupPasswordDiffers;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show the password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide the password'**
  String get hidePassword;

  /// No description provided for @autoBackupDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get autoBackupDaily;

  /// No description provided for @autoBackupWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get autoBackupWeekly;

  /// No description provided for @autoBackupMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get autoBackupMonthly;

  /// No description provided for @autoBackupStart.
  ///
  /// In en, this message translates to:
  /// **'Choose a folder and start'**
  String get autoBackupStart;

  /// No description provided for @autoBackupDone.
  ///
  /// In en, this message translates to:
  /// **'Backup written'**
  String get autoBackupDone;

  /// No description provided for @autoBackupFolderFailed.
  ///
  /// In en, this message translates to:
  /// **'The folder could not be written to. Choose another one.'**
  String get autoBackupFolderFailed;

  /// No description provided for @autoBackupOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get autoBackupOn;

  /// No description provided for @autoBackupFailed.
  ///
  /// In en, this message translates to:
  /// **'The last backup could not be written'**
  String get autoBackupFailed;

  /// No description provided for @autoBackupLast.
  ///
  /// In en, this message translates to:
  /// **'Last one: {time}, {size}'**
  String autoBackupLast(String time, String size);

  /// No description provided for @autoBackupFolder.
  ///
  /// In en, this message translates to:
  /// **'Folder: {name}'**
  String autoBackupFolder(String name);

  /// No description provided for @autoBackupNowSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Into the same folder, with the same password'**
  String get autoBackupNowSubtitle;

  /// No description provided for @autoBackupChange.
  ///
  /// In en, this message translates to:
  /// **'Change the folder or the password'**
  String get autoBackupChange;

  /// No description provided for @autoBackupChangeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The backups there now keep the old password'**
  String get autoBackupChangeSubtitle;

  /// No description provided for @autoBackupStop.
  ///
  /// In en, this message translates to:
  /// **'Stop the automatic backup'**
  String get autoBackupStop;

  /// No description provided for @autoBackupStopped.
  ///
  /// In en, this message translates to:
  /// **'Off. The backups in the folder stay there.'**
  String get autoBackupStopped;

  /// No description provided for @notificationsBlockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications are blocked'**
  String get notificationsBlockedTitle;

  /// No description provided for @notificationsBlockedBody.
  ///
  /// In en, this message translates to:
  /// **'Android does not let this app show notifications, so reminders and the digest cannot appear. They wait until you allow it.'**
  String get notificationsBlockedBody;

  /// No description provided for @deleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Not deleted: something went wrong'**
  String get deleteFailed;

  /// No description provided for @bridgeTitle.
  ///
  /// In en, this message translates to:
  /// **'Device Bridge'**
  String get bridgeTitle;

  /// No description provided for @bridgeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'See on this phone what arrives on another one'**
  String get bridgeSubtitle;

  /// No description provided for @bridgePairedWith.
  ///
  /// In en, this message translates to:
  /// **'Paired with {name}'**
  String bridgePairedWith(String name);

  /// No description provided for @bridgeIntro.
  ///
  /// In en, this message translates to:
  /// **'Leave a phone at home and see its notifications, SMS codes and calls on the one you carry.'**
  String get bridgeIntro;

  /// No description provided for @bridgePrivacy.
  ///
  /// In en, this message translates to:
  /// **'Everything is encrypted on the phone before it is sent. The server sees neither what it says, nor the app, nor what the phones are called.'**
  String get bridgePrivacy;

  /// No description provided for @bridgeNotSetUp.
  ///
  /// In en, this message translates to:
  /// **'The bridge is off in this build: it was made without a server. How to build it with a free Supabase project of your own is in supabase/README.md.'**
  String get bridgeNotSetUp;

  /// No description provided for @bridgeOffline.
  ///
  /// In en, this message translates to:
  /// **'The server cannot be reached. Trying again on its own.'**
  String get bridgeOffline;

  /// No description provided for @bridgeFailed.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again.'**
  String get bridgeFailed;

  /// No description provided for @bridgeThisPhone.
  ///
  /// In en, this message translates to:
  /// **'This phone'**
  String get bridgeThisPhone;

  /// No description provided for @bridgeOtherPhone.
  ///
  /// In en, this message translates to:
  /// **'The other phone'**
  String get bridgeOtherPhone;

  /// No description provided for @bridgeNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name of this phone'**
  String get bridgeNameLabel;

  /// No description provided for @bridgeNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Phone at home'**
  String get bridgeNameHint;

  /// No description provided for @bridgeRoleSends.
  ///
  /// In en, this message translates to:
  /// **'Sends'**
  String get bridgeRoleSends;

  /// No description provided for @bridgeRoleReceives.
  ///
  /// In en, this message translates to:
  /// **'Receives'**
  String get bridgeRoleReceives;

  /// No description provided for @bridgeRoleBoth.
  ///
  /// In en, this message translates to:
  /// **'Both'**
  String get bridgeRoleBoth;

  /// No description provided for @bridgeRoleSendsNote.
  ///
  /// In en, this message translates to:
  /// **'What arrives here goes to the other phone.'**
  String get bridgeRoleSendsNote;

  /// No description provided for @bridgeRoleReceivesNote.
  ///
  /// In en, this message translates to:
  /// **'Shows what arrives on the other phone.'**
  String get bridgeRoleReceivesNote;

  /// No description provided for @bridgeRoleBothNote.
  ///
  /// In en, this message translates to:
  /// **'The two phones send each other what arrives.'**
  String get bridgeRoleBothNote;

  /// No description provided for @bridgePairNote.
  ///
  /// In en, this message translates to:
  /// **'Show the code on one phone and enter it on the other. An iPhone can only receive, with the code shown here: Apple lets no app read SMS or the notifications of others.'**
  String get bridgePairNote;

  /// No description provided for @bridgeShowCode.
  ///
  /// In en, this message translates to:
  /// **'Show a code'**
  String get bridgeShowCode;

  /// No description provided for @bridgeEnterCode.
  ///
  /// In en, this message translates to:
  /// **'Enter a code'**
  String get bridgeEnterCode;

  /// No description provided for @bridgeCodeField.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get bridgeCodeField;

  /// No description provided for @bridgeConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get bridgeConnect;

  /// No description provided for @bridgeCodeTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter this code on the other phone'**
  String get bridgeCodeTitle;

  /// No description provided for @bridgeCodeLeft.
  ///
  /// In en, this message translates to:
  /// **'Valid for another {time}'**
  String bridgeCodeLeft(String time);

  /// No description provided for @bridgeConnecting.
  ///
  /// In en, this message translates to:
  /// **'The phones are finding each other…'**
  String get bridgeConnecting;

  /// No description provided for @bridgeCompareTitle.
  ///
  /// In en, this message translates to:
  /// **'Do both screens show this number?'**
  String get bridgeCompareTitle;

  /// No description provided for @bridgeCompareBody.
  ///
  /// In en, this message translates to:
  /// **'If they do, nobody is in between. If not, do not pair: somebody may be reading along.'**
  String get bridgeCompareBody;

  /// No description provided for @bridgeSame.
  ///
  /// In en, this message translates to:
  /// **'Yes, the same'**
  String get bridgeSame;

  /// No description provided for @bridgeDifferent.
  ///
  /// In en, this message translates to:
  /// **'No, different'**
  String get bridgeDifferent;

  /// No description provided for @bridgeConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Now confirm on the other phone too.'**
  String get bridgeConfirmed;

  /// No description provided for @bridgeWrongCode.
  ///
  /// In en, this message translates to:
  /// **'That code is wrong or no longer valid.'**
  String get bridgeWrongCode;

  /// No description provided for @bridgeTooMany.
  ///
  /// In en, this message translates to:
  /// **'Too many tries. Wait ten minutes, then try again.'**
  String get bridgeTooMany;

  /// No description provided for @bridgeExpired.
  ///
  /// In en, this message translates to:
  /// **'The time ran out. Start again.'**
  String get bridgeExpired;

  /// No description provided for @bridgeEnded.
  ///
  /// In en, this message translates to:
  /// **'The other phone ended the pairing.'**
  String get bridgeEnded;

  /// No description provided for @bridgeTampered.
  ///
  /// In en, this message translates to:
  /// **'The keys do not match, so nothing was paired. Start again on a network you trust.'**
  String get bridgeTampered;

  /// No description provided for @bridgeSeen.
  ///
  /// In en, this message translates to:
  /// **'Last heard of: {when}'**
  String bridgeSeen(String when);

  /// No description provided for @bridgeSeenNever.
  ///
  /// In en, this message translates to:
  /// **'Not heard of yet'**
  String get bridgeSeenNever;

  /// No description provided for @bridgeSilent.
  ///
  /// In en, this message translates to:
  /// **'Silent for over an hour. It may be off or without internet.'**
  String get bridgeSilent;

  /// No description provided for @bridgeBattery.
  ///
  /// In en, this message translates to:
  /// **'Battery {percent}%'**
  String bridgeBattery(int percent);

  /// No description provided for @bridgeBatteryCharging.
  ///
  /// In en, this message translates to:
  /// **'Battery {percent}%, charging'**
  String bridgeBatteryCharging(int percent);

  /// No description provided for @bridgeTest.
  ///
  /// In en, this message translates to:
  /// **'Send a test'**
  String get bridgeTest;

  /// No description provided for @bridgeTesting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the other phone…'**
  String get bridgeTesting;

  /// No description provided for @bridgeTestNote.
  ///
  /// In en, this message translates to:
  /// **'Shows a test alert on the other phone, the way a code would arrive.'**
  String get bridgeTestNote;

  /// No description provided for @bridgeTestArrived.
  ///
  /// In en, this message translates to:
  /// **'The test arrived. The other phone shows it now.'**
  String get bridgeTestArrived;

  /// No description provided for @bridgeTestSent.
  ///
  /// In en, this message translates to:
  /// **'The test is on the server, but the other phone has not picked it up yet. While its screen is off that can take minutes; it shows as soon as the screen turns on.'**
  String get bridgeTestSent;

  /// No description provided for @bridgeTestOffline.
  ///
  /// In en, this message translates to:
  /// **'The test was not sent: the server cannot be reached.'**
  String get bridgeTestOffline;

  /// No description provided for @bridgeWhatGoes.
  ///
  /// In en, this message translates to:
  /// **'What goes from here'**
  String get bridgeWhatGoes;

  /// No description provided for @bridgeSms.
  ///
  /// In en, this message translates to:
  /// **'SMS'**
  String get bridgeSms;

  /// No description provided for @bridgeSmsNote.
  ///
  /// In en, this message translates to:
  /// **'With their codes, the moment they arrive'**
  String get bridgeSmsNote;

  /// No description provided for @bridgeCodesOnly.
  ///
  /// In en, this message translates to:
  /// **'Only those with a code'**
  String get bridgeCodesOnly;

  /// No description provided for @bridgeCalls.
  ///
  /// In en, this message translates to:
  /// **'Calls'**
  String get bridgeCalls;

  /// No description provided for @bridgeCallsNote.
  ///
  /// In en, this message translates to:
  /// **'Ringing, missed and answered'**
  String get bridgeCallsNote;

  /// No description provided for @bridgeApps.
  ///
  /// In en, this message translates to:
  /// **'App notifications'**
  String get bridgeApps;

  /// No description provided for @bridgeAppsNone.
  ///
  /// In en, this message translates to:
  /// **'None picked'**
  String get bridgeAppsNone;

  /// No description provided for @bridgeAppsAll.
  ///
  /// In en, this message translates to:
  /// **'All that the archive keeps'**
  String get bridgeAppsAll;

  /// No description provided for @bridgeAppsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 app} other{{count} apps}}'**
  String bridgeAppsCount(int count);

  /// No description provided for @bridgeAppsAllBut.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{All but 1 app} other{All but {count} apps}}'**
  String bridgeAppsAllBut(int count);

  /// No description provided for @bridgeAppsIntro.
  ///
  /// In en, this message translates to:
  /// **'Only apps that the archive keeps are listed: switch others on in the Apps tab first.'**
  String get bridgeAppsIntro;

  /// No description provided for @bridgeAppsOnly.
  ///
  /// In en, this message translates to:
  /// **'Only these'**
  String get bridgeAppsOnly;

  /// No description provided for @bridgeAppsExcept.
  ///
  /// In en, this message translates to:
  /// **'All but these'**
  String get bridgeAppsExcept;

  /// No description provided for @bridgeAppsHidden.
  ///
  /// In en, this message translates to:
  /// **'Apps hidden behind the PIN are not listed here, and only go if they were picked while shown.'**
  String get bridgeAppsHidden;

  /// No description provided for @bridgePermissions.
  ///
  /// In en, this message translates to:
  /// **'Permissions it needs'**
  String get bridgePermissions;

  /// No description provided for @bridgeSmsPermission.
  ///
  /// In en, this message translates to:
  /// **'Without it, codes come from the SMS app\'s notification, where Android may hide them.'**
  String get bridgeSmsPermission;

  /// No description provided for @bridgeCallsPermission.
  ///
  /// In en, this message translates to:
  /// **'To tell of calls, and who is calling.'**
  String get bridgeCallsPermission;

  /// No description provided for @bridgeContacts.
  ///
  /// In en, this message translates to:
  /// **'Contacts'**
  String get bridgeContacts;

  /// No description provided for @bridgeContactsPermission.
  ///
  /// In en, this message translates to:
  /// **'For a name in place of the number.'**
  String get bridgeContactsPermission;

  /// No description provided for @bridgeBatteryPermission.
  ///
  /// In en, this message translates to:
  /// **'Run in the background'**
  String get bridgeBatteryPermission;

  /// No description provided for @bridgeBatteryPermissionNote.
  ///
  /// In en, this message translates to:
  /// **'Or Android may stop the bridge after a while.'**
  String get bridgeBatteryPermissionNote;

  /// No description provided for @bridgeAlertsPermission.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get bridgeAlertsPermission;

  /// No description provided for @bridgeAlertsPermissionNote.
  ///
  /// In en, this message translates to:
  /// **'Without it nothing is shown when something arrives.'**
  String get bridgeAlertsPermissionNote;

  /// No description provided for @bridgeRestricted.
  ///
  /// In en, this message translates to:
  /// **'Greyed out? In the app\'s settings, open ⋮ and choose “Allow restricted settings”.'**
  String get bridgeRestricted;

  /// No description provided for @bridgeUnpair.
  ///
  /// In en, this message translates to:
  /// **'Unpair'**
  String get bridgeUnpair;

  /// No description provided for @bridgeUnpairQuestion.
  ///
  /// In en, this message translates to:
  /// **'Unpair the phones?'**
  String get bridgeUnpairQuestion;

  /// No description provided for @bridgeUnpairBody.
  ///
  /// In en, this message translates to:
  /// **'The keys are deleted here at once; the other phone finds out when it next connects. What has already arrived stays.'**
  String get bridgeUnpairBody;

  /// No description provided for @filterRemote.
  ///
  /// In en, this message translates to:
  /// **'Other phone'**
  String get filterRemote;

  /// No description provided for @fromDevice.
  ///
  /// In en, this message translates to:
  /// **'From {name}'**
  String fromDevice(String name);

  /// No description provided for @titleOnlyTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep only the title'**
  String get titleOnlyTitle;

  /// No description provided for @titleOnlySubtitle.
  ///
  /// In en, this message translates to:
  /// **'No text, photo, file or code of its notifications is stored. What is here already stays.'**
  String get titleOnlySubtitle;

  /// No description provided for @appRetentionTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep for'**
  String get appRetentionTitle;

  /// No description provided for @appRetentionExplained.
  ///
  /// In en, this message translates to:
  /// **'Older notifications of this app are deleted in the daily cleanup. Starred ones and those with a reminder stay.'**
  String get appRetentionExplained;

  /// No description provided for @keepForever.
  ///
  /// In en, this message translates to:
  /// **'Forever'**
  String get keepForever;

  /// No description provided for @blockScreenshotsTitle.
  ///
  /// In en, this message translates to:
  /// **'Block screenshots'**
  String get blockScreenshotsTitle;

  /// No description provided for @blockScreenshotsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'No screenshots or screen recordings of this app, and nothing of it among the recent apps'**
  String get blockScreenshotsSubtitle;

  /// No description provided for @backupFilesTitle.
  ///
  /// In en, this message translates to:
  /// **'Photos and files too'**
  String get backupFilesTitle;

  /// No description provided for @autoBackupFilesNote.
  ///
  /// In en, this message translates to:
  /// **'Each of the last five backups then takes up that much more room.'**
  String get autoBackupFilesNote;

  /// No description provided for @backupWorking.
  ///
  /// In en, this message translates to:
  /// **'Writing the backup…'**
  String get backupWorking;

  /// No description provided for @restoreWorking.
  ///
  /// In en, this message translates to:
  /// **'Restoring…'**
  String get restoreWorking;

  /// No description provided for @backupNoRoom.
  ///
  /// In en, this message translates to:
  /// **'Not enough free space on the phone for a backup with photos and files.'**
  String get backupNoRoom;

  /// No description provided for @readingRest.
  ///
  /// In en, this message translates to:
  /// **'Reading older notifications'**
  String get readingRest;

  /// No description provided for @noText.
  ///
  /// In en, this message translates to:
  /// **'No text'**
  String get noText;

  /// No description provided for @keepDays.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1 day} other{{days} days}}'**
  String keepDays(int days);

  /// No description provided for @appRetentionLikeAll.
  ///
  /// In en, this message translates to:
  /// **'As for all apps ({period})'**
  String appRetentionLikeAll(String period);

  /// No description provided for @backupFilesSize.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}}, {size}'**
  String backupFilesSize(int count, String size);

  /// No description provided for @restoredFiles.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 photo or file} other{{count} photos and files}} restored'**
  String restoredFiles(int count);

  /// No description provided for @restoreFilesMissing.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}} could not be restored'**
  String restoreFilesMissing(int count);

  /// No description provided for @bridgeIdle.
  ///
  /// In en, this message translates to:
  /// **'With these roles nothing goes between the phones: one has to send and the other to receive.'**
  String get bridgeIdle;

  /// No description provided for @bridgeEditSelf.
  ///
  /// In en, this message translates to:
  /// **'Name and role'**
  String get bridgeEditSelf;

  /// No description provided for @bridgeStartAgain.
  ///
  /// In en, this message translates to:
  /// **'Start again'**
  String get bridgeStartAgain;

  /// No description provided for @bridgeSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get bridgeSave;

  /// No description provided for @bridgeCodeIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Enter all 6 digits'**
  String get bridgeCodeIncomplete;

  /// No description provided for @bridgeAppsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No app is kept yet. Switch some on in the Apps tab first.'**
  String get bridgeAppsEmpty;

  /// No description provided for @healthWeek.
  ///
  /// In en, this message translates to:
  /// **'Connection over the last 7 days: {percent}'**
  String healthWeek(String percent);

  /// No description provided for @healthSince.
  ///
  /// In en, this message translates to:
  /// **'Connection since {date}: {percent}'**
  String healthSince(String date, String percent);

  /// No description provided for @healthNoGaps.
  ///
  /// In en, this message translates to:
  /// **'No interruptions. Android delivered all along.'**
  String get healthNoGaps;

  /// No description provided for @healthGaps.
  ///
  /// In en, this message translates to:
  /// **'Interrupted, the latest first. What was still in the shade afterwards was kept then.'**
  String get healthGaps;

  /// No description provided for @healthGapNow.
  ///
  /// In en, this message translates to:
  /// **'{from} – now'**
  String healthGapNow(String from);

  /// No description provided for @healthMoreGaps.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{and 1 earlier one} other{and {count} earlier ones}}'**
  String healthMoreGaps(int count);

  /// No description provided for @healthHoursMinutes.
  ///
  /// In en, this message translates to:
  /// **'{hours} h {minutes} min'**
  String healthHoursMinutes(int hours, int minutes);

  /// No description provided for @selfTestAction.
  ///
  /// In en, this message translates to:
  /// **'Send a test notification'**
  String get selfTestAction;

  /// No description provided for @selfTestArrived.
  ///
  /// In en, this message translates to:
  /// **'It arrived after {seconds} s: Android delivers notifications to this app.'**
  String selfTestArrived(String seconds);

  /// No description provided for @selfTestLost.
  ///
  /// In en, this message translates to:
  /// **'It did not arrive: Android is not delivering notifications to this app.'**
  String get selfTestLost;

  /// No description provided for @selfTestNoAccess.
  ///
  /// In en, this message translates to:
  /// **'Notification access is off, so nothing reaches this app.'**
  String get selfTestNoAccess;

  /// No description provided for @selfTestNotAllowed.
  ///
  /// In en, this message translates to:
  /// **'This app is not allowed to show notifications, so it cannot send itself one. Those of other apps are kept all the same.'**
  String get selfTestNotAllowed;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
