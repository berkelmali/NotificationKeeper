# Device Bridge: the server

Two phones of yours, one at home and one with you, pass notifications to each
other over a [Supabase](https://supabase.com) project of your own. The free plan
is enough and asks for no card.

The server cannot read what passes through it. Every event is encrypted on one
phone and decrypted on the other (AES-256-GCM); the keys are agreed between the
two phones and never leave them. What the server does know: that two anonymous
users belong together, when something was sent, and roughly how long it was.

## Setting it up

[`setup.mjs`](setup.mjs) does what can be done from here (Node 22 or later, nothing to
install). It never asks for a secret key, and refuses one.

1. Create a project on supabase.com.
2. *Authentication > Sign In / Providers*: switch on **Allow anonymous sign-ins**, and save.
3. `node supabase/setup.mjs sql` puts the schema in the clipboard: paste it into the
   *SQL Editor* and run it, once. (Or `supabase link` and `supabase db push` with the
   Supabase CLI.)
4. `node supabase/setup.mjs app` asks for the project's address and the key that *Project
   Settings > API Keys* shows, and writes both for the app and the iPhone page. By hand it
   is `android/bridge.properties`, which is gitignored:

   ```properties
   supabase.url=https://YOUR-PROJECT.supabase.co
   supabase.key=YOUR-PUBLISHABLE-KEY
   ```

   The **publishable** key (`sb_publishable_...`, or `anon` in an older project)
   goes into the app and is no secret. The secret key (`sb_secret_...`,
   `service_role`) must never be in it.
5. `node supabase/setup.mjs check` plays two phones against the server and says what is
   missing. It leaves two anonymous users behind, which may be deleted, and no pair.
6. Build the app. A build without `bridge.properties` has no bridge at all.
7. On both phones: *Settings > Device Bridge*. Show the code on one, enter it on the
   other, and compare the number. *Send a test* then shows whether it gets through.

### Push, so that the phone you carry can sleep

Optional. Without it the phone that receives keeps a small service running and asks
the server: every 5 seconds while the screen is on, at once when it turns on, and every
30 seconds while it is off, which Android stretches to minutes for a phone that lies
still. With it, it is woken within a second or so and needs no
service. The push says only "something is waiting": Google sees neither what nor from whom.

1. Create a project on [console.firebase.google.com](https://console.firebase.google.com)
   (free, no card, Analytics is not needed) and add an Android app to it with the
   package name `com.example.notification_keeper.app`. Download the `google-services.json`
   it offers.
2. `node supabase/setup.mjs firebase PATH/google-services.json` takes the four values the app
   needs from it into `android/bridge.properties`. None of these are secret:

   ```properties
   firebase.app=1:123456789012:android:...
   firebase.key=AIza...
   firebase.sender=123456789012
   firebase.project=your-project-id
   ```
3. *Project settings > Service accounts > Generate new private key* downloads a JSON
   file. **That one is a secret.** In Supabase, *Edge Functions > Secrets*, add
   `FCM_SERVICE_ACCOUNT` with the content of the file, then delete the file. It
   belongs neither in the app nor in this repository.
4. Deploy [`functions/wake`](functions/wake/index.ts): `node supabase/setup.mjs wake` puts it in
   the clipboard; *Edge Functions > Deploy a new function > Via Editor*, paste it and name it
   `wake`. Then switch **Verify JWT** off in the function's details, and look again after
   deploying anew: the function asks Supabase itself who is calling, and the switch only knows
   the older kind of session. (Or `supabase functions deploy wake --no-verify-jwt`.)
5. `node supabase/setup.mjs check` says whether the function and its secret are there. Then
   build the app again.

Do all of it or none. A phone that has a push address no longer asks by itself, so
with step 3 or 4 missing it would only look every 15 minutes.

## An iPhone as the phone you carry

An iPhone can receive, and only that: Apple lets no app read SMS, calls or what other apps
notify of. The phone at home has to be an Android.

It needs no app from a store. [`tools/bridge_iphone`](../tools/bridge_iphone) is a page that
speaks the same protocol: it agrees on the keys itself, and what arrives is only opened on the
iPhone. It needs iOS 16.4 or later.

1. Steps 1 to 5 of [setting it up](#setting-it-up). They write `tools/bridge_iphone/config.js`
   too, which is gitignored, and nothing in it is secret.
2. For notifications, which is what brings a code to a locked iPhone:

   ```sh
   node supabase/setup.mjs iphone
   ```

   It makes a key, writes the public half into `config.js` and puts the other in the
   clipboard. That one **is a secret**: in Supabase, *Edge Functions > Secrets*, add it as
   `WEB_PUSH_KEY`. Then deploy `functions/wake` as above. Firebase is not needed for this.
3. Put the folder on any host with HTTPS: Cloudflare Pages and Netlify take it by drag and
   drop, for free. Whoever can change the files there could read along, so keep it to an
   account of yours.
4. On the iPhone, open the address in Safari, *Share > Add to Home Screen*, and **open it from
   there**. Safari keeps a separate storage, and gets no notifications.
5. On the Android, *Settings > Device Bridge > Show a code*; enter it on the iPhone, compare
   the number, and tap *Allow notifications*.

A tap on the notification opens the page at the code, with a button to copy it: iOS offers no
button in the notification itself. What has arrived stays on the iPhone, the latest 500, until
it is deleted there.

## What the app asks Android for

Nothing until the bridge is used, and everything works without the ones you refuse:

| Permission | Without it |
|---|---|
| SMS | SMS are taken from the SMS app's notification. Android 15 and later may hide the code in it. |
| Phone | No calls. |
| Call log | Calls without a number: that is the only way Android tells it. The log itself is not read. |
| Contacts | The number in place of the name. |
| No battery optimisation | Some phones stop the app after a while, and with it the bridge. |

An app that was not installed from a store may find SMS and notification access greyed
out ("Restricted setting"): *Settings > Apps > Notification Keeper > ⋮ > Allow
restricted settings*. After a restart the bridge begins with the first unlock, not before; after an hour of silence the other phone says so.

A free project is paused after about a week with hardly any use. Paired phones
check in often enough to prevent that; after a long break, resume it in the
dashboard.

## What is where

| | |
|---|---|
| `pairs` | A pairing: its code, for five minutes, and the public values of the key exchange. No phone can read this table. |
| `pair_members` | The two phones: when each was last heard of, and its status, encrypted. Push tokens are in here and readable by nobody but the server. |
| `events` | What is on its way, encrypted. Gone once received, unreadable after 24 hours and deleted within 15 minutes of that. |
| `private.attempts` | How often codes were tried, for an hour. |

Every table has row level security: a phone reaches its own pair and nothing else.

## Pairing

The six digit code only brings the two phones together. It works once, for five
minutes, and after five wrong ones a phone has to wait. No key is made from it: the
server knows it, and there are only a million.

The keys come from an ECDH exchange (P-256, HKDF-SHA256). A server that put
itself in between would have to give each phone a key of its own, so both screens
show a six digit number made from everything that was exchanged. **Compare them.** The
phone with the code commits to its key before it sees the other one's, which
leaves somebody in between a single try, with a chance of one in a million.

## Tests

```sh
cd supabase/tests
npm install
npm test          # the schema, its rules and the page for the iPhone, against a real Postgres (PGlite)
npm run serve     # the same behind an HTTP server, for the app's own tests:
cd ../../android
BRIDGE_TEST_URL=http://localhost:54321 ./gradlew :app:testDebugUnitTest
```

`npm run serve` also has the page for the iPhone, at http://localhost:54321/iphone/ in any browser.

`BridgeOnPhoneTest` is the whole way on an emulator: with `supabase.url=http://10.0.2.2:54321`
in `bridge.properties`, install the debug build and its test, grant the permissions and
notification access, and start it with `-e bridge 482913`. Once it logs `ready`, send what it waits for:

```sh
adb emu sms send 5550199 "Your code: 482913"
adb emu gsm call 5550123 && sleep 4 && adb emu gsm cancel 5550123
adb shell cmd notification post -t Door door "The bell rings"
```
