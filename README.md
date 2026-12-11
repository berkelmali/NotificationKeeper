# 🛡️ Notification Keeper

<div align="center">

![Notification Keeper Banner](https://raw.githubusercontent.com/berkelmali/NotificationKeeper/main/assets/logo.png)

**A modern, privacy-first notification management, OTP extraction, and analytics vault for Android.**  
*Built with Flutter, Kotlin, Room DB and Material 3.*

[![CI](https://github.com/berkelmali/NotificationKeeper/actions/workflows/ci.yml/badge.svg)](https://github.com/berkelmali/NotificationKeeper/actions/workflows/ci.yml)
[![Version](https://img.shields.io/badge/version-2.0.5-6366F1)](CHANGELOG.md)
[![GitHub License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Dart SDK](https://img.shields.io/badge/Dart%20SDK-%5E3.10.7-02569B?logo=dart)](https://dart.dev)
[![Kotlin](https://img.shields.io/badge/Kotlin-Android-7F52FF?logo=kotlin)](https://kotlinlang.org)
[![Room Database](https://img.shields.io/badge/Storage-Room%20DB%20v7-4285F4?logo=sqlite)](https://developer.android.com/training/data-storage/room)
[![Security](https://img.shields.io/badge/Security-AES--256%20%2B%20PIN%20%2B%20Fingerprint-10B981)](#-security--privacy-first-architecture)
[![Localization](https://img.shields.io/badge/Languages-EN%20%7C%20TR-purple)](#-11-multi-language-support--material-3-design)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](https://github.com/berkelmali/NotificationKeeper/pulls)

[The App](#-the-app-at-a-glance) • [Features](#-key-features) • [Architecture](#-system-architecture) • [Getting Started](#-getting-started) • [Security](#-security--privacy-first-architecture) • [Project Structure](#-project-structure) • [License](#-license)

</div>

---

## 📌 Overview

**Notification Keeper** is an all-in-one notification history, security vault, and analytics application for Android. It seamlessly intercepts and organizes incoming system notifications in the background—ensuring you **never miss an important message, deleted chat, OTP verification code, or time-sensitive alert again**.

Everything runs **100% locally on your device**. No external servers, no tracking, no ads, and no telemetry.

Two things set it apart from a plain notification log: the **[Recall Radar](#-12-recall-radar--catch-deleted-messages)** flags messages whose sender tried to unsend them, and the **[Code Shredder](#-13-code-shredder--ephemeral-verification-codes)** destroys captured verification codes once they expire, so yesterday's archive stops being today's liability.

---

## 🧭 The App at a Glance

Four tabs, each answering one question:

| Tab | The question it answers | What is on it |
|---|---|---|
| 💬 **Chats** | *What did people write to me?* | Messages grouped by person and app, newest chat first, like a messenger. Each row shows the last message, how many are unread and how many the sender deleted. Inside a chat, messages sit in bubbles under day headers, photos are shown in place, and a message the sender deleted stays readable, marked *Deleted by sender*. |
| 🔔 **Notifications** | *What arrived, from anything?* | The whole archive: search with recent searches, a date range, filters (unread, starred, photos, deleted by sender, tagged, by tag, by app) and the recent codes ribbon. Swipe to delete — with a real undo. |
| 📱 **Apps** | *Who is making the noise?* | Today's activity compared with yesterday, opening full statistics; *Pop the noise*; and which apps are kept, the loudest first. |
| ⚙️ **Settings** | *What is kept, who can see it, when am I told?* | Grouped by decision: Privacy (vault, code shredder, notification access), Alerts (keyword radar, quiet hours), Photos, Storage (retention, backup), Appearance and About. |

---

## ✨ Key Features

### 🔔 1. Intelligent Background Interception
- **Native Android Listener**: Hooks directly into Android's `NotificationListenerService` for lightweight, zero-latency background logging without draining battery.
- **Ready From Day One**: Right after access is granted, a one-time picker asks which apps to keep, with chat apps and the phone's default SMS app (whatever its brand) already ticked — so the archive is not empty until someone finds the Apps tab.
- **Smart Chat Parser**: Accurately extracts real senders and content from messaging apps (e.g., WhatsApp, Telegram, Signal), filtering out noisy group-summary updates and ongoing system tasks.
- **Stays Connected**: Notification access can be on while Android has stopped delivering — Xiaomi phones do this when they stop an app in the background. The app checks every time it opens and, if its listener was dropped, switches it off and on, the one change that makes Android bind it again. Whatever arrived meanwhile and is still in the notification shade is saved as soon as it is back, and again whenever the app comes to the front. If the listener cannot be brought back, the app says so at the top of every tab, with the fix for the phone it runs on. On Xiaomi, Redmi and POCO, Settings also shows how to keep it running (Autostart, Battery saver).
- **Every Message of a Chat**: A chat notification carries the chat's recent messages, not only the newest. Each one is kept, once, by its own time and text, so a burst of messages, or a stretch when Android was not delivering, loses nothing that is still showing. A message deleted from the archive does not come back with the chat's next message.
- **Image Attachment Caching**: Automatically saves `BigPictureStyle` notification media (e.g. photos received in messages) to protected app-internal storage with an in-app zoomable viewer.

### 🔢 2. Smart OTP & Verification Code Radar
- **Instant Code Detection**: Finds the 4–8 digit one-time code by its distance to a code word — in English and Turkish (also typed without Turkish letters), plus a few other languages — and ignores what only looks like one: the sender's phone number, call-centre numbers, amounts of money, times, dates and years.
- **Recent Codes Ribbon**: Displays captured codes at the top of the archive for 1-tap clipboard copying.
- **Auto-Masking Privacy**: Masked previews hide sensitive codes after copying to protect your privacy from shoulder surfers.

### 📡 3. Keyword Radar & Instant Alerts
- **Priority Keyword Engine**: Define custom keywords (e.g., `urgent`, `bank`, `security`, `code`, `transfer`). They are matched as whole words the way they are meant in Turkish and English: `iade` finds `İADE`, and `ödeme` also finds an SMS written without Turkish letters.
- **Instant Local Alerts**: Receive prioritized heads-up notifications whenever high-priority keywords or OTP codes are intercepted.
- **Copy Code from the Alert**: A code alert has a *Copy code* button. The code goes to the clipboard, marked sensitive so Android 13+ keeps the digits out of its clipboard preview, and the alert clears — no need to open the app.
- **Allowed, or Said So**: From Android 13 an app must ask before it may post notifications. The app asks once, after first-run setup (and again whenever alerts are switched on). If Android blocks them, Settings says so under the alerts switch, with an *Allow* button that opens Android's own notification settings once the system will no longer ask — alerts never fail silently.

### 🔐 4. Security Vault
- **A PIN of Its Own**: Turning the vault on starts with creating a 4–8 digit PIN — the vault's own registration. Only a salted PBKDF2-HMAC-SHA256 hash is stored, and five wrong tries start an escalating lockout (30 seconds up to an hour) that survives a restart.
- **Fingerprint Unlock, Any Number of Fingers**: Every fingerprint saved in Android opens the vault, and *Add or manage fingerprints* goes straight to Android's own fingerprint list — apps cannot enrol fingers themselves. Unlocking runs through an Android Keystore key that Android destroys when another biometric is enrolled, so a finger added later is refused until the PIN has been entered. Weak (class 2) face unlock never opens it.
- **Covers Everything**: The lock sits above the app's navigator, so a photo left open in the viewer or an open sheet stays hidden, and unlocking returns to the same screen. While the vault is on, the app switcher shows a blank card instead of the archive. Android 13 and later can hide just the card; on older versions the same protection also blocks screenshots while the vault is on.
- **Forgot PIN**: The phone's screen lock confirms it is you, then you choose a new PIN — which makes the vault as strong as that screen lock, and Settings says so.
- **Auto Re-Lock**: The vault re-locks itself after the app has been in the background for 30 seconds — it is not a once-per-boot prompt. Short enough to be a real lock, long enough that hopping to another app to type a captured code does not demand a fingerprint on the way back.
- **Configurable Protection**: Toggle security on/off directly from Settings.
- **Quiet Alerts**: While the vault is on, alerts only say that something arrived — no code, no title, not who deleted a message, and no *Copy code* button.
- **Widget Included**: While the vault is on, the home screen widget shows that the archive is locked instead of the latest notifications.

### 📊 5. Comprehensive Analytics & Heatmap
- **Activity Heatmap**: 24-hour visual intensity grid illustrating peak notification traffic.
- **Weekly Trends & Charts**: Interactive bar charts powered by `fl_chart`.
- **Key Metrics**: Real-time counters for Total, Today, Weekly, Unread, OTP Codes, Priority Alerts, and Quiet Hours filters.
- **App Breakdown**: View and rank which apps generate the most notifications.

### 🔍 6. Advanced Search, Filters & Organization
- **Full-Text Search**: Instant search across titles, message content, senders, and tags.
- **Date Range Picker**: Filter logs between specific start and end calendar dates.
- **Multi-Tag System**: Add custom color-coded tags (`Important`, `Work`, `Personal`, `Finance`, `Social`, etc.).
- **Starred Items**: Star critical notifications for quick bookmark access.
- **Chronological Grouping**: Clean grouping by Today, Yesterday, This Week, the Last 30 Days, and Older.

### ⏳ 7. Granular App Controls & Quiet Hours
- **Per-App Monitoring**: Selectively enable or disable notification recording for specific apps.
- **Per-App Temporary Snooze**: Snooze logging for specific noisy apps for 1 hour, 8 hours, or 24 hours.
- **Quiet Hours (Do Not Disturb)**: Schedule quiet windows where notifications keep being archived but no instant alert popup is raised. Nothing is dropped — Statistics shows how many were captured quietly.

### 🧹 8. Automated Data Hygiene & Retention
- **WorkManager Auto-Cleanup**: Set automated background retention policies (Keep Forever, 3, 7, 30, or 90 days).
- **Orphan File Cleanup**: Automatically purges obsolete image attachments when older notification records expire.
- **Starred Means Kept**: Neither automatic cleanup nor *Clear old notifications* ever removes a starred notification — or its photo.

### 💾 9. Backup, Restore & Export
- **Encrypted Round-Trip Backups**: Export your entire archive to a portable `.nkbackup` file, together with the kept apps and the settings: Keyword Radar, cleanup, quiet hours, code shredder, photo vault and alerts. Restoring puts them all back, in Settings too; backups from earlier versions still restore what they carry.
- **AES-256-CBC Encryption, Authenticated**: Optional passphrase protection, with the keys stretched through PBKDF2-HMAC-SHA256 over a per-file random salt, and an HMAC-SHA256 over the whole file: a backup changed in any way is refused before anything is restored.
- **No Duplicates**: Restoring the same backup twice — or onto the phone it came from — adds nothing; the message says how many were already there.
- **Data Export**: Export notification records to **CSV** or **JSON** for external audits or spreadsheets. A cell that a spreadsheet would read as a formula (starting with `=`, `+`, `-` or `@`) is written as plain text, since notification text comes from other apps.

### 📱 10. Native Home Screen Widget
- **Launcher Widget**: Native Android AppWidget (`NotificationWidgetProvider`) displaying the 4 most recent notifications right on your home screen with real-time updates — or, while the vault is on, only that the archive is locked. Tapping it anywhere opens the app.

### 🌐 11. Multi-Language Support & Material 3 Design
- **Languages**: Full localization for English (`en`) and Turkish (`tr`), covering the Flutter UI as well as the alerts the native listener posts.
- **One Colour System**: The whole light and dark colour scheme is generated from a single brand indigo (Material 3, `DynamicSchemeVariant.fidelity`), plus two extra tones for *deleted* and *success* derived the same way. No screen picks its own colours, so nothing drifts between screens or themes.
- **Familiar Components**: The standard Material 3 navigation bar (with an unread badge on Chats), large titles that collapse on scroll, pill-shaped search fields, filter chips, segmented buttons for theme and language, and card-shaped skeleton loaders.
- **Motion With Manners**: The navigation indicator slides between tabs (with a haptic tick), a new tab fades in with a slight zoom, and counters count up in same-width digits so they never jitter. Android's *Remove animations* setting turns all of it off.
- **Accessible, and Tested That Way**: Every main screen is rendered in both themes, in Turkish, with realistic data, and checked by an automated test against WCAG AA text contrast, Android's 48 dp touch target and a label on everything that can be tapped. Every key of the vault's PIN pad and every tab can be pressed with TalkBack, and the selected tab is announced as selected.

### ↩️ 12. Recall Radar — Catch Deleted Messages
- **Withdrawal Detection**: Android tells a listener *why* a notification disappeared. When the posting app pulls one back within seconds of sending it — exactly what a messaging app does the moment a sender deletes ("unsends") a message — the archived copy is flagged as **Deleted by sender**.
- **Your Copy Survives**: The message text was already saved; only the fact that someone tried to take it back is new information.
- **Dedicated Filter & Alert**: A *Deleted by sender* filter appears in the archive as soon as something is withdrawn, the chat's row counts the deleted messages, Statistics tracks them, and an optional instant alert tells you the moment it happens.
- **Still Readable in the Chat**: In Chats, the deleted message keeps its place in the conversation, outlined and marked *Deleted by sender* — photo included.
- **Honest by Design**: Apps also cancel their own notifications innocently, so this is a strong signal, not proof. The detector requires a near-instant withdrawal *and* a conversation-style notification, and the UI says "the message **may** have been deleted" rather than asserting it.

### 🔥 13. Code Shredder — Ephemeral Verification Codes
- **Self-Destructing OTPs**: A one-time code is useless a minute after it arrives but stays dangerous forever. Choose a shred window (5 minutes, 15 minutes, 1 hour, 1 day, or off) and expired codes destroy themselves.
- **Real Destruction, Not Masking**: The digits are `UPDATE`d out of the database row — `extractedCode` is nulled and every code in the title and body (4-8 digits in a row, or split in two like `482 913`) is replaced with bullets; the home screen widget and an open archive update at once. They are gone from the archive, from CSV/JSON exports, and from any backup taken afterwards.
- **History Survives**: The notification row is kept, so the archive still records *that* a code arrived from an app at a given time. Only the secret is destroyed.
- **Runs While Closed**: A WorkManager job shreds on a schedule; the app also runs a pass on launch and on every archive refresh, so nothing expired is ever drawn on screen.
- **Off by Default**: Destroying data is never turned on behind a user's back.

### 🫧 14. Pop the Noise — a Fun Mode
- **Your Noise, as Bubbles**: The *Pop the noise* card on the Apps tab turns your noisiest apps into floating bubbles, each sized by how many notifications that app sent. They drift and bounce off each other.
- **Burst Them**: A tap pops a bubble with particles, a haptic thump and a `+count` that floats away while the score counts up.
- **Then Do Something About It**: The summary names the loudest app and opens Android's own notification settings for it in one tap — and says plainly that notifications turned off there won't reach the archive either.
- **Calm Mode**: With *Remove animations* on, the bubbles sit still in a grid and simply disappear when tapped.

---

## 🏗️ System Architecture

```mermaid
flowchart TD
    subgraph Android Native [Android Native Layer - Kotlin]
        NLS[NotificationListenerService] -->|Intercepts System StatusBar| NLS
        NLS -->|OTP & Keyword Parser| NLS
        NLS -->|Recall Radar: flags withdrawn messages| ROOM
        NLS -->|Cache Images| FS[(Internal Storage)]
        NLS -->|Persist Records| ROOM[(Room DB SQLite v7)]
        
        WM[WorkManager RetentionWorker] -->|Daily Auto-Clean| ROOM
        WM -->|Delete Expired Media| FS

        CS[WorkManager CodeShredWorker] -->|Destroy Expired OTP Digits| ROOM
        
        WIDGET[AppWidgetProvider] <-->|Display Recent 4| ROOM
        
        MC[MethodChannel Bridge] <-->|CRUD & Preferences| ROOM
    end

    subgraph Flutter Layer [Flutter Presentation Layer - Dart]
        MC <--> REPO[NotificationRepository]
        REPO <--> BACKUP[BackupService: AES-256 / JSON]
        
        REPO --> NP[NotificationProvider]
        REPO --> AP[AppListProvider]
        REPO --> SP[SettingsProvider]
        REPO --> STP[StatsProvider]
        
        GUARD{Vault} -->|Unlocked| UI[Material 3 UI]
        GUARD -->|Locked| LOCK[VaultLockScreen: PIN + fingerprint]
        
        UI --> CHATS[Chats: messages grouped into conversations]
        UI --> ARCH[Notifications: archive & search]
        UI --> APPS[Apps: activity, statistics & Pop the noise]
        UI --> SETT[Settings: privacy, alerts, storage]
    end
```

---

## 🛠️ Technology Stack

| Layer | Technologies / Packages |
|---|---|
| **Framework** | [Flutter](https://flutter.dev) (Dart SDK `^3.10.7`) |
| **Native Android** | Kotlin, Android SDK 34, `NotificationListenerService`, `AppWidgetProvider` |
| **Local Database** | Native Android **Room ORM** (v7 schema migration pipeline) |
| **Background Tasks** | Android Jetpack **WorkManager** (`androidx.work:work-runtime-ktx`) |
| **State Management** | [Provider](https://pub.dev/packages/provider) (`^6.1.5`) |
| **Security & Auth** | [androidx.biometric](https://developer.android.com/jetpack/androidx/releases/biometric) (BiometricPrompt + Keystore), [local_auth](https://pub.dev/packages/local_auth), [encrypt](https://pub.dev/packages/encrypt) (AES-256), [pointycastle](https://pub.dev/packages/pointycastle) (PBKDF2-HMAC-SHA256), [crypto](https://pub.dev/packages/crypto) (SHA-256) |
| **Charts & Visuals** | [fl_chart](https://pub.dev/packages/fl_chart), [shimmer](https://pub.dev/packages/shimmer) |
| **Localization** | `flutter_localizations`, ARB generation (`app_en.arb`, `app_tr.arb`) |
| **File I/O & Sharing** | [file_picker](https://pub.dev/packages/file_picker), [share_plus](https://pub.dev/packages/share_plus), [path_provider](https://pub.dev/packages/path_provider) |

---

## 🔒 Security & Privacy-First Architecture

1. **Zero Cloud Dependencies**: The app operates completely offline. No tracking SDKs, no analytics endpoints, no third-party ads.
2. **Encrypted Backups**: Backup files (`.nkbackup`) can be encrypted with AES-256-CBC under keys derived with **PBKDF2-HMAC-SHA256 (120,000 iterations, random 16-byte salt)**, plus a randomly generated IV per backup, and authenticated with **HMAC-SHA256 over the whole file (encrypt-then-MAC)**, checked in constant time before anything is decrypted. The salt and iteration count travel in the file (inside the MAC), so the cost can be raised later without stranding existing backups — and files written by older versions (2.0.0 without a MAC, unsalted SHA-256 before that) still restore.
3. **Vault**: A PIN of its own (salted PBKDF2-HMAC-SHA256, persisted attempt limit), with fingerprint unlock through `BiometricPrompt` and a `CryptoObject` over an Android Keystore key that is invalidated whenever a biometric is enrolled — only the fingers that were on the phone when fingerprint unlock was switched on can open it until the PIN is entered again. Re-locks after 30 seconds in the background.
4. **Sandboxed Media**: Cached notification images are stored in `context.filesDir/notification_images/`—isolated from the public gallery and invisible to other apps.
5. **Ephemeral Secrets**: With the [Code Shredder](#-13-code-shredder--ephemeral-verification-codes) enabled, captured verification codes are destroyed in place once they expire, so an old archive stops being a liability.

### Known limits, stated plainly
- **Recall Radar is a heuristic** (see feature 12) — a strong signal that a message was withdrawn, not a guarantee.
- **On Xiaomi, Redmi and POCO, Autostart has to be on.** Without it MIUI / HyperOS stop the app in the background and Android stops delivering to it. The app reconnects when it opens and then saves what is still in the notification shade; a notification read or dismissed in the meantime is gone.
- **Chats are grouped by app and by the name the app puts in the notification's title.** A contact renamed in the phone book starts a new chat, and an app that puts something other than the chat's name there groups less neatly.
- The vault is an **access lock**: the archive sits in the app's private storage and is not separately encrypted, and *Forgot PIN* trusts the phone's screen lock.
- Backups made **without a passphrase** carry no integrity check — anyone can read and change them. Set a passphrase for a file that will leave the phone.
- The **Kotlin layer is mostly untested**: only the code extractor, the keyword matcher, the code shredder's masking, what an alert may show, the restore de-duplication and the capture memory have JVM unit tests. The listener, the workers, the widget and the Room migrations are covered by manual device testing only.

---

## 🚀 Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) — any version whose bundled **Dart SDK satisfies `^3.10.7`** (see `pubspec.yaml`). Check yours with `flutter --version`.
- [Android Studio](https://developer.android.com/studio) / Android SDK — the app runs on Android 7.0 (API 24) and later, and targets API 36
- Java Development Kit (JDK 17 recommended)

### Installation & Run

1. **Clone the repository:**
   ```bash
   git clone https://github.com/berkelmali/NotificationKeeper.git
   cd NotificationKeeper
   ```

2. **Install Flutter dependencies:**
   ```bash
   flutter pub get
   ```

3. **Generate Localization files (if needed):**
   ```bash
   flutter gen-l10n
   ```

4. **Connect an Android device or emulator and run:**
   ```bash
   flutter run
   ```

5. **Build Release APK:**
   ```bash
   flutter build apk --release
   ```
   With no signing details the release build is signed with the debug key, which is fine for installing it yourself. To sign with your own key, create `android/key.properties` (it is gitignored, like any `.jks`):
   ```properties
   storeFile=/absolute/path/to/upload-keystore.jks
   storePassword=<store password>
   keyAlias=upload
   keyPassword=<key password>
   ```

### ⚙️ Granting Notification Access
Upon first launch:
1. Tap **Enable Permission** on the welcome screen.
2. Android will open the **Device & App Notifications** settings screen.
3. Find **Notification Keeper** in the list and toggle the switch **ON**.
4. Return to the app and start tracking your notifications!

---

## 📁 Project Structure

```
NotificationKeeper/
├── android/
│   └── app/src/
│       ├── main/
│       │   ├── AndroidManifest.xml
│       │   ├── kotlin/com/example/notification_keeper/
│       │   │   ├── app/MainActivity.kt                # Platform MethodChannel handler
│       │   │   ├── apps/AppCatalog.kt                  # Real app names & icons from Android
│       │   │   ├── data/
│       │   │   │   ├── database/AppDatabase.kt         # Room DB instance & migration v1-v7
│       │   │   │   ├── dao/NotificationDao.kt          # SQLite Data Access Object
│       │   │   │   └── entity/NotificationEntity.kt    # Notification & Preference entities
│       │   │   ├── service/NotificationListener.kt     # Interceptor + Recall Radar
│       │   │   ├── service/CodeExtractor.kt            # Finds the one-time code in a message
│       │   │   ├── service/CaptureMemory.kt            # What was already taken from each notification
│       │   │   ├── service/KeywordMatcher.kt           # Keyword Radar: whole words, Turkish-aware
│       │   │   ├── service/InstantAlertPlan.kt         # What an alert may show (quiet while the vault is on)
│       │   │   ├── service/CopyCodeReceiver.kt         # The alert's "Copy code" button
│       │   │   ├── service/TextFolding.kt              # Turkish-aware lower case, shared
│       │   │   ├── service/NotificationImageStore.kt   # Keeps message photos (photo vault)
│       │   │   ├── service/NotificationEvents.kt       # Live updates to the open archive
│       │   │   ├── vault/BiometricGuard.kt             # Fingerprint unlock via a Keystore key
│       │   │   ├── widget/NotificationWidgetProvider.kt# Android Home Screen Widget
│       │   │   ├── worker/RetentionWorker.kt           # WorkManager daily cleanup job
│       │   │   ├── worker/CodeShredWorker.kt           # WorkManager OTP shredder
│       │   │   └── data/restore/RestoreDedup.kt        # Restore skips rows already archived
│       │   └── res/                                    # Widget layouts, icons & XML strings
│       └── test/                                       # Kotlin unit tests (JVM)
├── lib/
│   ├── data/
│   │   ├── repositories/notification_repository.dart# MethodChannel communication bridge
│   │   └── services/
│   │       ├── backup_service.dart                 # AES-256 backup & restore logic
│   │       ├── alert_permission.dart               # May the app post its alerts? (Android 13+)
│   │       ├── device_quirks.dart                  # Phone makers with background rules (Xiaomi)
│   │       └── vault_service.dart                  # Vault PIN: PBKDF2 hash & attempt limit
│   ├── domain/
│   │   ├── apps/known_apps.dart                    # Verified names for apps not installed
│   │   └── models/                                 # Notification, Conversation, AppInfo & Stats
│   ├── l10n/
│   │   ├── app_en.arb                              # English localization template
│   │   ├── app_tr.arb                              # Turkish localization
│   │   └── generated/                              # flutter gen-l10n output (checked in)
│   ├── presentation/
│   │   ├── providers/                              # State management (Provider)
│   │   ├── screens/                                # Chats, Notifications, Apps, Statistics, Settings…
│   │   ├── theme/                                  # Material 3 theme, AppTokens, spacing & radii
│   │   ├── util/chat_time.dart                     # "14:05 / Yesterday / Monday" chat times
│   │   └── widgets/                                # AppCard, ChatAvatar, Heatmap, Recent codes…
│   └── main.dart                                   # App entrypoint & theme initialization
├── test/                                           # Automated unit and widget tests
├── tools/notification_simulator/                   # Test app that posts & unsends photo messages
├── .github/workflows/ci.yml                        # CI: analyze, tests, Kotlin unit tests
├── pubspec.yaml                                    # Dependencies & asset declarations
├── LICENSE                                         # MIT License
└── README.md                                       # Project documentation
```

---

## 🧪 Testing

Run all unit and widget tests with:

```bash
flutter test
```

Test suite includes:
- **`notification_model_test.dart`**: Model deserialization, copyWith, tags, OTP flags, plus the Recall Radar / Code Shredder columns (including rows written before the v7 migration).
- **`notification_provider_test.dart`**: Archive filtering, the `recalled` filter mode, the guarantee that the shred pass runs *before* the archive is read — and never blocks it if it fails — that an older reload finishing last never hides what just arrived, and that the app chips put the busiest apps first.
- **`backup_service_test.dart`**: AES-256 round-trip, per-backup random salt and IV, the MAC refusing a file with one changed character in its salt, IV, ciphertext or MAC (and a lowered iteration count), the iteration-count cap, restoring 2.0.0 (`NKENC2`) and legacy (pre-PBKDF2) backups, invalid passphrase rejection, skipped duplicates, corruption handling, and the Settings choices a backup carries (backups made before 2.0.4 carry only the keywords and cleanup).
- **`settings_provider_test.dart`**: SharedPreferences persistence for retention days, keyword radar, biometric flags, and the code-shred window; when the app asks Android for notification permission (once at first start, again when alerts are switched on, never while they are off) and when it says alerts are blocked; taking on a restored backup, in Settings and on the native side, with a keyword added afterwards joining the restored ones.
- **`app_info_model_test.dart`** / **`stats_model_test.dart`**: App preferences, snooze state, and the statistics aggregates (including a given day's count, for today versus yesterday).
- **`conversation_test.dart`**: What counts as a message (group summaries never do), grouping by app and chat name — with "(2 messages)" counters stripped — and chats sorted by their latest message.
- **`chat_time_test.dart`**: Chat times and day headers — a time today, *Yesterday*, a weekday within the week, a date after that — counted in calendar days.
- **`vault_service_test.dart`**: PIN format, salted hashing (the PIN itself is never stored), the attempt limit and escalating lockout, and that a restart does not reset it.
- **`vault_provider_test.dart`**: Fingerprint unlock only ever on top of a PIN, how an unlock attempt ended, and the round trip to Android's fingerprint settings.
- **`vault_lock_screen_test.dart`**: Re-lock timing, and the lock covering any screen left open on top — unlocking returns to it.
- **`pin_pad_test.dart`**: The keypad, length limits, the wrong-PIN reset, and the lockout countdown format.
- **`recent_codes_widget_test.dart`**: OTP filtering, copy-to-clipboard actions, and auto-masking timer.
- **`noise_pop_screen_test.dart`**: Pop the noise — which apps become bubbles and how big, scoring, the summary and its "turn down" button, playing again, and that the game stops asking for frames once it is over.
- **`animated_counter_test.dart`** / **`app_navigation_bar_test.dart`**: Counting up, reduced motion, same-width digits; the four tabs, the unread badge (capped at 99+), the selected tab announced to screen readers, and an indicator that stops sliding when animations are removed.
- **`listener_status_provider_test.dart`**: Nothing happens while Android delivers; a dropped listener is bound again; the warning shows only when that did not help, clears as soon as Android binds, and stays away while notification access is off.
- **`accessibility_test.dart`**: The design audit — Chats, a chat with a deleted message, Notifications, Apps, Statistics, Settings and the notifications-not-arriving banner, each rendered in the dark and the light theme in Turkish with realistic data, against Flutter's text-contrast (WCAG AA), 48 dp touch-target and tap-label guidelines.
- **`app_picker_screen_test.dart`**: The first-run picker — which apps start ticked, keeping and skipping, search, and that anyone already keeping an app is never asked.

The Kotlin code extractor, keyword matcher, code shredder masking, alert plan, restore de-duplication and capture memory have JVM unit tests of their own (run from `android/`):

```bash
./gradlew :app:testDebugUnitTest
```

- **`CodeExtractorTest.kt`**: English and Turkish messages (upper case, without Turkish letters), codes before or after the word or split in two, and the traps — phone numbers, amounts, years, dates and times.
- **`RestoreDedupTest.kt`**: Restoring onto the archive a backup came from adds nothing; only missing rows are added, in order; rows repeated inside a backup count once; same moment with different text, or the same text from another app, is kept.
- **`CaptureMemoryTest.kt`**: The first post of a chat gives every message, a re-post only the new one, and a message that arrived late with an older time still counts; a message deleted from the archive is not taken again; each notification is remembered on its own and only the most recent ones are kept; the memory survives the app being stopped, and an unreadable one starts empty.
- **`KeywordMatcherTest.kt`**: Turkish capitals (`İADE`, `IŞIK`) and messages without Turkish letters match the keyword as written; English stays English; only whole words count; keywords of several words or with symbols are found as written.
- **`CodeShredderTest.kt`**: A code in one piece, or split in two by a space or a dash, loses every digit; a longer number such as an SMS sender is not read as a split code; short numbers stay.
- **`InstantAlertPlanTest.kt`**: A captured code is shown and can be copied; with the vault on an alert shows no code, title or sender and has no copy button; a code alert without a code falls back to the title, then to the generic text.

`flutter analyze` is clean — zero infos, warnings or errors.

**Continuous integration** ([`ci.yml`](.github/workflows/ci.yml)) runs on every pull request and every push to `main`: `flutter analyze`, `flutter test`, a check that the checked-in translations match `flutter gen-l10n`, and the Kotlin unit tests.

> The rest of the Kotlin layer (listener, workers, widget, Room migrations) has no automated tests. Migration `v6 → v7` in particular is worth exercising once on a device that already has data before shipping.

---

## 📄 License

This project is licensed under the **MIT License** - see the [LICENSE](LICENSE) file for details.

```
Copyright (c) 2026 Berk Elmalı
```

---

<div align="center">
Made with ❤️ by <a href="https://github.com/berkelmali">Berk Elmalı</a>
</div>
