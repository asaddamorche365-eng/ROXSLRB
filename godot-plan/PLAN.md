# ROXSLOB -> Godot 4 native rewrite (branch: godot-rewrite)

Goal: real native Android game (not WebView). Same Cloudflare server (worker/) is reused as backend. Old web game stays on `main` untouched.

Rules
- Work ONLY on branch `godot-rewrite`. Never touch `main`.
- Do ONE sub-task at a time (e.g. 1.1). After each sub-task: commit, push, tick it below, add a line to PROGRESS.md.
- If limit may end mid-work: stop at the last finished sub-task and push. Never leave work unpushed.
- Native project goes in `godot/`. Old web code (web/, worker/public) is the reference to copy behaviour from.
- Keep each step testable: end of every step = a working APK from GitHub Actions the user can install.

Legend: [ ] todo, [x] done

## Step 1 - Godot skeleton + APK build + in-app update
- [x] 1.1 Create `godot/` project (Godot 4.x, mobile renderer, landscape, package com.roxslob.game), one scene with a rotating 3D cube
- [x] 1.2 GitHub Action `build-godot-apk.yml`: export Android APK with persistent keystore (secret ANDROID_KEYSTORE_B64), upload to release `godot-latest`
- [x] 1.3 In-app update: version.json check, download + install (Android plugin or Java via Godot Android plugin)
- [ ] 1.4 Verify: user installs APK, sees cube, update prompt works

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
- [ ] 7.4 Dragon (fly/ride), sky partner ride

## Step 8 - Multiplayer live sync
- [ ] 8.1 WebSocket client to Durable Object (/ws), join/leave
- [ ] 8.2 Send/receive position, skin, emote; interpolation
- [ ] 8.3 Online counter, live maps list

## Step 9 - Social
- [ ] 9.1 Friends (add/manage)
- [ ] 9.2 Invites (send/accept)
- [ ] 9.3 Create Map / Join Map (code, friends, public)
- [ ] 9.4 In-game chat, partner interactions (lap, kiss etc.)

## Step 10 - Polish + release
- [ ] 10.1 Performance pass on low-end phone (FPS, memory, load time)
- [ ] 10.2 Sound/music, loading screen, haptics
- [ ] 10.3 Bug fixes from user testing
- [ ] 10.4 Final signed release, merge decision with user

## Step 11 - Boom Skate Park map (prepared on branch godot-skate-map; do after Step 10 or when asked)
- [x] 11.1 Model, map script and registry entry (hidden): godot/maps/boom_park/ (see its README.md)
- [ ] 11.2 Turn on (maps.gd + export_presets.cfg), [build], phone test (FPS, ramps, walls)
- [ ] 11.3 Skateboards on the park, credits screen line
