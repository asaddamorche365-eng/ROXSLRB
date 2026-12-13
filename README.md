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
