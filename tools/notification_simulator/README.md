# NK Simulator

A tiny headless Android app for testing Notification Keeper end to end without a
second phone. It behaves like a messaging app: it posts MessagingStyle
conversation notifications — including **photo messages whose picture travels as
message data behind a content URI, the way WhatsApp and Telegram send them** — and
it can withdraw a notification the way "delete for everyone" does.

It is not part of the Flutter build and is never shipped.

## Build and install

```bash
cd tools/notification_simulator
echo "sdk.dir=C:/Users/<you>/AppData/Local/Android/Sdk" > local.properties
../../android/gradlew assembleDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk
adb shell pm grant com.example.nksim android.permission.POST_NOTIFICATIONS
```

Then enable **NK Simulator** in Notification Keeper → Apps.

## Drive it

```bash
# A photo message (what the photo vault must keep)
adb shell am start -n com.example.nksim/.MainActivity --es action photo --es sender "Ayşe"

# A photo message the sender deletes 3 seconds later (photo vault + Recall Radar)
adb shell am start -n com.example.nksim/.MainActivity --es action photo_unsend --ei delay_ms 3000

# A text message, and withdrawing notification 42
adb shell am start -n com.example.nksim/.MainActivity --es action text --es text "Merhaba"
adb shell am start -n com.example.nksim/.MainActivity --es action unsend --ei id 42
```

Every action, driven the same way with `--es action <name>`:

| Action | What it posts | What Notification Keeper should do |
|---|---|---|
| `photo` | A photo message | Keep the photo |
| `photo_unsend` | The same, withdrawn after `delay_ms` | Keep it, marked as deleted |
| `text`, `unsend` | One message; withdraws notification `id` | Keep it; mark it as deleted |
| `emoji` | A family, a flag, a skin tone, a keycap | Show each one whole, large when alone |
| `emoji_unsend` | 😂, withdrawn after `delay_ms` | Keep it, marked as deleted |
| `sticker_webp` | A see-through WebP sticker | Show it whole, without a frame |
| `sticker_moving` | A WebP sticker that moves, with notes inside | Play it; keep no EXIF |
| `photo_delayed_uri` | "📷 Fotoğraf" first, the photo `delay_ms` later | One message, with the photo |
| `multi_photo_burst` | A photo without a word and a text, together | Two messages, the first with its photo |
| `album` | Three photos of the same second, one more with each post | Three messages, each with its own photo (1, 2, 3) |
| `caption` | "🖼 Güzel çıkmış", then with its photo and the caption once more | One message, with the photo |
| `camera` | "Hareket algılandı" with picture A, and `delay_ms` later with B | Two rows, each with its own picture; two rows also with photos off |
| `burst` | Eight messages, the chat posted again for each without a pause | Eight messages, none marked as deleted |
| `group` | One group, posted again for each of three messages | One chat, "Aile", with three messages |
| `forwarded` | One text to the groups "Aile" and "İş" in the same second | One message in each |
| `text_replace_delete` | A message, then "Bu mesaj silindi" in its place | Keep the message, marked as deleted; no row for the notice |
| `middle_delete` | Three messages, then the first and the last | Mark the middle one as deleted |
| `read_elsewhere` | Four messages, then the last two, then none | Mark nothing: they were read, not deleted |
| `edit` | Two messages, then the second with another text at the same time | Two messages, the second edited, with what it said before |
| `edit_new_time` | The same as Signal does it: the edited message has the time its first version reached the phone | The same, and nothing marked as deleted |
| `reply` | A question, then the answer of the phone's owner | The answer on the other side of the chat, without an alert |
| `ask` | A question with a reply button, which shows the answer in the chat | Offer a field to answer it under the chat; the answer once, on the other side of the chat |
| `progress` | A download, posted again for every tenth | One row, not eleven |
| `media` | A paused music player | Keep nothing |
| `voice_attached` | A voice message with its sound attached | Keep the sound, play it in the chat |
| `download` | A message, and `delay_ms` later the file it is about, in WhatsApp's folders below the simulator's own media folder. `--es kind voice` (default), `photo` or `document` | Keep a copy of the file with its message |
| `download_on_open` | A photo that is only downloaded once its chat is opened | Keep it with that chat's message |
| `download_delete` | The same; then the file is deleted and "Bu mesaj silindi" takes the message's place | Keep both, marked as deleted |

`download` needs the simulator to be an app whose folder can be picked under
*Settings > Photos and files*. Build it as one, for an emulator without the real
app: `assembleDebug -PsimId=com.whatsapp`. Its component is then
`com.whatsapp/com.example.nksim.MainActivity`.

Let one action finish before the next (up to about five seconds): Android only
brings the simulator to the front while the last one is still running, and the
new action is not run.

`adb logcat -s NKSimulator NotificationListener NotificationImageStore` shows both
sides: the simulator logs every `openFile` on its provider together with the
caller's uid, which is how you can see Notification Keeper read the photo.

## What a passing run proves, and what it does not

It proves the listener-side mechanism: Android grants a notification listener
temporary read access to a MessagingStyle message's data URI, Notification
Keeper copies the photo at post time, and the copy survives the notification
being withdrawn.

It does not prove that a given messaging app attaches the photo to every
notification. WhatsApp, for example, only can when the photo has already been
downloaded (media auto-download), and some apps never include media in
notifications at all.
