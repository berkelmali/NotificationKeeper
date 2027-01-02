# 🛡️ Notification Keeper

<div align="center">

![Notification Keeper Banner](https://raw.githubusercontent.com/berkelmali/NotificationKeeper/main/assets/logo.png)

**A modern, privacy-first notification management, OTP extraction, and analytics vault for Android.**  
*Built with Flutter, Kotlin, Room DB and Material 3.*

[![CI](https://github.com/berkelmali/NotificationKeeper/actions/workflows/ci.yml/badge.svg)](https://github.com/berkelmali/NotificationKeeper/actions/workflows/ci.yml)
[![Version](https://img.shields.io/badge/version-2.9.2-6366F1)](CHANGELOG.md)
[![GitHub License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Dart SDK](https://img.shields.io/badge/Dart%20SDK-%5E3.10.7-02569B?logo=dart)](https://dart.dev)
[![Kotlin](https://img.shields.io/badge/Kotlin-Android-7F52FF?logo=kotlin)](https://kotlinlang.org)
[![Room Database](https://img.shields.io/badge/Storage-Room%20DB%20v12-4285F4?logo=sqlite)](https://developer.android.com/training/data-storage/room)
[![Security](https://img.shields.io/badge/Security-AES--256%20%2B%20PIN%20%2B%20Fingerprint-10B981)](#-security--privacy-first-architecture)
[![Localization](https://img.shields.io/badge/Languages-EN%20%7C%20TR-purple)](#-11-multi-language-support--material-3-design)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](https://github.com/berkelmali/NotificationKeeper/pulls)

[The App](#-the-app-at-a-glance) • [Features](#-key-features) • [Architecture](#-system-architecture) • [Getting Started](#-getting-started) • [Security](#-security--privacy-first-architecture) • [Project Structure](#-project-structure) • [License](#-license)

</div>

---

## 📌 Overview

**Notification Keeper** is an all-in-one notification history, security vault, and analytics application for Android. It seamlessly intercepts and organizes incoming system notifications in the background—ensuring you **never miss an important message, deleted chat, OTP verification code, or time-sensitive alert again**.

Everything runs **locally on your device**. No tracking, no ads, and no telemetry. The app opens a connection only if you pair it with a second phone of yours (the Device Bridge, off unless set up), and then only to a server of your own that cannot read what passes through it.

Two things set it apart from a plain notification log: the **[Recall Radar](#-12-recall-radar--catch-deleted-messages)** flags messages whose sender tried to unsend them, and the **[Code Shredder](#-13-code-shredder--ephemeral-verification-codes)** destroys captured verification codes once they expire, so yesterday's archive stops being today's liability.

---

## 🧭 The App at a Glance

Four tabs, each answering one question:

| Tab | The question it answers | What is on it |
|---|---|---|
| 💬 **Chats** | *What did people write to me?* | Messages grouped by person or group, and app, newest chat first, like a messenger. Each row shows the last message, how many are unread and how many the sender deleted. A search finds the message itself and opens the chat right there. A long press gives a chat a name of your own, merges two chats with one person, pins or hides it. Inside a chat, which can be searched too and shared as text, messages sit in bubbles under day headers, photos and stickers are shown in place, an emoji on its own is drawn large, and a message the sender deleted stays readable, marked with how long after it was sent they deleted it. |
| 🔔 **Notifications** | *What arrived, from anything?* | The whole archive: search with recent searches, a date range, filters (unread, starred, photos, deleted by sender, tagged, by tag, by app) and the recent codes ribbon. Swipe to delete — with a real undo. |
| 📱 **Apps** | *Who is making the noise?* | Today's activity compared with yesterday, opening full statistics; *Pop the noise*; and which apps are kept, the loudest first. |
| ⚙️ **Settings** | *What is kept, who can see it, when am I told?* | Grouped by decision: Privacy (vault, code shredder, notification access), Alerts (keyword radar, quiet hours), Less noise (rules, digest, why something was not kept), Photos and files (downloaded media, gallery, storage limit), Storage (retention, backup), Appearance and About. |

---

## ✨ Key Features

### 🔔 1. Intelligent Background Interception
- **Native Android Listener**: Hooks directly into Android's `NotificationListenerService` for lightweight, zero-latency background logging without draining battery.
- **Ready From Day One**: Right after access is granted, a one-time picker asks which apps to keep, with chat apps and the phone's default SMS app (whatever its brand) already ticked — so the archive is not empty until someone finds the Apps tab.
- **Smart Chat Parser**: Accurately extracts real senders and content from messaging apps (e.g., WhatsApp, Telegram, Signal), filtering out noisy group-summary updates, ongoing system tasks and paused music players. A progress bar is kept once a day, not once per percent.
- **Stays Connected**: Notification access can be on while Android has stopped delivering — Xiaomi phones do this when they stop an app in the background. The app checks every time it opens and, if its listener was dropped, switches it off and on, the one change that makes Android bind it again. Whatever arrived meanwhile and is still in the notification shade is saved as soon as it is back, and again whenever the app comes to the front. If the listener cannot be brought back, the app says so at the top of every tab, with the fix for the phone it runs on. On Xiaomi, Redmi and POCO, Settings also shows how to keep it running (Autostart, Battery saver).
- **Every Message of a Chat**: A chat notification carries the chat's recent messages, not only the newest. Each one is kept, once, by its own time and text, so a burst of messages, or a stretch when Android was not delivering, loses nothing that is still showing. A message deleted from the archive does not come back with the chat's next message.
- **Your Answers Too**: What you answer from the notification stands on your side of the chat, as in any chat app, and never raises an alert. What you write inside the chat app itself appears in no notification, so it is not in the archive.
- **A Group Is One Chat**: Android titles a group's notification after whoever wrote last ("Family: Ayşe", then "Family: Mehmet"), and WhatsApp adds the unread count ("Family (3 messages): Ayşe"). They are read as one chat called "Family", with each writer's name above their message. Only a number that counts messages is left out of a name, so "Parents (2nd grade)" and "Parents (3rd grade)" stay two groups.
- **Photos and Stickers, Even Late Ones**: Photos in messages and `BigPictureStyle` pictures are saved to protected app-internal storage, with an in-app zoomable viewer. Chat apps often post a photo message first and add the photo once it has loaded; it is then added to the message that is already there. Every photo of an album is kept, although chat apps give them all the same text and time. Stickers keep their see-through background and are shown whole.
- **What Chat Apps Download, Too**: Videos, voice messages and documents are in no notification; the chat app downloads them to a folder of its own. *Settings > Photos and files > Videos, voice messages, documents* lets you pick that folder in Android's own folder picker. From then on a private copy is taken as soon as something arrives, and it stays when the sender deletes the message for everyone. Off by default, no permission, and nothing else on the phone can be read. A file is matched to its message by kind, name and time, and the details say so.
- **Also What Comes Late**: Without automatic download, a chat app gets a photo when its chat is opened. That moment is noticed, and what is downloaded then goes to that chat's messages, even days later. Where the numbers do not match, nothing is guessed.
- **Find the Picture**: Where a message still only says *sent a photo*, its details and the chat offer to look for it: again in that folder, among what was downloaded after the message, or anywhere on the phone. If there is nothing, it says so and names the folder it looked in.
- **One Gallery**: Every photo, video, voice message and document kept, from every app, by month. Voice messages play in place, the rest opens in the app that can show it. Pick several to save them to the phone, share them, or delete the files and keep the messages.
- **As Much Room as You Give It**: An optional storage limit removes the oldest files first. What is starred or was deleted by its sender stays.

### 🔢 2. Smart OTP & Verification Code Radar
- **Instant Code Detection**: Finds the 4–8 digit one-time code by its distance to a code word — in English and Turkish (also typed without Turkish letters), plus a few other languages — and ignores what only looks like one: the sender's phone number, call-centre numbers, amounts of money, times, dates and years.
- **Recent Codes Ribbon**: Displays captured codes at the top of the archive for 1-tap clipboard copying.
- **Copied Out of Sight**: Wherever a code is copied, the copy is marked sensitive: Android 13 and later keep it out of the clipboard preview, and keyboards that honour the mark out of their suggestions.
- **One Tap from Anywhere**: A Quick Settings tile and a small home screen widget copy the last code, if it is no more than 15 minutes old. Neither shows it, and with the vault on neither hands it out.
- **Clipboard Emptied Again**: *Settings > Verification codes* can empty the clipboard a minute after a code was copied. Off by default: Android does not let an app in the background see what is on the clipboard by then, so something copied since goes too.
- **Auto-Masking Privacy**: Masked previews hide sensitive codes after copying to protect your privacy from shoulder surfers.

### 📡 3. Keyword Radar & Instant Alerts
- **Priority Keyword Engine**: Define custom keywords (e.g., `urgent`, `bank`, `security`, `code`, `transfer`). They are matched as whole words the way they are meant in Turkish and English: `iade` finds `İADE`, and `ödeme` also finds an SMS written without Turkish letters.
- **Instant Local Alerts**: Receive prioritized heads-up notifications whenever high-priority keywords or OTP codes are intercepted.
- **Copy Code from the Alert**: A code alert has a *Copy code* button. The code goes to the clipboard and the alert clears — no need to open the app.
- **Sounds of Its Own**: You can hear what came before you look: a code, any other alert and a call on the paired phone each have their own short chime, made for this app by [`tools/chimes`](tools/chimes/make.py). Android's notification settings can give each of them another sound, or none.
- **Straight to the Message**: Tapping an alert opens the message it is about, in its chat, between what was said before and after; anything that is not a message opens its details. A row of the home screen widget does the same. With the vault on, it opens once the vault does.
- **Allowed, or Said So**: From Android 13 an app must ask before it may post notifications. The app asks once, after first-run setup (and again whenever alerts are switched on). If Android blocks them, Settings says so under the alerts switch, with an *Allow* button that opens Android's own notification settings once the system will no longer ask — alerts never fail silently.

### 🔐 4. Security Vault
- **A PIN of Its Own**: Turning the vault on starts with creating a 4–8 digit PIN — the vault's own registration. Only a salted PBKDF2-HMAC-SHA256 hash is stored, and five wrong tries start an escalating lockout (30 seconds up to an hour). It goes by how long the phone has been on, so neither setting the clock ahead nor a restart shortens it.
- **Fingerprint Unlock, Any Number of Fingers**: Every fingerprint saved in Android opens the vault, and *Add or manage fingerprints* goes straight to Android's own fingerprint list — apps cannot enrol fingers themselves. Unlocking runs through an Android Keystore key that Android destroys when another biometric is enrolled, so a finger added later is refused until the PIN has been entered. Weak (class 2) face unlock never opens it.
- **Covers Everything**: The lock sits above the app's navigator, so a photo left open in the viewer or an open sheet stays hidden, and unlocking returns to the same screen. While the vault is on, the app switcher shows a blank card instead of the archive. Android 13 and later can hide just the card; on older versions the same protection also blocks screenshots while the vault is on.
- **Block Screenshots**: A switch of its own, vault or not: no screenshots or screen recordings of the app, and nothing of it among the recent apps, on every Android version. With a vault, switching it off takes the PIN.
- **Forgot PIN**: The phone's own PIN, pattern or password confirms it is you, then you choose a new PIN — which makes the vault as strong as that screen lock, and Settings says so. A fingerprint or a face does not count here, since it may be one the vault refuses. Before Android 11 a prompt cannot leave them out, so there they have to be removed from the phone first, which takes the screen lock as well.
- **Auto Re-Lock**: The vault re-locks itself after the app has been in the background for 30 seconds — it is not a once-per-boot prompt. Short enough to be a real lock, long enough that hopping to another app to type a captured code does not demand a fingerprint on the way back. It can also be at once, after a minute or after five, and *Lock now* does not wait at all. Back on the lock leaves the app and closes nothing under it.
- **Configurable Protection**: Toggle security on/off directly from Settings.
- **Hidden Apps**: Apps you pick stay out of the chats, the archive, Statistics, the gallery, every search, the widgets and exports, until the PIN is entered for them; leaving the app hides them again at once. Their notifications are kept all the while, and alerts for them say only that something came. The phone's own shade still shows them. A backup has them in it, so making one asks for the PIN first, and wherever it is restored they stay hidden — on a phone without a vault too, where the app says how many there are and offers to set one up.
- **Wrong PINs Are Told About**: After unlocking, the app says once how often a wrong PIN was tried since you were last here, and when. The last twenty are listed in Settings.
- **Quiet Alerts**: While the vault is on, alerts only say that something arrived — no code, no title, not who deleted a message, and no *Copy code* button. Switching it on takes back the alerts from before.
- **Widget Included**: While the vault is on, the home screen widget shows that the archive is locked instead of the latest notifications.

### 📊 5. Comprehensive Analytics & Heatmap
- **Activity Heatmap**: 24-hour visual intensity grid illustrating peak notification traffic.
- **Weekly Trends & Charts**: Interactive bar charts powered by `fl_chart`.
- **Key Metrics**: Real-time counters for Total, Today, Weekly, Unread, OTP Codes, Priority Alerts, and Quiet Hours filters.
- **App Breakdown**: View and rank which apps generate the most notifications.
- **Spending** (off by default): This month's total from what your banks write, by currency, next to last month's. Read on the phone and nowhere else; the app and the text message of one bank count as one payment, and refunds, refusals and what is left of a limit do not count.
- **The Week at a Glance**: Which hours of which days are busiest, over the last 30 days, with the busiest one named in words.

### 🔍 6. Advanced Search, Filters & Organization
- **Full-Text Search**: Instant search across titles, message content, senders, and tags. It does not mind Turkish letters: `isik` finds `IŞIK`, and `hala` finds `hâlâ`.
- **Search Filters**: `app:`, `from:`, `is:unread`, `is:starred`, `is:deleted`, `has:photo`, `has:voice`, `has:link`, `has:code`, `before:` and `after:` narrow a search down, and words in quotes are looked for each on their own. They are offered under the search field, so nobody has to know them by heart.
- **Several at Once**: A long press picks notifications; then they are starred, marked as read, copied or deleted together, with one undo. A swipe to the right stars, a swipe to the left deletes.
- **Found Where It Was Said**: Searching the chats shows the message that was found, not the last one, with the words marked. Opening it leads to its place in the chat, however far back. Inside a chat the search lists every match; tapping one shows it among the messages around it.
- **Chats Your Way**: A long press on a chat gives it a name of your own (a search still finds it by the one its app has), pins it to the top, or moves it to the *hidden chats* at the end of the list. When one person writes from two apps or numbers, their chats can be merged into one, in the order things were said, each message with the app it came from. All of it can be undone; the archive itself is not changed.
- **Unread Means Unseen**: A message counts as read once it has been on the screen. Whoever reads further up keeps their place while new ones arrive, and a button with their number leads down to them.
- **Mark All as Read**: One tap marks what is on show, and only that: with a search or a filter on, the rest stays unread. It can be undone.
- **What a Chat Holds**: Its menu leads to every picture kept from it, to what was deleted in it and to its links, each on its own. *Share as text* writes the chat out day by day, with times, senders and what became of deleted and edited messages.
- **Links, Numbers and Addresses**: The details of a notification offer what can be tapped in it: a link, a phone number, an e-mail address, an IBAN to copy. The other app opens it; this one does not go there itself.
- **Parcels** (off by default): What carriers write about a parcel, put together in one row at the top of Notifications: where it is, the tracking number and the courier's code.
- **Date Range Picker**: Filter logs between specific start and end calendar dates.
- **Multi-Tag System**: Add custom color-coded tags (`Important`, `Work`, `Personal`, `Finance`, `Social`, etc.).
- **Starred Items**: Star critical notifications for quick bookmark access.
- **Chronological Grouping**: Clean grouping by Today, Yesterday, This Week, the Last 30 Days, and Older.

### ⏳ 7. Granular App Controls & Quiet Hours
- **Per-App Monitoring**: Selectively enable or disable notification recording for specific apps.
- **Per-App Pause**: Stop saving one app for 1, 8 or 24 hours. The phone still shows its notifications; the Apps tab says until when they are not being kept. What came meanwhile stays out afterwards too, even while its notification is still showing.
- **From the List**: A long press on an app pauses it without opening its details, and the details have a search of their own and *Delete all from this app*.
- **Quiet Hours (Do Not Disturb)**: Schedule quiet windows where notifications keep being archived but no instant alert popup is raised. Nothing is dropped — Statistics shows how many were captured quietly.
- **Rules**: *Settings > Less noise > Rules* does something with every notification that fits, by app, by words and by time of day: star it, tag it, always alert, keep it and clear it from the phone's shade, hold it for the digest, or do not keep it at all. The screen says how many notifications in the archive a rule fits before it is saved, and ready-made ones for parcels, ads, spending and nights are a start. A verification code, or anything with one of your keywords in it, is never cleared or left out.
- **Digest**: What rules hold back is told about together, at the times you choose, instead of one sound at a time.
- **Remind Me**: Any notification can come back in half an hour, tonight, tomorrow or at a time you pick, and once more an hour later with one tap. No exact-alarm permission: it can be up to ten minutes late, or an hour while the phone lies untouched and sleeps deeply. While Android blocks the app's notifications, reminders and the digest wait instead of getting lost, and the app says so.
- **Why Was It Not Kept?**: What became of the last 200 notifications: kept, app switched off, paused, a progress bar, a group header… Without their texts, in memory only. One that is not even listed there never reached the app.
- **Does It Work?**: Above that list, for how much of the last 7 days Android delivered notifications, and when it did not: a phone that stops the app in the background leaves a gap there. Time the phone was off does not count. *Send a test notification* sends one through Android to the app itself and says whether, and how fast, it arrived. It is not kept and makes no sound.

### 🧹 8. Automated Data Hygiene & Retention
- **WorkManager Auto-Cleanup**: Set automated background retention policies (Keep Forever, 3, 7, 30, or 90 days).
- **A Time of Its Own per App**: On an app's page, 1, 7, 30 or 90 days or forever, whatever is set for all the others; it counts while the general cleanup is off as well.
- **Keep Only the Title**: Of an app chosen for it, that something came, from whom and when is stored, and never what it said: no text, photo, file or code. Rules and keywords still look at the text as it arrives. A paired phone gets the title only, too. What was stored before stays.
- **Orphan File Cleanup**: Automatically purges obsolete image attachments when older notification records expire.
- **Starred Means Kept**: Neither automatic cleanup nor *Clear old notifications* ever removes a starred notification — or its photo.

### 💾 9. Backup, Restore & Export
- **Encrypted Round-Trip Backups**: Export your entire archive to a portable `.nkbackup` file, together with the kept apps and the settings: Keyword Radar, cleanup, quiet hours, code shredder, photo vault and alerts, how the chats are named, merged, pinned and hidden, the rules, and what was chosen for single apps. Restoring puts them all back, in Settings too; backups from earlier versions still restore what they carry.
- **Photos and Files Too**: A backup can take along what the app kept of photos, videos, voice messages and documents, each encrypted and sealed by itself, and written and read without ever being in memory as a whole. If one is damaged, or the file was cut off, the others still come back, and the message says how many did not. A notification that is there already without its photo gets it. On by default for a backup made by hand, off for the automatic one.
- **Automatic Backup**: Daily, weekly or monthly, into a folder you pick in Android's own folder picker, without the app being open. Always encrypted; the last five of this phone are kept. If that folder is one your cloud or computer app keeps in step, the copy leaves the phone, without this app sending it anywhere. A notification says so when it can no longer be written.
- **Read It on a Computer or an iPhone**: [`tools/backup_viewer`](tools/backup_viewer/index.html) opens a backup in the browser: chats, search, deleted messages, CSV and print. Hidden chats are folded away at the end of the list, as in the app, and left out of the CSV until they are unfolded or searched for. Nothing to install: on a computer `index.html` is enough. Served from a site, *Add to Home Screen* keeps it on an iPhone, where it also opens without internet, is covered while another app is in front, and closes after five minutes away. Photos and files are only counted there, not shown. The page forbids the browser any connection, so the backup stays on the device.
- **No iPhone Version of the App**: iOS shows an app only its own notifications, so there is nothing there to keep. What an iPhone can do is read what an Android phone kept, and receive over the Device Bridge what arrives on one.
- **AES-256-CBC Encryption, Authenticated**: Optional passphrase protection, with the keys stretched through PBKDF2-HMAC-SHA256 over a per-file random salt, and an HMAC-SHA256 over the whole text: a backup changed in any way is refused before anything is restored. Photos and files carry an HMAC each, bound to this backup and to their place in it.
- **No Duplicates**: Restoring the same backup twice — or onto the phone it came from — adds nothing; the message says how many were already there.
- **Data Export**: Export notification records to **CSV** or **JSON** for external audits or spreadsheets. A cell that a spreadsheet would read as a formula (starting with `=`, `+`, `-` or `@`) is written as plain text, since notification text comes from other apps. Excel opens the CSV with Turkish letters and emoji intact.
- **No Copies Left Behind**: Passing on an export, a backup, a chat or a photo takes a file in the app's cache for the other app to read. It is deleted after an hour, and at once by *Delete all notifications* — a deleted message or a shredded code does not live on in it.

### 📱 10. Native Home Screen Widget
- **Launcher Widget**: Native Android AppWidget (`NotificationWidgetProvider`) displaying the 4 most recent notifications right on your home screen with real-time updates — or, while the vault is on, only that the archive is locked. Tapping a row opens that notification, and a long message is never cut in the middle of an emoji.

- **Shortcuts**: A long press on the app's icon leads to the search, the deleted messages and the gallery.

### 🌐 11. Multi-Language Support & Material 3 Design
- **Languages**: Full localization for English (`en`) and Turkish (`tr`), covering the Flutter UI as well as the alerts the native listener posts.
- **One Colour System**: The whole light and dark colour scheme is generated from a single brand indigo (Material 3, `DynamicSchemeVariant.fidelity`), plus two extra tones for *deleted* and *success* derived the same way. No screen picks its own colours, so nothing drifts between screens or themes.
- **True Black and Your Wallpaper's Colours**: Two switches under *Appearance*: pure black in the dark theme for OLED screens, and the colour Android 12 and later take from the wallpaper. Text contrast is tested for both, in every hue.
- **Familiar Components**: The standard Material 3 navigation bar (with an unread badge on Chats), large titles that collapse on scroll, pill-shaped search fields, filter chips, segmented buttons for theme and language, and card-shaped skeleton loaders.
- **Motion With Manners**: The navigation indicator slides between tabs (with a haptic tick), a new tab fades in with a slight zoom, and counters count up in same-width digits so they never jitter. Android's *Remove animations* setting turns all of it off.
- **Accessible, and Tested That Way**: Every main screen is rendered in both themes, in Turkish, with realistic data, and checked by an automated test against WCAG AA text contrast, Android's 48 dp touch target and a label on everything that can be tapped. Every key of the vault's PIN pad and every tab can be pressed with TalkBack, and the selected tab is announced as selected.

### ↩️ 12. Recall Radar — Catch Deleted Messages
- **Three Signs, Read Together**: A chat app shows a deletion in one of three ways, and each is recognised. It pulls the whole notification back (the only message was deleted), it posts the chat again without that message, or it puts a line like *This message was deleted* in its place. The archived copy is flagged as **Deleted by sender**, and the notice that took its place is not kept as a message.
- **Your Copy Survives**: The message text was already saved; only the fact that someone tried to take it back is new information.
- **Dedicated Filter & Alert**: A *Deleted by sender* filter appears in the archive as soon as something is withdrawn, the chat's row counts the deleted messages, Statistics tracks them, and an optional instant alert tells you the moment it happens.
- **Still Readable in the Chat**: In Chats, the deleted message keeps its place in the conversation, outlined and marked with how long it lasted (*Deleted by sender after 14 s*) — photo included.
- **What It Said Before**: A message its sender edits stays one message, marked *Edited*. A tap shows what it said before, every version of it, and a search finds those words too.
- **Reading Is Not Deleting**: Messages that leave from the top of a chat, or several at once, were read on another device, and a chat you have just opened from here was read by you. An SMS cannot be taken back, so the phone's SMS app is left out.
- **While It Shows**: A deletion can only be noticed while the notification is still there. Once the chat was opened in its app, Android says nothing about what is deleted later; the chat's menu says so when it has nothing to list.
- **Honest by Design**: Apps also cancel their own notifications innocently. When a chat comes back without a message or with a notice in its place, the alert says it was deleted; when the whole notification merely disappeared within a minute, it says the message **may** have been deleted. Somebody can also just write *Message deleted*: a line that cannot be traced to a message is kept like any other.
- **Answer from Here**: While the notification a message came with is still in the phone's shade, the chat has a field to answer it. The answer goes out through that notification, the way Android's own quick reply does; once it is gone, the field says so and keeps what was typed.

### 🔥 13. Code Shredder — Ephemeral Verification Codes
- **Self-Destructing OTPs**: A one-time code is useless a minute after it arrives but stays dangerous forever. Choose a shred window (5 minutes, 15 minutes, 1 hour, 1 day, or off) and expired codes destroy themselves.
- **Real Destruction, Not Masking**: The digits are `UPDATE`d out of the database row — `extractedCode` is nulled and every code in the body (4-8 digits in a row, or split in two like `482 913`) is replaced with bullets, and in the title too when one stands there; the home screen widget and an open archive update at once. They are gone from the archive, from CSV/JSON exports, and from any backup taken afterwards.
- **And From Everywhere Else in the App**: The alert with the code and its *Copy code* button goes too, and so does a reminder of it. The number the app recognises the message by is made anew from the text without the code, since the code could be worked out from the old one, and the database's own log file is emptied, after every deletion as well.
- **History Survives**: The notification row is kept, so the archive still records *that* a code arrived, from whom and when. The sender's number is not a secret and stays, so the codes of different numbers do not end up in one chat. Only the secret is destroyed.
- **Runs While Closed**: A WorkManager job shreds on a schedule; the app also runs a pass whenever it comes to the front and on every archive refresh, so nothing expired is ever drawn on screen.
- **Except for the Courier**: A parcel's delivery code (*teslimat kodu*) opens no account and is asked for at the door, so it stays for three days, whatever the window.
- **All of Them Now**: *Destroy all codes now* does not wait for the window, and next to each recent code stands how many minutes it has left.
- **Off by Default**: Destroying data is never turned on behind a user's back.

### 🫧 14. Pop the Noise — a Fun Mode
- **Your Noise, as Bubbles**: The *Pop the noise* card on the Apps tab turns your noisiest apps into floating bubbles, each sized by how many notifications that app sent. They drift and bounce off each other.
- **Burst Them**: A tap pops a bubble with particles, a haptic thump and a `+count` that floats away while the score counts up.
- **Then Do Something About It**: The summary names the loudest app and opens Android's own notification settings for it in one tap — and says plainly that notifications turned off there won't reach the archive either.
- **Calm Mode**: With *Remove animations* on, the bubbles sit still in a grid and simply disappear when tapped.

### 📱 15. Device Bridge (off unless you set it up)
- **Two Phones, One Pocket**: Leave a phone at home and see its notifications, SMS and calls on the one you carry; or both ways. Codes come with *Copy code*, in the alert and in the list, and an alert says when the other phone's battery falls below 15%.
- **A Server of Your Own, Which Cannot Read It**: It goes over your own free [Supabase project](supabase/README.md), encrypted on one phone and opened on the other. No account: a six digit code brings the phones together, a number on both screens shows that nobody is in between, and one tap unpairs them.
- **A Call Sounds Like One**: While the other phone rings, this one does too, for a minute at most, and stops when somebody picks up. Quiet hours keep it silent.
- **You Know Whether It Works**: *Send a test* shows on the other phone the way a code would, and says here whether it got there. A phone that has not been heard of for over an hour, or that ended the pairing, is an alert on the other one.
- **You Pick What Goes**: SMS, or only those with a code, calls, and only the apps you tick, or all but those. Nothing from before the pairing, and nothing that came from the other phone in the first place.
- **Told Apart**: What came from the other phone carries its name, in the archive, in the chats and by its code, and the *Other phone* filter shows it alone.
- **An iPhone Can Receive**: As [a page on its Home Screen](supabase/README.md#an-iphone-as-the-phone-you-carry), with notifications. It cannot send: Apple lets no app read SMS, calls or what other apps notify of.

---

## 🏗️ System Architecture

```mermaid
flowchart TD
    subgraph Android Native [Android Native Layer - Kotlin]
        NLS[NotificationListenerService] -->|Intercepts System StatusBar| NLS
        NLS -->|OTP & Keyword Parser| NLS
        NLS -->|Recall Radar: flags withdrawn messages| ROOM
        NLS -->|Cache Images| FS[(Internal Storage)]
        NLS -->|Persist Records| ROOM[(Room DB SQLite v12)]
        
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
| **Native Android** | Kotlin, Android SDK 36, `NotificationListenerService`, `AppWidgetProvider` |
| **Local Database** | Native Android **Room ORM** (v12 schema migration pipeline) |
| **Background Tasks** | Android Jetpack **WorkManager** (`androidx.work:work-runtime-ktx`) |
| **State Management** | [Provider](https://pub.dev/packages/provider) (`^6.1.5`) |
| **Security & Auth** | [androidx.biometric](https://developer.android.com/jetpack/androidx/releases/biometric) (BiometricPrompt + Keystore), [local_auth](https://pub.dev/packages/local_auth), [encrypt](https://pub.dev/packages/encrypt) (AES-256), [pointycastle](https://pub.dev/packages/pointycastle) (PBKDF2-HMAC-SHA256), [crypto](https://pub.dev/packages/crypto) (SHA-256) |
| **Charts & Visuals** | [fl_chart](https://pub.dev/packages/fl_chart), [shimmer](https://pub.dev/packages/shimmer) |
| **Localization** | `flutter_localizations`, ARB generation (`app_en.arb`, `app_tr.arb`) |
| **File I/O & Sharing** | [file_picker](https://pub.dev/packages/file_picker), [share_plus](https://pub.dev/packages/share_plus), [path_provider](https://pub.dev/packages/path_provider) |

---

## 🔒 Security & Privacy-First Architecture

1. **Offline Unless You Pair a Phone**: Without the [Device Bridge](supabase/README.md) the app connects to nothing; a build without a server configured cannot. With it, notifications go to your other phone encrypted end to end (AES-256-GCM, keys agreed between the two phones). Its [permissions](supabase/README.md#what-the-app-asks-android-for) for SMS and calls are asked for only when you use it. No tracking SDKs, no analytics endpoints, no third-party ads. Android's own cloud backup of apps, which is on unless an app says otherwise, leaves the archive out; moving straight from one phone to another takes it along (Android 12 and later).
2. **Encrypted Backups**: Backup files (`.nkbackup`) can be encrypted with AES-256-CBC under keys derived with **PBKDF2-HMAC-SHA256 (120,000 iterations, random 16-byte salt)**, plus a randomly generated IV per backup, and authenticated with **HMAC-SHA256 over the whole file (encrypt-then-MAC)**, checked in constant time before anything is decrypted. The text is compressed before it is encrypted. The salt and iteration count travel in the file (inside the MAC), so the cost can be raised later without stranding existing backups — and files written by older versions (uncompressed up to 2.9.1, without a MAC in 2.0.0, unsalted SHA-256 before that) still restore. An encrypted backup from 2.9.2 or later needs 2.9.2 or later to be restored.
3. **Vault**: A PIN of its own (salted PBKDF2-HMAC-SHA256, persisted attempt limit), with fingerprint unlock through `BiometricPrompt` and a `CryptoObject` over an Android Keystore key that is invalidated whenever a biometric is enrolled — only the fingers that were on the phone when fingerprint unlock was switched on can open it until the PIN is entered again. Re-locks after 30 seconds in the background, or as soon or late as chosen.
4. **Sandboxed Media**: Kept photos are stored in `context.filesDir/notification_images/`, videos, voice messages and documents in `context.filesDir/notification_files/` — isolated from the public gallery and invisible to other apps. The chat app's folder is only read through the access Android's folder picker grants, which can be taken back at any time.
5. **Ephemeral Secrets**: With the [Code Shredder](#-13-code-shredder--ephemeral-verification-codes) enabled, captured verification codes are destroyed in place once they expire, so an old archive stops being a liability. Nothing of them is left in the app's alerts, its memory of what it has seen, or the database's log.

### Known limits, stated plainly
- **Recall Radar is a heuristic** (see feature 12) — a strong signal that a message was withdrawn, not a guarantee. A message deleted after its notification was read or swiped away leaves no trace to notice, and when one photo of an album is deleted, Android does not say which.
- **On Xiaomi, Redmi and POCO, Autostart has to be on.** Without it MIUI / HyperOS stop the app in the background and Android stops delivering to it. The app reconnects when it opens and then saves what is still in the notification shade; a notification read or dismissed in the meantime is gone.
- **From version 15 on, Android itself hides messages with a verification code** from ordinary apps with notification access, this one included: all they get is *Sensitive notification content hidden*. Android 16 does this to the phone's SMS app only; the first version of Android 15 did it to every chat app. Such a notification is kept once, at the time it was sent, with the reason in its details. Two ways to see codes again, both tried on Android 16:
  - In Android's settings, under *Notifications*, turn off **Enhanced notifications**. That shows codes to every app with notification access, and ends suggested replies and actions.
  - With a computer and [adb](https://developer.android.com/tools/adb), allow this app only, then turn its notification access off and on once. It lasts through a restart of the phone:
    ```bash
    adb shell cmd appops set com.example.notification_keeper.app RECEIVE_SENSITIVE_NOTIFICATIONS allow
    ```
- **Chats are grouped by app and by the name the app puts in the notification's title.** A contact renamed in the phone book starts a new chat, which can be merged with the old one, and an app that puts something other than the chat's name there groups less neatly.
- **Only what a chat app downloads can be kept.** With automatic download off, a video that is deleted before it was opened was never on the phone. Files are matched to messages by kind, name and time, so two that reach two chats at the same moment can be mixed up. View-once media is not written to that folder, and Signal keeps everything to itself.
- **An edit is only seen while the chat's notification is showing.** A message edited after its notification was read or swiped away keeps the text it was first saved with. Two messages of the same moment that change at once cannot be told apart; then the new text is kept as a message of its own.
- The vault is an **access lock**: the archive sits in the app's private storage and is not separately encrypted, and *Forgot PIN* trusts the phone's PIN, pattern or password. Hidden chats are only out of sight, also in the backup viewer.
- **Hidden apps are as safe as the vault's PIN.** On a phone without one, whoever holds it unlocked can set one up and see them. The backup viewer shows them like any other, and backups made before 2.8.5 do not say which apps were hidden.
- **A destroyed code can still be in the SMS app**, and in its notification while that shows: the app only destroys what it keeps itself. If the sender changes nothing but the code in a message whose code was already destroyed, that is not noticed. And where a message was deleted from the archive after its code was destroyed by a version before 2.8.5, the number it was recognised by could not be cleaned up; it goes once 300 newer notifications have come.
- **Version 2.8.5 and earlier cannot open a backup with photos and files.** One made without them they can.
- **A very large automatic backup may not finish**: Android gives work in the background about ten minutes. Half a backup is deleted again, and the ones before it stay.
- **An app kept by title alone** still leaves a short number, worked out from the text, by which a message posted twice is recognised; with a code in it, the number is that of the text without the code. SMS that the Device Bridge sends are a choice of their own and go in full.
- **A large archive opens with its newest notifications.** Until the thin line at the top is gone, the chats, the counts and a search leave out older ones.
- **Parcels and spending are read from texts.** A carrier or a bank that words it differently is missed, and a payment nobody wrote about is not in the total.
- **The automatic backup's password is not stored, but what is derived from it is**, wrapped by an Android Keystore key, since a backup made while nobody is there has to be encrypted with something.
- Backups made **without a passphrase** carry no integrity check — anyone can read and change them. Set a passphrase for a file that will leave the phone.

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
   flutter build apk --release --target-platform android-arm,android-arm64
   ```
   This covers every phone. Without `--target-platform` the APK also carries the x86_64 build, which only emulators use, and is half as large again.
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
│       │   │   ├── backup/AutoBackup.kt                # A backup now and then, into a folder of the user's
│       │   │   ├── backup/BackupWriter.kt              # The same .nkbackup file, written without the app open
│       │   │   ├── backup/MediaBackup.kt               # The photos and files behind it, one sealed piece each
│       │   │   ├── app/ScreenGuard.kt                  # Whether the screen can be captured
│       │   │   ├── data/
│       │   │   │   ├── ArchiveWatch.kt                 # What changed since the app last read the archive
│       │   │   │   ├── AppChoices.kt                   # What was chosen for one app alone
│       │   │   │   ├── database/AppDatabase.kt         # Room DB instance & migration v1-v12
│       │   │   │   ├── dao/NotificationDao.kt          # SQLite Data Access Object
│       │   │   │   └── entity/NotificationEntity.kt    # Notification & Preference entities
│       │   │   ├── media/DownloadedMedia.kt            # Copies what chat apps download, from the folder picked for it
│       │   │   ├── media/MediaMatcher.kt               # Which file belongs to which message
│       │   │   ├── media/KeptFiles.kt                  # The app's own copies, and the room they may take
│       │   │   ├── rules/Rule.kt                       # What the user wants done with which notifications
│       │   │   ├── rules/Planner.kt                    # Digests and reminders, one alarm for whatever is next
│       │   │   ├── service/CaptureLog.kt               # What became of the last notifications, in memory
│       │   │   ├── service/ListenerHealth.kt           # For how much of the week Android delivered
│       │   │   ├── service/SelfTest.kt                 # A notification the app sends itself
│       │   │   ├── service/TitleOnly.kt                # What is left of a notification kept by title alone
│       │   │   ├── service/HiddenApps.kt               # Apps that are shown nowhere without the PIN
│       │   │   ├── service/CodeTraces.kt               # What else is left of a destroyed code
│       │   │   ├── service/ShownAlerts.kt              # Takes back the alert about a destroyed code
│       │   │   ├── service/NotificationListener.kt     # Interceptor + Recall Radar
│       │   │   ├── service/CodeExtractor.kt            # Finds the one-time code in a message
│       │   │   ├── service/CaptureMemory.kt            # What was already taken from each notification
│       │   │   ├── service/ArchiveMatch.kt             # Finds a message's own row, album photos included
│       │   │   ├── service/EditHistory.kt              # What a message said before it was edited
│       │   │   ├── service/OpenRequest.kt              # The message an alert or a widget row opens
│       │   │   ├── service/ChatTitle.kt                # One name for a group chat, whoever wrote last
│       │   │   ├── service/DeletionNotice.kt           # "This message was deleted", in place of a message
│       │   │   ├── service/TextClip.kt                 # Shortens text without cutting an emoji in half
│       │   │   ├── service/KeywordMatcher.kt           # Keyword Radar: whole words, Turkish-aware
│       │   │   ├── service/InstantAlertPlan.kt         # What an alert may show (quiet while the vault is on)
│       │   │   ├── service/CopyCodeReceiver.kt         # The alert's "Copy code" button
│       │   │   ├── service/SensitiveClipboard.kt       # Copies a code without showing it
│       │   │   ├── service/TextFolding.kt              # Turkish-aware lower case, shared
│       │   │   ├── service/NotificationImageStore.kt   # Keeps message photos (photo vault)
│       │   │   ├── service/NotificationEvents.kt       # Live updates to the open archive
│       │   │   ├── vault/BiometricGuard.kt             # Fingerprint unlock via a Keystore key
│       │   │   ├── vault/ScreenLock.kt                 # The phone's own PIN, for a forgotten one
│       │   │   ├── widget/NotificationWidgetProvider.kt# Android Home Screen Widget
│       │   │   ├── worker/RetentionWorker.kt           # WorkManager daily cleanup job
│       │   │   ├── worker/CodeShredWorker.kt           # WorkManager OTP shredder
│       │   │   ├── worker/ExportCleanup.kt             # Deletes the copies made for sharing
│       │   │   └── data/restore/RestoreDedup.kt        # Restore skips rows already archived
│       │   └── res/                                    # Widget layouts, icons & XML strings
│       └── test/                                       # Kotlin unit tests (JVM, some with Android itself)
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
│   │   ├── cards/                                  # Parcels and spending, read out of notifications
│   │   ├── models/                                 # Notification, Conversation, ChatBook, AppInfo & Stats
│   │   └── text/                                   # Turkish-aware search, emoji & photo placeholders
│   ├── l10n/
│   │   ├── app_en.arb                              # English localization template
│   │   ├── app_tr.arb                              # Turkish localization
│   │   └── generated/                              # flutter gen-l10n output (checked in)
│   ├── presentation/
│   │   ├── providers/                              # State management (Provider)
│   │   ├── screens/                                # Chats, Notifications, Apps, Statistics, Settings…
│   │   ├── theme/                                  # Material 3 theme, AppTokens, spacing & radii
│   │   ├── util/chat_time.dart                     # "14:05 / Yesterday / Monday" chat times
│   │   ├── util/chat_transcript.dart               # A chat as text, day by day
│   │   ├── util/message_label.dart                 # A message's text next to its picture, "after 14 s"
│   │   └── widgets/                                # AppCard, ChatAvatar, Heatmap, Recent codes…
│   └── main.dart                                   # App entrypoint & theme initialization
├── test/                                           # Automated unit and widget tests
├── tools/notification_simulator/                   # Test app that posts & unsends photo messages
├── assets/art/                                     # The 3D pictures: padlock, envelope and bell, boxes, glass, the bridge
├── tools/art/                                      # Draws them: Blender 5.3 runs objects.py, then pack.py
├── tools/chimes/                                   # Makes the alert sounds (Python, numpy)
├── tools/backup_viewer/                            # Reads a backup in a browser or on an iPhone, offline
├── tools/bridge_iphone/                            # Receives over the Device Bridge on an iPhone
├── supabase/                                       # The Device Bridge: server, setup, its tests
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
- **`notification_model_test.dart`**: Model deserialization, copyWith, tags, OTP flags, plus the Recall Radar / Code Shredder columns (including rows written before the v7 migration), and what counts as a link.
- **`notification_provider_test.dart`**: Archive filtering, the `recalled` filter mode, the guarantee that the shred pass runs *before* the archive is read — and never blocks it if it fails — that an older reload finishing last never hides what just arrived, that the app chips put the busiest apps first, and that chats stay as they were arranged after a restart.
- **`backup_service_test.dart`**: AES-256 round-trip, per-backup random salt and IV, the MAC refusing a file with one changed character in its salt, IV, ciphertext or MAC (and a lowered iteration count), the iteration-count cap, restoring 2.9.1 (`NKENC3`), 2.0.0 (`NKENC2`) and legacy (pre-PBKDF2) backups, invalid passphrase rejection, a backup written by Android on its own (`test/fixtures`), skipped duplicates, corruption handling, and the Settings choices and chat names a backup carries (backups made before 2.0.4 carry only the keywords and cleanup).
- **`settings_provider_test.dart`**: SharedPreferences persistence for retention days, keyword radar, biometric flags, and the code-shred window; when the app asks Android for notification permission (once at first start, again when alerts are switched on, never while they are off) and when it says alerts are blocked; taking on a restored backup, in Settings and on the native side, with a keyword added afterwards joining the restored ones.
- **`app_info_model_test.dart`** / **`stats_model_test.dart`**: App preferences, pauses, and the statistics aggregates (including a given day's count, for today versus yesterday).
- **`conversation_test.dart`**: What counts as a message (group summaries never do), grouping by app and chat name — with "(2 messages)" counters stripped in any common language, but no other number in a name — a group read as one chat whoever wrote last, a name with a colon left alone, and chats sorted by their latest message.
- **`chat_book_test.dart`** / **`chat_arrange_test.dart`**: Chats named, pinned, hidden and merged, taken back one by one, and carried in a backup; merged chats in the order things were said, no merging in a circle; the list, the hidden chats, and what was deleted in a chat or has a link.
- **`text_folding_test.dart`** / **`message_text_test.dart`**: Search without Turkish letters; what is only a placeholder for a photo and what is a caption; counting emoji, with families, flags, skin tones and keycaps as one each.
- **`chats_test.dart`**: A group with an emoji, a sticker, a caption and a deleted message as it is drawn, and everything on screen marked read in one step.
- **`chat_search_test.dart`** / **`highlighted_text_test.dart`**: A search shows the message it found and opens the chat there; the same inside a chat, with who wrote it; a chat opened anywhere has no empty space around it; the photo grid, and the way to a message's app.
- **`chat_reading_test.dart`**: What is read once it has been seen and what stays unread, the place kept while reading further up, the way to the latest message, and none of it moving the page.
- **`chat_edits_test.dart`**: An edited message opens everything it said before, and a search finds that; the owner's answers on their side, with no code to copy.
- **`open_request_test.dart`**: An alert opens its message in its chat, over what was open and only the last one; with the vault locked it waits for the PIN, unread.
- **`chat_transcript_test.dart`** / **`mark_read_button_test.dart`**: A chat shared as text, with deletions, edits and answers, and its file name; marking what is on show as read, and taking it back.
- **`undo_delete_test.dart`**: The Undo button brings a deleted notification back, is gone before that stops working, and stays longer with a screen reader on.
- **`app_list_provider_test.dart`**: Switching one app or all of them is saved in one step, and taken back when that fails; the list is put in order when it is opened, and an app switched off stays where it is until then.
- **`apps_screen_test.dart`**: The numbers follow the archive as notifications arrive and are deleted; what a search finds is clear of the keyboard, and the search field keeps the focus.
- **`chat_time_test.dart`**: Chat times and day headers — a time today, *Yesterday*, a weekday within the week, a date after that — counted in calendar days.
- **`vault_service_test.dart`**: PIN format, salted hashing (the PIN itself is never stored), the attempt limit and escalating lockout, that neither a restart of the app nor of the phone shortens it, and that the phone's clock has no say.
- **`vault_provider_test.dart`**: Fingerprint unlock only ever on top of a PIN, how an unlock attempt ended, and the round trip to Android's fingerprint settings.
- **`vault_lock_screen_test.dart`**: Re-lock timing, the lock covering any screen left open on top — unlocking returns to it —, and *Forgot PIN* taking the phone's screen lock and no fingerprint instead.
- **`pin_pad_test.dart`**: The keypad, length limits, the wrong-PIN reset, and the lockout countdown format.
- **`recent_codes_widget_test.dart`**: OTP filtering, copy-to-clipboard actions, and auto-masking timer.
- **`noise_pop_screen_test.dart`**: Pop the noise — which apps become bubbles and how big, scoring, the summary and its "turn down" button, playing again, and that the game stops asking for frames once it is over.
- **`animated_counter_test.dart`** / **`app_navigation_bar_test.dart`**: Counting up, reduced motion, same-width digits; the four tabs, the unread badge (capped at 99+), the selected tab announced to screen readers, and an indicator that stops sliding when animations are removed.
- **`tab_stack_test.dart`**: What moves in a tab stands still while another one is on show.
- **`listener_health_card_test.dart`**: The connection over the last week is never rounded up, gaps are told with their length, no week is claimed before there was one, and every way a test notification can end says what it means.
- **`listener_status_provider_test.dart`**: Nothing happens while Android delivers; a dropped listener is bound again; the warning shows only when that did not help, clears as soon as Android binds, and stays away while notification access is off.
- **`accessibility_test.dart`**: The design audit — Chats, a chat with a deleted message, Notifications, Apps, Statistics, Settings, the notifications-not-arriving banner, and a group with an emoji, a deletion and a photo, each rendered in the dark and the light theme in Turkish with realistic data, against Flutter's text-contrast (WCAG AA), 48 dp touch-target and tap-label guidelines.
- **`privacy_test.dart`**: Hidden apps are nowhere until they are asked for and gone again at once, also one that was deleted and brought back; the automatic backup wants a long enough password twice, and tells no folder picked from one that cannot be written to; a link nothing opens is copied; this month's spending next to last month's.
- **`keeping_test.dart`**: What is chosen for one app alone and what it says when that could not be saved; a backup with photos and files, offered with its size, with no room for it, and as the automatic one; screenshots are allowed again only with the PIN, and never by a backup.
- **`archive_parts_test.dart`**: A large archive shows its newest at once and the rest in one go; what comes, goes or is read meanwhile is right in the end; coming back reads only what changed; a part that cannot be read is not taken for the end.
- **`hidden_apps_backup_test.dart`**: A backup with hidden apps in it is made only after the PIN; restored, they are hidden before any of their notifications are back, and without a PIN the app says how to see them.
- **`message_samples_test.dart`** / **`MessageSamplesTest.kt`**: 119 messages in the style of banks, carriers and sign-ins (`test/fixtures/messages.tsv`), half of them traps: return codes, postcodes, customer numbers, offers. One that the app reads wrongly belongs in that file first, and then the rule is changed.
- **`art_test.dart`**: The 3D pictures are there, stay under 1 MB together, and the padlock's strip holds the frames it is cut into.
- **`bridge_art_test.dart`**: The bridge is lit as far as the pairing is and stays dark while the numbers are compared; nothing moves where the phone asks for no motion; the code is read out digit by digit.
- **`cards_test.dart`** / **`text_links_test.dart`**: What carriers and banks write, in Turkish and English, and what only looks like it: refunds, refusals, limits, friends who owe money; links without the sentence's punctuation, phone numbers, IBANs whose check digits are right.
- **`archive_test.dart`** / **`search_query_test.dart`** / **`tools_test.dart`**: Search filters in English and Turkish, tapped or typed; picking several, one undo for all; answering through the notification, and keeping what was typed when it is gone; the week in Statistics.
- **`rule_test.dart`** / **`rules_test.dart`** / **`reminder_test.dart`**: What a rule fits, over midnight too; making, switching off, deleting and bringing back one; the digest and its times; when a reminder can be set for.
- **`backup_viewer_test.dart`**: The backup viewer's page, run by Node.js without a browser: hidden and merged chats, the CSV, a backup the phone encrypted, and one with photos behind it.
- **`gallery_test.dart`** / **`photo_vault_repository_test.dart`**: What was kept, by kind; playing a voice message; deleting files while their messages stay; picking the chat app's folder and giving it back.
- **`app_registry_test.dart`** / **`known_apps_test.dart`**: App names and icons from Android, asked for once and in one go, and the names used when Android has none.
- **`app_picker_screen_test.dart`**: The first-run picker — which apps start ticked, keeping and skipping, search, and that anyone already keeping an app is never asked.

The Kotlin code extractor, keyword matcher, code shredder masking, alert plan, chat titles, deletion notices, text clipping, restore de-duplication, the clean-up of shared files, capture memory, edit history, row matching, the listener and the database upgrades have JVM unit tests of their own (run from `android/`; the last two on Android's own code, through [Robolectric](https://robolectric.org)):

```bash
./gradlew :app:testDebugUnitTest
```

- **`CodeExtractorTest.kt`**: English and Turkish messages (upper case, without Turkish letters), codes before or after the word or split in two, and the traps — phone numbers, amounts, years, dates and times.
- **`RestoreDedupTest.kt`**: Restoring onto the archive a backup came from adds nothing; only missing rows are added, in order; the photos of an album, which share their moment and text, all come back, and only once; same moment with different text, or the same text from another app, is kept.
- **`CaptureMemoryTest.kt`**: The first post of a chat gives every message, a re-post only the new one, and a message that arrived late with an older time still counts; a message deleted from the archive is not taken again; each notification is remembered on its own and only the most recent ones are kept; the memory survives the app being stopped, and an unreadable one starts empty. A message missing from the middle of a chat, or replaced by a notice, counts as deleted; one that left from the top, was edited, or was only stamped anew does not. An older post worked through after a newer one deletes nothing, and a line like "Message deleted" after the notification went away is what somebody wrote. The photos of an album count one by one, a caption repeated after its photo does not, and a photo that could not be read is asked for again. A progress bar's wording counts once a day.
- **`ArchiveMatchTest.kt`**: A message finds its own row: one text sent to two groups in the same second, each photo of an album, a photo first kept without its text, and a code shredded since.
- **`ChatTitleTest.kt`**: A group keeps its name whoever wrote last and however many are unread; a number that is part of a name stays; a chat with one person keeps the notification's own title.
- **`EditHistoryTest.kt`**: Every text a message had, the first first; one whose code was shredded shows no code in its history either.
- **`DeletionNoticeTest.kt`**: WhatsApp's and Signal's lines in English and Turkish, and not a question about one.
- **`TextClipTest.kt`**: Families, flags, skin tones and keycaps are kept whole or left out.
- **`KeywordMatcherTest.kt`**: Turkish capitals (`İADE`, `IŞIK`) and messages without Turkish letters match the keyword as written; English stays English; only whole words count; keywords of several words or with symbols are found as written.
- **`CodeShredderTest.kt`**: A code in one piece, or split in two by a space or a dash, loses every digit; a longer number such as an SMS sender is not read as a split code; short numbers stay; the sender in the title stays, a title with the code in it is wiped.
- **`ExportCleanupTest.kt`**: Exports, backups and shared photos are deleted once they are an hour old, or at once when everything is; a file still being read and other files in the cache are left alone.
- **`InstantAlertPlanTest.kt`**: A captured code is shown and can be copied; with the vault on an alert shows no code, title or sender and has no copy button; a code alert without a code falls back to the title, then to the generic text.
- **`NotificationListenerTest.kt`**: Real notifications through the real listener: bursts, edits by Telegram's and by Signal's way, deletions next to edits, the owner's answers, codes changed by an edit, a restart of the app, pauses, reading a chat in its own app, and attachments that name one of this app's own files.
- **`RuleTest.kt`** / **`RulesInListenerTest.kt`**: The same rules on Android's side, on real notifications: starred, tagged, cleared from the shade, held for the digest, left out, and never a code or a keyword.
- **`MediaMatcherTest.kt`** / **`DownloadedMediaTest.kt`**: Which downloaded file belongs to which message, a private copy that stays when the original goes, one that is gone before it is copied, and a picture of any size.
- **`LastCodeTest.kt`** / **`ReplyTest.kt`**: The last code for the tile and the widget, not with the vault on or once it is old; what the shredder destroys, and the delivery code it leaves for three days; an answer that goes out through the notification's own reply button.
- **`HiddenAppsTest.kt`**: Hidden apps are kept, but in no count, widget, tile or digest, an alert or a reminder says nothing of what they sent, and alerts from before are taken back.
- **`CodeTracesTest.kt`**: A destroyed code is in no alert, no reminder, no file of the database and no number that could be worked back; the chat it came in is still known, after a restart too, and what earlier versions left is cleared once.
- **`AutoBackupTest.kt`**: The keys are PBKDF2's, the file is one the app restores, half a file is not left behind, and only the oldest of its own backups are removed.
- **`MediaBackupTest.kt`**: Photos and files come back on another phone, with a password and without; one that was changed is left out alone, a file cut off gives what was written, those of another backup are refused, and a name in a backup cannot lead out of the app's folder.
- **`TitleOnlyTest.kt`** / **`RetentionTest.kt`**: Of an app kept by title alone no text, photo, file or code is stored, and a chat's messages are still told apart; an app's own time counts before the general one, and what is starred or to be reminded of stays.
- **`ArchiveWatchTest.kt`** / **`ScreenGuardTest.kt`**: Everything that can change about a row is noticed, once; screenshots are blocked by the switch, and before Android 13 by the vault as well.
- **`ListenerHealthTest.kt`** / **`SelfTestTest.kt`**: What counts as an interruption — a stopped app, a dropped listener, not a restart or the night the phone was off — over a clock that is put back too; the test notification arrives by the listener, is not kept and does not stay.
- **`WorkersTest.kt`** / **`WidgetsTest.kt`**: The daily cleanup, the code shredder and the clipboard as WorkManager runs them; the widgets as they look on the home screen, without hidden apps, behind the vault, and with a code that is copied but never shown.
- **`AppDatabaseUpgradeTest.kt`**: Archives made by the first version and by version 7 come through every upgrade in a real SQLite with nothing lost, and end up like a new one.

`flutter analyze` is clean — zero infos, warnings or errors.

**Continuous integration** ([`ci.yml`](.github/workflows/ci.yml)) runs on every pull request and every push to `main`: `flutter analyze`, `flutter test`, a check that the checked-in translations match `flutter gen-l10n`, and the Kotlin unit tests.

> The automated tests run without a phone. What only Android itself does, such as when it starts a worker or draws a widget, is tried on an emulator before a release.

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
