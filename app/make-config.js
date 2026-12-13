// With GAME_URL: the app opens that live URL directly.
// Without it: the app starts on www/index.html, asks for the game URL once, remembers it and opens it every start.
// Either way the game itself is always loaded from the server, so `wrangler deploy` updates the app automatically.
const fs = require('fs');
const url = (process.env.GAME_URL || '').trim().replace(/\/+$/, '');
const cfg = { appId: 'com.roxslob.game', appName: 'ROXSLOB', webDir: 'www',
  android: { allowMixedContent: false, backgroundColor: '#0b1020' } };
if (url) {
  if (!/^https:\/\/[^/]+/.test(url)) { console.error('GAME_URL must be https://..., got "' + url + '"'); process.exit(1); }
  cfg.server = { url: url + '/', cleartext: false, allowNavigation: [new URL(url).host] };
} else {
  cfg.server = { cleartext: false, allowNavigation: ['*'] };
}
fs.writeFileSync('capacitor.config.json', JSON.stringify(cfg, null, 2));
console.log('capacitor.config.json ->', url || '(launcher mode)');
