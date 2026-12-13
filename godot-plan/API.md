# ROXSLOB server API (Cloudflare Worker, worker/src/index.js)

Base: https://roxslob.asaddamorche365.workers.dev   WS: wss://roxslob.asaddamorche365.workers.dev
JSON in/out. Auth = header `Authorization: Bearer <token>` (token from register/login, sliding 180 days).
Errors: non-2xx with JSON `{error: "message"}` (HttpError). Body max 8 KB. Godot helper: `await Net.request(method, path, body)`.

## Account
| Call | Body | Response |
|---|---|---|
| POST /api/register | {username (3-16 A-Za-z0-9_), password (6-72)} | 201 {token, user{id,username,avatar}} |
| POST /api/login | {username, password} | {token, user} (rate limited: 8 tries / 10 min per name) |
| POST /api/logout | - | {ok:true} |
| GET /api/me | - | {user}  (renews the session; use on app start to check the saved token) |
| PUT /api/me/avatar | {avatar:{name, gender:"male"|"female", hair:"" or id, hairColor:int, body:{height 0.8-1.2, waist 0.8-1.2, hips 0.8-1.4}, makeup:{lip:int, shadow:int, blush 0-2}, skinColor:int, outfitColor:int}} | {ok, avatar} |

## Lobby (poll every ~20-30 s; "online" = polled in the last 40 s)
GET /api/lobby -> {me, friends:[{username, online, lastSeen, room:{id,name,players,max}|null}], incoming:[{username}], outgoing:[{username}], invites:[{room,name,zone,players,max,from,at}], liveRooms:int}

## Friends (max 100)
- POST /api/friends/request {username} -> {ok}
- POST /api/friends/respond {username, accept:bool} -> {ok}
- POST /api/friends/remove {username} -> {ok}

## Maps / rooms (id = 6 chars A-Z2-9; max 4 maps per user; vanish after 6 h empty)
- GET /api/rooms -> list of rooms I can join (public, friends', mine)
- POST /api/rooms {name<=24, zone 0..10, max 2..10 (default 4), visibility "invite"|"friends"|"public" (default friends)} -> 201 {room:{id,name,zone,max,visibility,players,owner,mine}}
- GET /api/rooms/:id -> {room}
- POST /api/rooms/:id/join -> {ticket, room}  (ticket valid 60 s, one use, for the WebSocket)
- POST /api/rooms/:id/invite {username} -> {ok, username}  (friends only)
- DELETE /api/rooms/:id -> {ok}  (host only)
- POST /api/invites/dismiss {room} -> {ok}
zone = index of the map (11 zones, see TELEPORT_ZONES in the web game: web/ + worker/public/index.html).

## Live map (WebSocket)  wss://.../ws/:id?ticket=<ticket from join>
Client -> server (all JSON text, <= 4096 bytes, ~40 msgs/s max):
- {t:"s", st:{...}}  my state (position, rotation, anim, skin, ...) -> broadcast to others as {t:"s", id, st}
- {t:"e", to:<playerId>, ev:{...}}  event to one player (partner actions: lap, kiss ...) -> they get {t:"e", ev:{...ev, from:<id>}}
- {t:"c", text}  chat (<=200 chars, 1 per 700 ms) -> others get {t:"c", id, name, text}
- {t:"ping"} -> {t:"pong"}
Server -> client:
- {t:"welcome", id, max, players:[{id,name}]} first message
- {t:"join", id, name}, {t:"left", id}
Same account opening the map twice: the newest connection wins, the old one is closed with code 4001.
Full map -> HTTP 409 "Map is full".

## Not in the server (client-only in the web game, must be rebuilt in Godot)
Avatar rendering, animations, emotes, map geometry and the content of the `st` / `ev` payloads (see web/bridge.js and web/lobby.js for the field names used by the web client).

## `st` payload of the Godot client (v2, written in Step 8.2)
The server relays `st` untouched, so this is our own format (the web game used other field names and web units, the two clients do not show each other correctly). Metres, sent ~15/s by scripts/net_sync.gd:
`{v:2, x, y, z, ry (character yaw, rad), air (bool), sd (seated on the dragon, bool), em (emote id or ""), sm ("" / sit / lap_top / lap_bottom), si (seat number, -1), st (stool legs), hy (seated head yaw), sk (skin id) + lk (avatar dict like PUT /api/me/avatar) every 3 s}`
Receiver: scripts/remote_player.gd (draws players 0.12 s in the past and blends between snapshots; speed for the walk animation comes from the movement).
12.4 skateboard fields (only sent while I have a board): `bd` 1 = carried at my side, 2 = riding; `bc` board colour index (skateboard.gd COLORS); while riding also `bs` speed in m/s along my facing (negative = rolling back), `bp` pushing (a foot kicks), `bt` deck pitch in rad. The receiver draws the board, plays the skate pose (character.gd _play_skate) and the wheel sound (positional).
