# Boom Skate Park  (PLAN.md Step 11 - prepared, hidden until then)

Files: `boom_park.glb` (all geometry + full-resolution textures), `boom_park.gd` (scale, spawn, collision).
The `boom_park_*.png/jpg` files are extracted by Godot on import and are ignored by git.

## Turn it on (2 changes)
1. `scripts/maps.gd`: set `"enabled": true` on the `boom_park` entry (or delete that key).
2. `export_presets.cfg`: remove `maps/boom_park/*` from `exclude_filter` (without this the APK has no park).

Then build with `[build]` and test on the phone.

Test on PC: `GODOT=/path/to/godot tools/test_map.sh boom_park`

Credit (CC-BY-4.0) is in `assets/CREDITS.txt`; keep it.
