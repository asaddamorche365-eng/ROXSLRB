# City progress log (newest at the bottom)

- 0: branch tmr-branch created from godot-rewrite, rules + plan written. Nothing else done yet.
- 1.1 done (study only, no code): FACTS
  - World = one Godot scene (solo.gd extends world.gd). Shared ground Rect2(-200,-340,400,520) (x,z), one outer invisible wall (solo.gd _shared_ground). Ground top y=0.
  - Map registry: godot/scripts/maps.gd LIST (id, offset, radius, script, zone, walk_only). New map = one entry + script with `const SPAWN`. zone.gd/builder.gd = quick low-poly zones (Builder.box/cyl/ball, one mesh).
  - Roads: godot/scripts/roads.gd PATHS = polylines in world XZ, WIDTH 3.6 m, flat 0.04 m slabs at y 0.01 (no collider, ground is the floor). on_road() keeps trees/grass off. Boulevard z=48 (x -172..172), avenues x=-90 and x=100 (z 48..-300), cross streets z=-118, z=-180.
  - River: landscape.gd river_z(x) = -102 + 9*sin(x/28), half width 6 m, bridges at x=-90, -8.9, 100 (planks flush with road, so cars/boards cross easily).
  - Existing offsets: meadow (0,0,0) r36; villa (-43.5,-59) r34; skate plaza (-10.6,-147) r30; boom park (-10.6,-255) r70; sakura (62,6); couple (58,-57); carnival (140,-30); stadium (142,-150); campground (145,-255); hoops (45,-148); beach (0,112) r75; sky castle (-43,29.2,-37).
  - Vehicles: car.gd (Pantera, arcade CharacterBody3D, no net sync), skateboard.gd (synced: fields bd/bc/bs/bp/bt). No cycle yet.
  - Free land for the city: x -192..-92, z -75..25 (west of avenue x=-90, south of the river (water edge about z -86 at x -145), north of boulevard z=48). Plan: city chunk offset (-142,0,-25), radius 50.
- 1.2 done (inspect only): uploaded snow_usmc.rbxl = a big Roblox snow / USMC base place (126k instances: 51k Part, 19k MeshPart, 13k Model, 9k UnionOperation, 1.4k Seat, 800 Sound, 750 Script; 92 MB of embedded strings). Same limit as the villa .rbxm: MeshParts point at Roblox cloud asset ids, so no usable meshes. NOT a city. Decision: do not import it; build the city procedurally in Godot (low-poly, MultiMesh). The file is only a style reference. (It is 48 MB, not committed.)
