# Handoff: Skate Plaza + Luxury Villa (branch `skate-plaza-villa`)

## Status: WIP, pushed so another AI/dev can finish. NOT merged to main, NOT deployed.

## What is done
- `web/plaza_villa.js` = whole add-on (own IIFE, sits inside the game closure right before the bridge).
  `web/build.py` now inserts it before `bridge.js`. It is also already pasted into `worker/public/index.html`.
- `worker/src/index.js`: `ZONE_COUNT` 9 -> 11 (needs `npx wrangler deploy`). Zones 9 = Skate Plaza, 10 = Luxury Villa.
- Skate plaza at world (-16,0,-128): half-pipe, fun box, kickers, stairs, lookout, rails, benches, 6 boards
  (cloned from the repo's board; boards ride up ramps via y=0 substitution + slope pitch wrappers).
- Villa at (-112,0,128): living (fireplace, sofas, piano), office, hall, dining (10 chairs), kitchen (island + stools),
  terrace. 31 seats (`VSEATS`), ☕ Coffee button (sip animation, steam), 🎹 Play button (WebAudio notes),
  roof hides when inside, walls fade when between camera and player, night lights.
- Procedural villa: the .rbxm files only had cloud asset ids + coarse collision hulls, no usable meshes.
- Kiss / board animation were already in the repo, so NOT duplicated.

## Verified (headless, `web/devtools/`)
- Loads with no JS errors, 11 zones, 31 seats, 7 slope surfaces, villa renders from outside (screenshot ok).
- Test-env note: ground renders black in swiftshader and the page often loses WebGL context. Not an add-on bug (existing roads also black).

## NOT verified yet (do these next)
1. `web/devtools/t5.js` (BFS reachability: every seat/room reachable from the garden, ramps/lookout walkable). It was interrupted before running.
2. Seat -> sit -> Coffee -> Exit flow in a real run; exit spot lookup (`seatExit`).
3. Inside-villa screenshots (roof hide, wall fade, furniture overlap, window vs. picture clashes, fireplace flames).
4. Board riding on ramps (does the board climb the half-pipe, pitch looks right). Plaza boards spawn once the GLB board is loaded (`spawnPlazaBoards`).
5. Overlap check of plaza (x -54..22, z -155..-101) and villa (x -154..-70, z 104..196) against existing buildings/trees (top-down screenshot).
6. Two-player check: remote avatar sitting in villa seat (ride tuple 4th slot = coffee/piano mode).
7. Sofa kiss is NOT hooked for villa sofas (only the repo's Ferris wheel seated-kiss exists).
8. Rebuild check: `python3 web/build.py ORIGINAL.html worker/public/index.html` must still apply (original game html is not in repo).
9. Deploy: `cd worker && npx wrangler deploy` (ZONE_COUNT change needs it).

## Run tests
`python3 web/devtools/make_test2.py` (needs local three@0.128 in test/node_modules, paths inside are for the original sandbox), then `node run2.js`-style scripts using Playwright (`--use-angle=swiftshader`). Zone entry: `RXG.enter(10,null)`.
