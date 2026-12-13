# Progress log (update after EVERY finished sub-task)

Current: Step 5 done, next sub-task 6.1 (Solo Play entry from lobby). (1.4 = user verifies update dialog later; skipped for now, user wants fast small steps.) CI builds the APK only when the commit message contains [build] or on manual run.

## Log
- 1.1 done: godot/ project (Godot 4.3, mobile renderer, sensor landscape), scenes/main.tscn + scripts/main.gd rotating cube built in code. Headless import + script check OK (the 'Parameter m is null' line in headless is the dummy renderer, ignore).
- 1.2 done: godot/export_presets.cfg + .github/workflows/build-godot-apk.yml. APK (24 MB, arm64, debug-signed with ANDROID_KEYSTORE_B64, package com.roxslob.game, versionCode 100000+run) published at release `godot-latest` (ROXSLOB.apk + version.json). Needed: project setting textures/vram_compression/import_etc2_astc=true.
- 1.3 done: gradle build template (CI unzips android_source.zip into godot/android/build + godot/android_overlay), plugin RoxUpdater (getVersionCode/canInstall/openInstallSettings/installApk) + RoxFileProvider (own subclass, Godot lib already has a FileProvider), scripts/updater.gd (checks release godot-latest/version.json, dialog, download to user://update.apk, install). Build ok; dex contains RoxUpdater. APK grew 24 -> 75 MB with gradle (check size in Step 10).
- 2.1 done: models (6 skins/maps + hair_male.glb) in godot/assets/models, 8 mp3 in godot/assets/sounds, CREDITS.txt kept (CC-BY).
- 2.2 done: autoloads Config (server URLs), Save (user://save.cfg), Net (await Net.request(method,path,body) -> {ok,code,data}, Bearer token). Folders scenes/, scenes/maps/, scripts/, scripts/autoload/, ui/. Headless import OK.
- 2.3 done: scenes/model_test.tscn (main scene now) shows skin_boy/girl/furry on a turntable with switch buttons + updater. All 7 .glb import OK in headless Godot (hair_male, dragon_fly, sky_castle, meadow_tree too). Not yet seen on a phone.
- STEP 2 COMPLETE.
- 3.1 done: godot-plan/API.md lists every endpoint, bodies, responses and the WebSocket protocol. `st`/`ev` payload fields still must be read from web/bridge.js in Step 8.
- 3.2 done: scenes/login.tscn + scripts/login.gd (main scene). Auto-login with saved token via GET /api/me, Log in / Create account buttons, server error text shown. On success -> NEXT_SCENE const in login.gd (currently model_test; change to lobby.tscn in 3.3). Updater node lives in the login scene. Server calls cannot be tested from the sandbox (workers.dev not reachable) - needs a phone test.
- 3.3 done: scenes/lobby.tscn + scripts/lobby.gd (login now goes here). Web layout: top bar, cloud sky, turntable preview (skin_boy/girl by avatar.gender, real avatar comes in Step 4), menu tiles, badges from GET /api/lobby every 20 s. Buttons show "coming soon". Layout checked by Xvfb screenshot at 1600x720; server data needs a phone test.
- 3.4 done: Settings panel in lobby.gd (account name, Remember login switch = Save "remember", Log out). net.gd drops the token at start if remember is off. STEP 3 COMPLETE. Needs phone test.
- 4.1 done: scripts/character.gd (set_skin boy/girl/furry, fit to 1.8 m, furry T-pose arms lowered), skin buttons in lobby, choice saved locally (Save "skin"; server avatar has no skin field). Checked by Xvfb screenshots. No build (user: build at the end).
- 4.2 done: "Classic" skin = web blocky character built in code (scripts/blocky.gd, default now), hair in scripts/hair.gd (10 styles + 9 colours, picker in lobby, saved locally: Save "hair"/"hair_color"). Assets come from web/export_godot_hair.py (assets/hair, assets/avatar; *.json added to export include_filter). Arms/legs are plain boxes under pivots ArmL/ArmR/LegL/LegR -> 4.3 splits them. Checked by Xvfb screenshots, no build.
- 4.3 done: R15 limbs (web/limbs_data.js -> assets/avatar/limbs.json), joints Arm*/Elbow/Wrist, Leg*/Knee/Ankle; Blocky.bend() follows shoulder/hip angle every frame (character.gd _process), so animations (5.2) only rotate ArmL/ArmR/LegL/LegR. Checked posed by Xvfb screenshot, no build.
- 4.4 done: scenes/character_edit.tscn + scripts/character_edit.gd (name, gender, hair, colours, height/waist/hips, lips, eye shadow, blush; drag to turn) saves with PUT /api/me/avatar. The server avatar is now the source of the look (the lobby hair picker from 4.2 was removed; only the skin choice is local). Face is layered PNGs (eyes/mouth/lips/shadow/blush). STEP 4 COMPLETE. Save not tested against the server (needs phone). No build yet.
- 5.1 done: scripts/player.gd (CharacterBody3D, web speeds in metres), scripts/follow_camera.gd, ui/touch_controls.gd (multi-touch: stick left, jump right, drag elsewhere turns camera; WASD/space on PC), scripts/world.gd + scenes/maps/test_ground.tscn (flat ground + blocks; Solo Play opens it until 6.1/6.2). Touch events tested with injected input under Xvfb, not on a phone. No build.
- 5.2 done: character.gd animate(speed, airborne, delta) (web poses; speed scales walk->run, idle breathing, jump arms up); .glb skins are driven through bones armL/armR/legL/legR (mirrored: bone L = our R), tail wags. All 4 skins checked by Xvfb screenshot.
- 5.3 done: web emote data -> assets/avatar/emotes.json (export script), scripts/emotes.gd + character.gd start_emote/stop_emote (same pose maths as web; .glb skins get the limb rotations only), ui/emote_menu.gd in the world, 4 songs. Moving or jumping stops it. Not done: GOJO subtitles; partner join comes with multiplayer (9.4). Checked by Xvfb screenshots; sound not heard.
- 5.4 done: ground, blocks and edge walls collide (CharacterBody3D), camera no longer goes behind walls, scripts/graphics.gd low profile (3D at 70%, 45 FPS cap; auto under 4.5 GB RAM, switch in lobby Settings), FPS counter in the world. STEP 5 COMPLETE. Collision tested with scripted input under Xvfb; FPS/touch feel need a phone test. No build yet.
- Build requested by user after Step 5 (version 0.5) for phone testing. Note: the workflow only runs on push when something under godot/ changed AND the message has [build].
- Godot headless `--check-only --script` does not know autoloads (Identifier not found: Save is expected there); validate with a normal headless run instead.

## Notes for the next AI
- Actions logs are NOT readable via API/sandbox (blob domain blocked). The workflow pushes export.log + env.log to branch `ci-logs`; read with GET /repos/.../contents/export.log?ref=ci-logs.
- GitHub expressions cannot do arithmetic; compute in a shell step.
- 1.3 plan: Godot 4.3 has no JavaClassWrapper, so in-app install needs a small Android plugin (gradle build template, GodotPlugin Java class: download is done in GDScript HTTPRequest, plugin only fires the install intent via FileProvider + REQUEST_INSTALL_PACKAGES).
- Backend: Cloudflare Worker in worker/ (accounts, friends, maps, invites, Durable Object live sync). Do not rewrite it.
- Old web game reference: worker/public/index.html (15 MB, generated by web/build.py), sources in web/.
- Persistent keystore secret already exists: ANDROID_KEYSTORE_B64 (APK must be signed with it so updates install over each other).
- User writes Banglish, wants short replies, step-by-step with verification.

- Godot 4.3 binary for local checks: curl -L https://github.com/godotengine/godot/releases/download/4.3-stable/Godot_v4.3-stable_linux.x86_64.zip (works in the sandbox).
