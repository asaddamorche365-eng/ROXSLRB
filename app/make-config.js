// Writes capacitor.config.json. The app is a thin shell that opens the live game URL,
// so every `wrangler deploy` updates the game inside the installed APK automatically.
const fs = require('fs');
const url = (process.env.GAME_URL || '').trim().replace(/\/+$/, '');
if (!/^https:\/\/[^/]+/.test(url)) { console.error('GAME_URL must be an https:// URL, got: "' + url + '"'); process.exit(1); }
const host = new URL(url).host;
fs.writeFileSync('capacitor.config.json', JSON.stringify({
  appId: 'com.roxslob.game',
  appName: 'ROXSLOB',
  webDir: 'www',
  server: { url: url + '/', cleartext: false, allowNavigation: [host] },
  android: { allowMixedContent: false, backgroundColor: '#0b1020' }
}, null, 2));
console.log('capacitor.config.json ->', url);
