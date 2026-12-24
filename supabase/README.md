# Device Bridge: the server

Two phones of yours, one at home and one with you, pass notifications to each
other over a [Supabase](https://supabase.com) project of your own. The free plan
is enough and asks for no card.

The server cannot read what passes through it. Every event is encrypted on one
phone and decrypted on the other (AES-256-GCM); the keys are agreed between the
two phones and never leave them. What the server does know: that two anonymous
users belong together, when something was sent, and roughly how long it was.

## Setting it up

1. Create a project on supabase.com.
2. *Authentication > Sign In / Providers*: switch on **Allow anonymous sign-ins**.
3. *SQL Editor*: run the files in [`migrations`](migrations), in order. (Or
   `supabase link` and `supabase db push` with the Supabase CLI.)
4. Create `android/bridge.properties` with what *Project Settings > API Keys*
   shows. It is gitignored:

   ```properties
   supabase.url=https://YOUR-PROJECT.supabase.co
   supabase.key=YOUR-PUBLISHABLE-KEY
   ```

   The **publishable** key (`sb_publishable_...`, or `anon` in an older project)
   goes into the app and is no secret. The secret key (`sb_secret_...`,
   `service_role`) must never be in it.
5. Build the app. A build without that file has no bridge at all.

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
npm test          # the schema and its rules, in a real Postgres (PGlite)
npm run serve     # the same behind an HTTP server, for the app's own tests:
cd ../../android
BRIDGE_TEST_URL=http://localhost:54321 ./gradlew :app:testDebugUnitTest
```
