# Meadow: old tree -> stone fort + turkey oak   (branch godot-meadow-island, from godot-rewrite)

Owner's request: remove the meadow tree; put only the stone structure of the fort island there (no water),
keep the yellow dry grass, stairs must be climbable, the big new tree goes in the raised round planter,
sitting and everything else must keep working.

- [x] 1. Assets: assets/models/fort_island.glb, oak_tree.glb (converters in /tools)
- [x] 2. scripts/meadow.gd: fort + tree, stair ramp, collision, stone seats, spawn/roads/plants moved
- [x] 3. Run in Godot (PC): stairs climbed to the courtyard, stone seat offers Sit, screenshot OK
- [ ] 4. Owner tests on the phone, then merge into godot-rewrite

To merge: `git merge origin/godot-meadow-island` on godot-rewrite, then commit with [build].
Seats: 4 pairs on the courtyard wall (scripts/meadow.gd _seats). Old meadow_tree.* removed.
Not checked: phone FPS, lap-sit with a second player, driving/dragon around the fort.

## Ekhan theke continue (ja baki)
Kaj shob commit kora ache; notun kore kichu banate hobe na. godot-rewrite (v0.9.19, day/night) already merged into this branch.
- [x] Oak dims with the day/night sky (scripts/meadow.gd _tree_light).
- [x] Retested after the merge: stairs, stone seat, day and night screenshots (PC).
- [x] Merged into godot-rewrite as 0.9.20 with [build].
- [ ] Phone test by the owner (FPS, climb, sit, car near the stairs).
