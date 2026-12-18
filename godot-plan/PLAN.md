# ROXSLOB -> Godot 4 native rewrite (branch: godot-rewrite)

Goal: real native Android game (not WebView). Same Cloudflare server (worker/) is reused as backend. Old web game stays on `main` untouched.

Rules (for every AI that works on this branch - read first)
- Work ONLY on branch `godot-rewrite`. Never touch `main`. Never print or store the GitHub token (use it only for the clone/push command).
- Do ONE small sub-task at a time (e.g. 19.2). If a sub-task is big, split it in PLAN.md first. A sub-task = about 30-60 minutes of work.
- Order after each sub-task: (1) COMMIT + PUSH FIRST, even before testing, so the work is safe if the AI limit ends; (2) tick it in PLAN.md and add one line to PROGRESS.md (can be in the same commit); (3) THEN test (godot --headless --import, Xvfb screenshots, ci-logs); (4) if the test finds a bug, fix it in a NEW commit and push again. Never keep finished work unpushed while testing.
- If the limit may end mid-work: commit + push what exists and write in PROGRESS.md "stopped in the middle of X, next: ..." so the next AI continues from there.
- EVERY file of the work goes into this branch (scripts, tools, converted data, notes) - the chat is lost when the limit ends. Exception: big files that are not ours (e.g. someone's Roblox .rbxl) are NOT committed (the repo is public); commit the converter + a compact export instead.
- Native project goes in `godot/`. Old web code (web/, worker/public) is the reference to copy behaviour from.
- Keep each step testable: end of every step = a working APK from GitHub Actions the user can install ([build] in the commit message only when the change is user-visible).
- Reply to the user in short Banglish.

Legend: [~] = waits for the user's phone / decision, SKIP it and take the next [ ].  [ ] todo, [x] done

## Step 1 - Godot skeleton + APK build + in-app update
- [x] 1.1 Create `godot/` project (Godot 4.x, mobile renderer, landscape, package com.roxslob.game), one scene with a rotating 3D cube
- [x] 1.2 GitHub Action `build-godot-apk.yml`: export Android APK with persistent keystore (secret ANDROID_KEYSTORE_B64), upload to release `godot-latest`
- [x] 1.3 In-app update: version.json check, download + install (Android plugin or Java via Godot Android plugin)
- [x] 1.4 Verify: user installs APK, sees cube, update prompt works

## Step 2 - Assets + project structure
- [x] 2.1 Copy .glb models (skin_boy, skin_girl, skin_furry, hair_male, dragon_fly, sky_castle, meadow_tree) and sounds into `godot/assets/`
- [x] 2.2 Folder structure (scenes/, scripts/, assets/, ui/), autoload singletons: Config (server URL), Net, Save
- [x] 2.3 Test scene that loads and shows a skin model

## Step 3 - Login + lobby UI (connected to server)
- [x] 3.1 Read worker/src/index.js and list all HTTP/WS endpoints in `godot-plan/API.md`
- [x] 3.2 Login/register screen (same accounts as web version)
- [x] 3.3 Lobby screen: same layout as web (top bar, Friends, Join Map, Character, Invites, Create Map, Solo Play), cloud background, character preview
- [x] 3.4 Settings, logout, remember login

## Step 4 - Character
- [x] 4.1 Load skin models + switch skin
- [x] 4.2 Hair styles (default male hair m1) and colors
- [x] 4.3 R15-style limbs (upper arm / forearm / thigh / shin) bending
- [x] 4.4 Character edit screen + save to server

## Step 5 - Movement + controls
- [x] 5.1 Third-person camera + joystick + jump (touch)
- [x] 5.2 Walk/run/idle/jump animations
- [x] 5.3 Emotes (with music from emote_*.mp3)
- [x] 5.4 Collision / ground, low-end phone profile

## Step 6 - Solo play + first map (Meadow)
- [x] 6.1 Solo Play entry from lobby
- [x] 6.2 Meadow map (ground, trees, sky, lighting)
- [x] 6.3 Map menu (pause, exit to lobby), chat button

## Step 7 - Other maps
- [x] 7.1 Sky Castle (walkable)
- [x] 7.2 Plaza / Villa (Villa done here; the skate plaza from the same web file is 7.3)
- [x] 7.3 Skate park
- [x] 7.4 Dragon (fly/ride); sky partner seat + angel staircase wait for multiplayer (Step 8/9)

## Step 8 - Multiplayer live sync
- [x] 8.1 WebSocket client to Durable Object (/ws), join/leave
- [x] 8.2 Send/receive position, skin, emote; interpolation
- [x] 8.3 Online counter, live maps list

## Step 9 - Social
- [x] 9.1 Friends (add/manage)
- [x] 9.2 Invites (send/accept)
- [x] 9.3 Create Map / Join Map (code, friends, public)
- [x] 9.4 In-game chat + standing partner interactions (kiss request / accept / not now / shy / kick + fall)
- [x] 9.5 Seated partner interactions: sit on benches/sofas, lap, lap kiss (needs a sitting system, none exists yet; web: web/plaza_villa.js sofa/lap code)

- [x] 9.6 (requested by user) Web-quality grass + trees with wind on all maps (grass.gd, foliage.gd, trees.glb)
- [x] 9.7 (requested by user) Small + big grass over the whole map, stronger wind on both, some trees shed leaves, trees no longer look raised (soil mound + trunk sunk in)

- [x] 9.8 (requested by user) Dragon stands perfectly still when parked: fixed standing pose, no wing flapping / bob / animation (dragon.gd frozen state)
## Step 10 - Polish + release
- [x] 10.1 Performance pass on low-end phone (FPS, memory, load time) - texture memory + load time done, FPS needs the phone (stats line in the world HUD)
- [x] 10.2 Sound/music, loading screen, haptics
- [~] 10.3 Bug fixes from user testing
- [~] 10.4 Final signed release, merge decision with user

## Step 11 - One open world (requested by user: all maps in ONE world, not separate)
Same idea as the web version (web/plaza_villa.js places Plaza/Villa at offsets, TELEPORT_ZONES). Players walk or teleport between Meadow, Sky Castle, Villa, Skate Plaza in the same world and see each other everywhere.
- [x] 11.1 World layout: each map becomes a chunk node placed at its own offset (maps.gd gets `offset`), shared ground/sky/lighting, map scripts built relative to their chunk
- [x] 11.2 Chunk loader (streamer.gd). CHANGED by user (Dec 2026): ALL maps are always loaded, solo and online, every phone - built nearest first with a "Loading ..." hint, never freed (`ALWAYS_ALL := true`; set false to get the old load-near/free-far behaviour back)
- [x] 11.3 Travel: roads/paths between chunks + zone teleport menu (Solo Play and Join Map enter this one world, optional spawn zone)
- [x] 11.4 Multiplayer in the open world: room = whole world, positions are world coordinates, interest radius so only nearby players are sent/drawn
- [x] 11.5 Zone-specific things stay local to their chunk (dragon in Sky Castle, skateboards at the Plaza, villa roof hide)

## Step 12 - Skateboard (requested by user, do after Step 11)
Reference: web/plaza_villa.js (boards) + skatePoseValues in worker/public/index.html (pose maths: leg splay `a`, hip drop `d`, lean, push kick, arms).
- [x] 12.1 Skateboard model in code (deck, trucks, wheels) + board rack in Skate Plaza gives a board; Ride/Get off button
- [x] 12.2 Riding physics: push off, speed build-up, steering, ramps/half-pipe, jump (ollie), landing
- [x] 12.3 Skate pose (better animation): feet planted on the deck (hips drop so feet stay on it), one foot goes down and pushes (dakka) off the ground while slow, then both feet back on the deck; lean into turns, arms balance, crouch on landing
- [x] 12.4 Sound (wheels, landing) + sync with multiplayer (Step 8) so others see the board

## Step 13 - Boom Skate Park (requested by user; model prepared on branch godot-skate-map, NOT merged: that branch is older than the open world, so only its files are taken)
Files: godot/maps/boom_park/ (glb 15 MB + boom_park.gd + notes), tools/convert_boom_park.py, CC-BY line in CREDITS.txt. Park is ~108 x 111 m.
- [x] 13.1 Bring the files in (no merge), import in Godot, texture compression so a phone can carry it
- [x] 13.2 Open-world chunk: maps.gd entry (offset north of the Skate Plaza, radius, zone 4), shared ground/walls extended, no own boundary walls, floor angle only inside the park, road from the Plaza
- [x] 13.3 Test: spawn, walking in from the Plaza, ramps/walls, skateboard in the park (board rack), load time/triangles
- [~] 13.4 Credits line in the Settings screen, [build], phone test (FPS, APK size)

## Step 14 - one walkable world with all zones (user request)
- [x] 14.1 Road network, winding river with bridges, grass + trees on all empty ground
- [x] 14.2 Remaining web zones as chunks (Sakura, Couple Park, Carnival, Stadium, Campgrounds, Downtown, Suburbs, Hoops, Beach)
- [x] 14.3 Stairs from the ground to the Sky Castle, walk tests, [build]

## Step 15 - open world clean-up (user request)
- [x] 15.1 Create Map shows only "OPEN WORLD"; the cartoon Downtown city and the small Suburban houses are removed; all cartoon trees (world scatter, Sakura, Couple Park, Campgrounds) replaced by the textured swaying trees (trees.glb), many of them as MultiMeshes

## Step 16 - Fly (user request)
- [x] 16.1 Fly mode: Fly/Land button (top right, left of Emote) + F key; stick moves (12 m/s), UP (JUMP) climbs, DOWN descends, no stick = hover, touching the ground lands; superman pose that leans into the speed; others see it (state field "fl")

## Step 17 - Test character (user request)
- [x] 17.1 Solo Play: Menu > "Test character" adds a fake second player (follows me, flies when I fly, answers kiss requests yes/shy/kick, asks me when told to, answers chat) so partner acts, chat and fly pose can be tested on one phone [build]
- [x] 17.2 Solo Play = the same OPEN WORLD as online: no "choose a map" list any more, the tile goes straight in (starts at the Meadow, Menu > Teleport for the other places) [build]

## Step 14 - Fixed grass + big tree leaves (user spec 14 Dec; port of the web commits afc0628 43a6bb4 69c7b49 06d962f 3f1d413 with the user's own rules)
Rules from the user: grass never moves with the character (fixed in the world); NO range that grows with the character's height (it makes the screen stutter going up/down); big and small grass are permanent, fixed, shown together; big grass is visible up to 210 m (fixed). Big tree: leaves like the small trees' leaves in 3 colours (pink / yellow / green); wind moves the leaves only, never the whole tree.
- [x] 14.1 Near grass (big + small) = world-fixed prebuilt blocks instead of the follow-patch (grass.gd); far grass fades out at 210 m (grass_far.gd)
- [x] 14.2 Big oak: leaves in green / pink / yellow patches (like the small trees), height shading, nicer leaf look
- [x] 14.3 Big oak: wind moves the leaves only (shader), trunk and crown stay still
- [~] 14.4 Test (Xvfb screenshots, up high and low), [build], phone test

## Step 18 - face expressions for the .glb skins (user request)
- [x] 18.1 Bake face depth grid + eye/mouth positions from the boy / girl / furry .glb (tools/face/bake.py -> assets/avatar/face_depth.json)
- [x] 18.2 scripts/face.gd: eyelid blink, closed / happy / x eyes, brows, mouth shapes on the head bone
- [x] 18.3 Character picks the mood from emote / partner act / jump / skate / dragon (character.gd _update_face)
- [x] 18.4 Classic gets the same face reactions (face.gd setup_classic, user request)
- [~] 18.5 Phone check (needs a [build]; not run in Godot yet)

## Step 19 - Snow USMC base ("city") from the user's Roblox place (user request; details + decisions in godot-plan/CITY_PLAN.md)
- [x] 19.1 tools/snow_base/export.js: read the .rbxl, keep the base parts (50,374 parts + 410 tree crowns) -> tools/snow_base/parts.json.gz (the .rbxl itself is NOT in the repo)
- [x] 19.2 tools/snow_base/convert.py: bin the parts into 80 m cells -> godot/assets/snow_base/cell_X_Z.bin (MultiMesh buffers per shape + collider list + tree list) + index.json
- [x] 19.3 scripts/snow_base.gd: streams the cells near the player (MultiMesh per shape, vertex colours, colliders), snow ground slab, trees via Foliage.add_forest; placed north of Boom Park
- [x] 19.4 Road from the open world (avenue x=-90) to the base entrance; keep grass/trees off the base area; Teleport menu entry "Snow Base"
- [x] 19.5 Test (Xvfb screenshots, draw calls / tris per cell on low + high), [build] (phone test by the user is still open)

## Step 20 - open ending (user request: after all the maps there is no wall, the world just continues)
- [x] 20.1 No walls round the maps: green far ground (x +-2.5 km, z -3 km .. the beach), a sea south of the beach, thin fog, roads that run on to the horizon (Roads.FAR_PATHS); invisible walls only at the very edge of the far ground
- [x] 20.2 Soft far limit: near the far edge the player is gently pushed back, never a visible wall
- [x] 20.3 Wilderness: trees stream in round the player on the far ground (wilderness.gd, deterministic per cell), so the open land is not empty
- [x] 20.4 Test + [build] (phone test by the user is still open)

## Step 21 - vehicles on the roads: bicycle + car (skateboard exists in Step 12; a drivable car, scripts/car.gd, already exists from godot-plan/CAR_PAN_PLAN.md: local only, one car near the Meadow spawn, no sound)
- [x] 21.1 Bicycle (local): scripts/bike.gd like car.gd - procedural model, Ride / Get off button + E, stick = gas + steer, legs pedal (character sit mode "bike"), one bike near the Meadow spawn
- [x] 21.2 Others see the bicycle and the car: net_sync sends the vehicle (kind + colour + speed), remote_player shows the model under the rider
- [x] 21.3 Cars and bicycles parked at the Meadow start and at the Snow Base entrance (more than one, different colours); wider road strips (car width)
- [ ] 21.4 Roads: car, bicycle and skateboard all work on every road (far roads included); test + [build]

## Step 22 - PUBG-style loading (user request: the whole game must not be loaded at once, but what you see must still look good)
- [x] 22.1 streamer.gd: ALWAYS_ALL off again - maps within 200 m (low 110 m) of the player's position are built, maps beyond 260 m (low 150 m) are freed; the big models of the next maps are read in a background thread (const PRELOAD in meadow.gd / boom_park.gd / sky_castle.gd); the "Loading ..." hint only shows for the first round
- [x] 22.2 Test (Xvfb: how many maps are loaded at the spawn, after walking / teleporting, draw calls before and after, no script errors), tune the distances
- [x] 22.3 Final check of everything from this session (Steps 15-22), version bump and the build

## Step 23 - Online fixes
- [x] 23.1 The dragon is shared online (user bug: other players saw its rider but never the dragon move)
