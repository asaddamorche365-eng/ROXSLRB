# Snow USMC base ("city") - handoff notes (Step 19)

Source: `snow_usmc.rbxl` (Roblox place, 48.9 MB, binary) uploaded by the user in chat on 15 Dec 2026. NOT committed (public repo, someone else's work - the user is responsible for having the right to use it; mention it in CREDITS if it is shipped).

## What the place contains
- 79,623 parts in Workspace: 50,598 Part, 17,725 MeshPart, 8,905 UnionOperation, wedges, seats ... plus a voxel Terrain (not converted).
- MeshPart / Union meshes are Roblox asset ids (not downloadable here) -> approximated by their bounding box (Size).
- Ground level = y 738 studs (every spawn is at y 738). The base core is x -2500..900, z -1250..800 studs (about 950 x 570 m). USS Wasp (z 3300), C-130 (y 3050), boats and the "Raider" camp (x 3160, z -4230) are far away and are skipped.

## Pipeline (tools/snow_base)
1. `export.js` (needs `npm install rbx-reader`, run with the .rbxl): `node export.js snow_usmc.rbxl parts.json`. Keeps parts in the region above, drops Transparency >= 0.5, parts smaller than 1.2 studs, NPC dummies, tree trunks/bark/bushes; every part named "Leaves" becomes a tree entry (x, ground y, z, height).
   Result: 50,374 parts (47,234 box, 3,006 cylinder, 89 wedge, 45 ball), 24,083 collidable, 410 trees. Saved as `parts.json.gz`: `{"parts": [[kind, x,y,z, r00,r01,r02,r10,r11,r12,r20,r21,r22, sx,sy,sz, r,g,b, canCollide, material], ...], "trees": [[x, y, z, height_studs], ...]}`, kind 0 box / 1 wedge / 2 cylinder (axis = part X) / 3 ball. CFrame: position then the rotation matrix row-major; colours are 0..1 sRGB.
2. `convert.py` (19.2, todo): studs -> metres with 0.28 (1 stud = 0.28 m); local = (stud - origin) * 0.28, y = (y - 738) * 0.28. Roblox and Godot are both right-handed Y-up, no mirroring. Bin into 80 m cells (86 cells have parts, median 282 parts, max 3,525).
3. Cell file idea: one `.bin` per cell with MultiMesh buffers per shape (12 transform floats + 4 colour floats per instance, basis = R * diag(size), the cylinder uses columns [Rz*sz, Rx*sx, Ry*sy] so the mesh Y axis becomes the part X axis without flipping handedness), a collider list (kind + transform + size), and the tree list. Set `multimesh.buffer` directly = fast load, 1 draw call per shape per cell.
4. Material: StandardMaterial3D, vertex_color_use_as_albedo + vertex_color_is_srgb. Wedge: vertical wall at +Z, slope falling to -Z (check against a screenshot).
5. Colliders: box / cylinder / convex wedge for CanCollide parts bigger than about 1 m, capped per cell. Ground = flat snow slab at y 0 under the base (terrain voxels are not converted).

## Placement (decision, change if it does not fit)
North of Boom Park (z < -400 in world space): base centre about world (-250, 0, -1100), road along the avenue x = -90 from z -300 to the base entrance. Keep landscape trees/grass out of that area (landscape.gd `_blocked`).

## Budgets
Phone showed 278 dc / 358k tris at 60 FPS in the Meadow. Stream cells within about 110 m (low) / 160 m (high) of the player and unload beyond that.
