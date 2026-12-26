// "node supabase/setup.mjs app" writes config.js from this. By hand: copy it to config.js
// and fill it in. Nothing in it is secret.
self.BRIDGE_CONFIG = {
  // The same two as in android/bridge.properties.
  url: 'https://YOUR-PROJECT.supabase.co',
  key: 'YOUR-PUBLISHABLE-KEY',
  // The public half of the key "node supabase/setup.mjs iphone" makes. Empty: no notifications.
  push: '',
};
