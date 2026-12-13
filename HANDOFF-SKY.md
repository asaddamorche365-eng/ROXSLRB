# Handoff: Sky island (castle, meadow, ground dragon) — branch `sky-castle-walkable`

## Status: code written + collider logic tested offline. NEVER run in a real browser yet. NOT merged to main, NOT deployed.

## What changed (all in the sky add-on)
- `web/sky.js` — main sky add-on (island, cloud ring, angel stairs, dragon, hooks). Has the marker `/*@include sky_castle.js@*/`.
- `web/sky_castle.js` — NEW. Procedural castle + meadow + island colliders (`CB`, `cbHit`, `cbFloor`).
  Castle: 4 corner towers, gatehouse, curtain walls with wall-walk, 5 stair runs, hollow keep (stairs to roof terrace), courtyard (cobble, well, crates), 3 point lights.
  Meadow: grass-texture disc with vertex colours, cobble road gate->stairs, instanced oak/pine/birch (trunk colliders), grass tufts, flowers, bushes, rocks.
- `web/add_sky.py` — now also inlines `sky_castle.js`. Rebuild: `python3 web/add_sky.py worker/public/index.html`
- `worker/public/index.html` — rebuilt with the above (sky block between `/*sky-begin*/` and `/*sky-end*/`).
- `web/devtools/sky_reach.js` — offline walkability test: `node web/devtools/sky_reach.js` (must print ALL OK; rerun after any castle/collider edit).
- Dragon: ground-only now. Feet pinned to floor via toe bones (`TOE_NAMES`), blocked by buildings (`_cw`) and the angel-stair radius, no altitude buttons. Old scan castle only loads if `window.SKY_SCAN_CASTLE` is set.
- Also fixed: stair InstancedMeshes got `frustumCulled=false` (r128 culled them by the world origin).

## TODO (in order)
1. **Run it in a real browser** (phone + desktop): `SKY.go()` / phone menu "Sky Castle". Check console for errors from `buildCastle`/`meadow` (try/catch logs `sky`).
2. Look at it: brick/roof/cobble/grass textures, scale of tufts/trees, z-fighting of road/courtyard vs deck, castle shadows, lights at night (3 PointLights; remove one if slow on phones).
3. Walk it: gate, 5 wall stairs, keep door, keep stairs -> terrace, tree trunks block, no invisible walls, merlon strips block falling off the wall-walk. Fix any stuck spots (colliders are AABBs in `CB`).
4. Dragon: confirm it lands on the ground, toes touch the floor, Ride (E) near it works, Exit puts the player beside it. Wings still flap slowly while standing (only one fly clip). Option: freeze the mixer at a wings-folded time, or add an idle clip.
5. Dragon is local-only (not synced in multiplayer) — unchanged from before.
6. Perf on phones: tune `Q` in `meadow()` (tufts/trees count), maybe drop `castShadow` on stone/roof.
7. Deploy: `npx wrangler deploy` (ZONE_COUNT etc. already in worker), then merge branch to main.
8. Optional cleanup: `worker/public/sky_castle.glb` is unused now (keep for `SKY_SCAN_CASTLE`, or delete + CREDITS.txt entry).

## Notes
- Island: centre (-110, 193), deck y=85, radius 74. Castle half-size `CW=34`, gate faces +Z toward the angel-stairs arrival (x=-110, z≈267).
- Collider rule (same as game): blocked if `botY <= y < topY-0.6`; standing floor if `y >= topY-0.8`. `nf` boxes (trees) never become a floor.
- Security: a GitHub PAT was pasted in chat — revoke it and make a new one if needed.

## Continue-prompt (paste into a new chat)
> Repo `asaddamorche365-eng/ROXSLRB`, branch `sky-castle-walkable`. Read `HANDOFF-SKY.md`. Run the game in a browser, fix errors/visual/walking issues in `web/sky_castle.js` and `web/sky.js` (surgical edits only), rerun `node web/devtools/sky_reach.js`, rebuild with `python3 web/add_sky.py worker/public/index.html`, commit to the same branch.
