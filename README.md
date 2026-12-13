# ROXSLOB lobby + Cloudflare server

Folders
- worker/  : Cloudflare Worker (accounts, friends, maps, invites) + Durable Object (live map sync). public/index.html = your game with the new lobby.
- web/     : lobby source (lobby.html/css/js, bridge.js) + build.py that patches your ORIGINAL game file.

Deploy (once)
1. cd worker && npm install
2. npx wrangler login
3. npx wrangler d1 create roxslob      -> copy database_id into wrangler.toml
4. npx wrangler d1 execute roxslob --remote --file=./schema.sql
5. npx wrangler deploy                 -> gives https://roxslob.<you>.workers.dev  (open it on phone)

Local test: npx wrangler d1 execute roxslob --local --file=./schema.sql && npx wrangler dev

Rebuild the page after changing lobby files:
python3 web/build.py ORIGINAL_GAME.html worker/public/index.html

Character limbs (R15 style)
- web/bake_limbs.py bakes upper arm / forearm / hand / thigh / shin / shoe from a reference GLB into web/limbs_data.js
- web/limbs.js builds the segmented arms + legs (elbows, knees and ankles bend on their own from the shoulder/hip angle)
- python3 web/add_limbs.py worker/public/index.html   (safe to re-run; the old box limbs stay as fallback if the data is missing)

Extra characters (Furry, Sweater Girl, Fox Boy)
- python3 web/add_skins.py worker/public/index.html   (run once after build.py / add_limbs.py)
- models: worker/public/skin_*.glb, credits: worker/public/CREDITS.txt (CC-BY, keep them)

Offline cache
- worker/public/sw.js saves the page, models, sounds and images on the device after the first download and opens from that copy.
  Every start each file is re-checked in the background (304 = nothing downloaded); changed files are replaced, deleted files are removed,
  and a "New update downloaded - Reload" bar appears when the page itself changed. /api/ and /ws/ are never cached.
- python3 web/add_sw.py worker/public/index.html registers it.

Default male hair
- web/hair_male.glb is baked into the page as hair style "m1" (Sleek Cut), the default for male characters:
  python3 web/bake_hair.py worker/public/index.html   (safe to re-run; swap the GLB to change the look)

Android app (APK) - game files inside the app + automatic file-by-file updates
- app/ = Capacitor shell. The GitHub workflow "Build Android APK" bundles worker/public into the APK (works offline, nothing re-downloaded)
  and publishes it at https://github.com/<you>/ROXSLRB/releases/download/latest/ROXSLOB.apk
- On every start the app fetches /manifest.json (hashes of all files, a few KB) and downloads ONLY files that changed (applied on the next start).
  worker/public/manifest.json is kept up to date by the "Update app manifest" workflow (or: node tools/make-manifest.js worker/public).
- No CDN: three.js, GLTFLoader, fonts and a precompiled Tailwind CSS live in worker/public/vendor. After adding new Tailwind classes run: sh tools/build-tailwind.sh
- python3 web/add_app_perf.py worker/public/index.html web/lobby.js   (re-apply after rebuilding the page with build.py; safe to re-run)
- Low-end phone mode (window.ROX_LOW) turns on automatically (<=3 GB RAM or <=4 cores). Force: localStorage.rx_low = '1' or '0'.
