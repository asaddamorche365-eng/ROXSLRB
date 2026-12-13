// Writes capacitor.config.json. The game files are bundled inside the APK (webDir = www) and kept up to date by OtaUpdater.
// GAME_URL is only the server used for the multiplayer API / WebSocket and for update checks.
const fs = require('fs');
const url = (process.env.GAME_URL || '').trim().replace(/\/+$/, '');
if (!/^https:\/\/[^/]+/.test(url)) { console.error('GAME_URL must be https://..., got "' + url + '"'); process.exit(1); }
fs.writeFileSync('capacitor.config.json', JSON.stringify({
  appId: 'com.roxslob.game', appName: 'ROXSLOB', webDir: 'www',
  server: { androidScheme: 'https', cleartext: false },
  android: { allowMixedContent: false, backgroundColor: '#0b1020' }
}, null, 2));
console.log('capacitor.config.json (bundled game, server ' + url + ')');
