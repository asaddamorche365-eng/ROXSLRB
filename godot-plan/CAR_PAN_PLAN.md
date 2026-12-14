# Car + Pan plan (branch godot-car-pan, from godot-rewrite)

Rules: never touch `main`. No sound for now. Godot has no footstep sound, nothing to remove.
Commit after EVERY step (before testing). Tick the box + log in PROGRESS.md. Test after the commit.
Test method: Godot 4.3 under Xvfb (see tests notes in PROGRESS.md, `-s` script, gl_compatibility).

## Files already in this branch
- godot/assets/models/car_pantera.glb  (car, De Tomaso Pantera, 0.8 MB, raw size 800 x 166 x 500 units, 15 materials)
- godot/assets/models/frying_pan.glb   (pan, 5 MB, raw size 365 x 219 x 35 units, 9 textures - shrink textures if phone is slow)
- Uncommitted skate edits from before are committed here as WIP (character.gd, player.gd, world.gd). UNTESTED.

## Steps
### 0. Skate WIP
- [ ] 0.1 Test skate (Skate button, board, gentle single push, no leg pumping). Fix or revert.

### 1. Pan (hit the partner)
- [ ] 1.1 Import frying_pan.glb: fit to ~0.45 m, find the grip end, put it in the right hand (Classic ArmR node / bone skins hand bone). Show/hide with a "Pan" button (like Skate button).
- [ ] 1.2 Swing animation: arm up then down, 0.4 s, cooldown 0.6 s. Gentle, no repeating leg stomp.
- [ ] 1.3 Partner target: nearest other character within 1.6 m in front. In Solo add a dummy partner (idle blocky character) so it can be tested.
- [ ] 1.4 Hit count per target: 2-3 hits (random threshold 2..3, hits reset after 5 s without a hit). Small knock-back + flash on each hit.
- [ ] 1.5 Fall: at the threshold the target falls (rotate model flat, no input) for ~3 s, then stands up. Hit while down does nothing.
- [ ] 1.6 Run the whole thing in Xvfb test, screenshots.

### 2. Car (drive, partner can ride)
- [ ] 2.1 Import car_pantera.glb: scale to ~4.3 m long, find wheel nodes, check facing (raw x is long axis), bake into one scene scripts/car.gd. Check texture size, shrink if > 2048.
- [ ] 2.2 Drive: CharacterBody3D (arcade, no VehicleBody): accelerate, brake, reverse, steer with speed, gravity, collides with map solids, wheels spin, front wheels steer.
- [ ] 2.3 Enter / exit: "Car" button near the car (3 m) -> driver sits (hidden or seated pose), camera follows the car; button again exits to the left side.
- [ ] 2.4 Partner seat: second seat, partner (dummy in Solo) can get in and rides along; exits with the driver.
- [ ] 2.5 Place the car: Meadow, Villa lawn, Skate park, (not Sky Castle island). One car per map at a fixed spot.
- [ ] 2.6 Xvfb test: drive in a circle, hit a wall, enter/exit, screenshots.

### 3. Wrap up
- [ ] 3.1 Update PROGRESS.md + PLAN.md, push branch. Do NOT merge into main. Ask the user before merging into godot-rewrite.

## Notes
- Multiplayer sync of hits/car comes later (steps 8/9), not here.
- Phone perf: keep car under ~60k triangles; if more, decimate in a Blender/script step or drop small parts.
