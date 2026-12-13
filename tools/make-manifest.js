// Writes <dir>/manifest.json = {version, files:{name:{sha,size}}}. The Android app compares this with its own copy
// and downloads only the files whose hash changed.   node tools/make-manifest.js worker/public
const fs = require('fs'), path = require('path'), crypto = require('crypto');
const root = process.argv[2] || 'worker/public';
const SKIP = new Set(['manifest.json', 'sw.js']);
const files = {};
(function walk(dir, rel) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true }).sort((a, b) => a.name < b.name ? -1 : 1)) {
    const r = rel ? rel + '/' + e.name : e.name;
    if (e.isDirectory()) { walk(path.join(dir, e.name), r); continue; }
    if (SKIP.has(r) || e.name.startsWith('.')) continue;
    const buf = fs.readFileSync(path.join(dir, e.name));
    files[r] = { sha: crypto.createHash('sha256').update(buf).digest('hex'), size: buf.length };
  }
})(root, '');
const version = crypto.createHash('sha256').update(Object.keys(files).map(k => k + ':' + files[k].sha).join('\n')).digest('hex').slice(0, 12);
const out = path.join(root, 'manifest.json');
let old = ''; try { old = JSON.parse(fs.readFileSync(out, 'utf8')).version; } catch (e) {}
if (old !== version) fs.writeFileSync(out, JSON.stringify({ version, files }));
console.log('manifest', version, Object.keys(files).length + ' files', old === version ? '(unchanged)' : '(written)');
