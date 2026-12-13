# Handoff: new skate park ("Boom Skate Park")  —  branch `skate-park-wip`

Task from the owner (Asad): "new skate park ta add koro fully". He writes in Banglish.

## Status
DONE
- Model converted for web: `worker/public/skate_park.glb` (34 MB -> 11 MB; merged by material to 100 meshes, textures <= 512 px). Script: `handoff/convert_park.py` (edit input/output paths).
- Credit line added to `worker/public/CREDITS.txt` (CC-BY, keep it).
- Model inspected (`park_overview.png`, `park_topdown.png`): full city skate park with bowls, ramps, roads, grass, buildings.
- Headless real-browser test harness works (below).

NOT DONE
**Steps 1-3 done:** load, teleport, collision, skateboards (ride tested), zone name. Next: sky looks black from the park (check web/sky.js), small black-backed pickup icons, lobby map list, final test. Do not merge to main yet.

## To do
1. Write `web/skatepark.js` + `web/add_skatepark.py` (copy the pattern of `web/add_meadow.py`: marked block inserted before the last `    })();\n    </script>`, safe to re-run). It must sit after the plaza/villa add-on so its wrappers are outermost.
2. Placement (outside the walled world, teleport only). Model -> world:
   `S=0.25; x=(mx-300)*S+20; y=(my+102)*S; z=700+mz*S`
   Spawn: model (170,-84,310) -> world about (-12.5, 4.5, 777.5). Not yet verified in game; check scale against the avatar (about 5.5 units tall).
3. `TELEPORT_ZONES.push({name:'Boom Skate Park', pos:new THREE.Vector3(-12.5,4.5,777.5)})`. Check the lobby map list shows it (`zoneNames` in index.html; also check `web/lobby.js` and `worker/src/index.js` for any fixed zone list or zone-index limit).
4. Lazy load the GLB only when `playerState.position.z > 420`. While loading, hold the player at spawn height (otherwise they drop to y=0). Set `userData.dyn=true` on the group. Use MeshLambertMaterial for phones; textures sRGB; keep alpha materials.
5. Collision from the mesh: build an XZ spatial hash (cell ~4) of triangles in world space.
   - wrap `computeFloorHeight(x,z,y)`: inside the park return the highest walkable triangle (|ny| >= 0.3) with height <= y+1.6, else 0.
   - wrap `collidesWithWorld(x,z,y)`: block on steep triangles (|ny| < 0.3) within ~0.8 in XZ overlapping y+1.5..y+4.5.
   - Board code calls both with y=0: use the board's height instead (see `ridingBoard()` in `web/plaza_villa.js`).
6. Movement is clamped to `bound` (WORLD_LIMIT 335). Relax it for the park: patch the player clamp (`Math.max(-bound, Math.min(bound, nextX))` / `nextZ`) and the board clamp (`cy.mesh.position.x/z`, `nx`/`nz`). Leave cars, boats and drones alone.
7. Skateboards: clone a board from `parkCycles` (see `spawnPlazaBoards`), add ~6 in the park, and tilt them on slopes (see `tick` in plaza_villa.js; plaza code resets `c.slopeP` outside its own area, so use your own variable).
8. Wrap `updateZoneBadge` to show the park name (river badge/floor logic at x=-180 is x-only, so it overlaps the park's west edge).
9. Test in browser: teleport, walk, ramps, bowls, buildings block, boards, another player visible, frame rate, old zones unaffected.
10. Show the owner screenshots, get his OK, then merge to main.

## Testing
```
mkdir t && cd t && npm i three@0.128.0 puppeteer-core@23 @sparticuz/chromium@131
# edit PUB (and /home/claude/t paths) in test_harness.js
node -e "require('./test_harness.js')(async p=>{await p.screenshot({path:'a.png'})})"
```
It exposes `window.__dbg` (scene, playerState, colliders, TELEPORT_ZONES, cfh, cww, ...). `view_model.js` renders the park GLB alone.

## Deploy
`cd worker && npx wrangler deploy` (only `worker/public` is served; `handoff/` is not). `handoff/` already had older files on main: keep those, and remove only the skate park handoff files (this note, the original GLB, convert_park.py, floor_query.py, park_*.png, test_harness.js, view_model.js) before merging.

## Notes
- Characters (Furry, Sweater Girl, Fox Boy) are already on main; not part of this task.
- Nothing has been tried yet on a real phone.
- Do not commit access tokens.
