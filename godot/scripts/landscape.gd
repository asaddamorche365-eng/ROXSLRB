extends Node3D
# Step 14 - everything between the maps: the winding river, wooden bridges, road lamps, scattered
# trees and grass on all the empty ground.
const Builder := preload("res://scripts/builder.gd")
const Roads := preload("res://scripts/roads.gd")
const Maps := preload("res://scripts/maps.gd")
const Zone := preload("res://scripts/zone.gd")
const Grass := preload("res://scripts/grass.gd")
const Foliage := preload("res://scripts/foliage.gd")
const Graphics := preload("res://scripts/graphics.gd")
const FarGrass := preload("res://scripts/grass_far.gd")
const HALF_WATER := 6.0
const BRIDGES := [-90.0, -8.9, 100.0]
# the older maps draw their own lawns (world rects), no second layer there
const OWN_LAWNS := [Rect2(-76, -90, 65, 65), Rect2(-36, -167, 51, 44), Rect2(-2.6, -241, 13.5, 6.5)]
const BOOM := Rect2(-73, -327, 134, 144)

var world: Node
var _mask: Image          # white = world grass (see _grass)
var _mask_rect := Rect2()

static func river_z(x: float) -> float:
	return -102.0 + 9.0 * sin(x / 28.0)

static func on_river(p: Vector2, margin := 0.0) -> bool:
	return absf(p.y - river_z(p.x)) < HALF_WATER + margin

func setup(game: Node, ground: Rect2) -> void:
	world = game
	add_to_group("landscape")
	_river(ground)
	_bridges()
	_sky_stairs()
	_trees_and_lamps(ground)
	_grass(ground)

func _river(g: Rect2) -> void:
	# [half width, height, colour]: sand banks under the water
	for layer in [[HALF_WATER + 2.2, -0.022, "#d9c58b"], [HALF_WATER, -0.008, "#3d9bd9"], [1.6, -0.004, "#6fc0ee"]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var x := g.position.x
		while x < g.end.x:
			var x2 := minf(x + 4.0, g.end.x)
			var w: float = layer[0]
			var a := Vector3(x, layer[1], river_z(x) - w)
			var b := Vector3(x2, layer[1], river_z(x2) - w)
			var c := Vector3(x2, layer[1], river_z(x2) + w)
			var d := Vector3(x, layer[1], river_z(x) + w)
			for p in [a, b, c, a, c, d]:
				st.set_normal(Vector3.UP)
				st.add_vertex(p)
			x = x2
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(layer[2])
		mat.roughness = 0.25 if layer[1] > -0.02 else 1.0
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		add_child(mi)

func _bridges() -> void:
	var b := Builder.new()
	for x: float in BRIDGES:
		var z := river_z(x)
		for i in 15:   # planks, flush with the road so walking over is smooth
			b.box(Vector3(x, 0.02, z - 8.4 + i * 1.2), Vector3(4.6, 0.04, 1.05), "#8a5a2b" if i % 2 == 0 else "#7a4d22")
		for side in [-2.5, 2.5]:
			b.box(Vector3(x + side, 1.0, z), Vector3(0.18, 0.18, 17.0), "#5b3a1a")
			b.box(Vector3(x + side, 0.5, z), Vector3(0.1, 0.1, 17.0), "#5b3a1a", true)
			for i in 6:
				b.box(Vector3(x + side, 0.55, z - 8.4 + i * 3.36), Vector3(0.25, 1.1, 0.25), "#5b3a1a", true)
	b.commit(self)

# from the south boulevard up to the Sky Castle rim: drawn as steps, walked as a ramp
func _sky_stairs() -> void:
	var castle := Maps.offset_of(Maps.find("sky_castle"))
	var foot := Vector3(castle.x, -0.03, 46.0)
	var top := Vector3(castle.x, castle.y, castle.z + 74.0 * 1.8 / 5.25 + 1.0)
	var b := Builder.new()
	var run := foot.z - top.z
	var rise := top.y - foot.y
	var tilt := atan2(rise, run)
	var length := Vector2(run, rise).length()
	var xf := Transform3D(Basis(Vector3.RIGHT, tilt), (foot + top) / 2.0 - Vector3(0, 0.2 / cos(tilt), 0))
	var shapes := [[Vector3(4.0, 0.4, length), xf], [Vector3(4.0, 0.4, 5.0), Transform3D(Basis.IDENTITY, top + Vector3(0, -0.22, -2.55))]]
	for side in [-2.1, 2.1]:
		shapes.append([Vector3(0.2, 1.2, length), xf.translated_local(Vector3(side, 0.8, 0))])
	for part in shapes:
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = part[0]
		col.shape = box
		col.transform = part[1]
		b.body.add_child(col)
	var steps := int(rise / 0.35)
	for i in steps:
		var t := (i + 0.5) / steps
		var at := foot.lerp(top, t)
		b.box(at - Vector3(0, 0.2, 0), Vector3(4.0, 0.3, run / steps + 0.05), "#f1f5f9" if i % 2 == 0 else "#cbd5e1")
		if i % 5 == 0:
			for side in [-2.1, 2.1]:
				b.box(at + Vector3(side, 0.6, 0), Vector3(0.25, 1.4, 0.25), "#fbbf24")
	b.box(top + Vector3(0, -0.22, -2.55), Vector3(4.0, 0.4, 5.0), "#f1f5f9")
	b.commit(self)

func _blocked(p: Vector2) -> bool:
	if Roads.on_road(p, 3.5) or on_river(p, 4.0) or BOOM.grow(4).has_point(p):
		return true
	for e in Maps.LIST:
		var o := Maps.offset_of(e)
		var keep := float(e.get("radius", 30.0)) + 3.0
		if o.y < 10.0 and str(e["id"]) != "beach" and p.distance_to(Vector2(o.x, o.z)) < keep:
			return true
	return p.y > 96.0   # the beach

func _trees_and_lamps(g: Rect2) -> void:
	# 15.1: real textured trees (trees.glb, swaying), a few per 20 m square, drawn as MultiMeshes per 60 m cell
	var rng := RandomNumberGenerator.new()
	rng.seed = 1404
	var cells := {}
	var tones := ["green", "green", "green", "autumn", "pink"]
	var x := g.position.x + 6.0
	while x < g.end.x - 4.0:
		var z := g.position.y + 6.0
		while z < g.end.y - 4.0:
			var p := Vector2(x + rng.randf_range(-7, 7), z + rng.randf_range(-7, 7))
			var keep := rng.randf() < 0.55
			var tone: String = tones[rng.randi() % tones.size()]
			var h := rng.randf_range(5.0, 7.2)
			var yaw := rng.randf() * TAU
			var variant := rng.randi() % 2
			z += 20.0
			if not keep or _blocked(p):
				continue
			var key := Vector2i((p / 60.0).floor())
			if not cells.has(key):
				cells[key] = []
			cells[key].append([Vector3(p.x, 0, p.y), h, tone, yaw, variant])
		x += 20.0
	var far := 100.0 if Graphics.is_low() else 150.0
	for key: Vector2i in cells:
		Foliage.add_forest(self, Vector3((key.x + 0.5) * 60.0, 0, (key.y + 0.5) * 60.0), cells[key], far)
	var lamps := Builder.new()
	for path in Roads.PATHS:
		for i in path.size() - 1:
			var a: Vector2 = path[i]
			var d: Vector2 = path[i + 1] - a
			var side := d.orthogonal().normalized() * (Roads.WIDTH / 2.0 + 0.8)
			var s := 14.0
			while s < d.length():
				var p := a + d.normalized() * s + side
				s += 26.0
				if not (Roads.on_road(p, 0.4) or on_river(p, 3.0) or BOOM.has_point(p) or (absf(p.x + 43.0) < 3.0 and p.y < 47.0 and p.y > -15.0)):
					lamps.lamp(Vector3(p.x, 0, p.y))
	lamps.commit(self)

# one mask for the whole world (1 m per pixel), white = grass
func _grass(g: Rect2) -> void:
	var img := Image.create_empty(int(g.size.x), int(g.size.y), false, Image.FORMAT_L8)
	img.fill(Color.WHITE)
	var black := func(r: Rect2) -> void:
		img.fill_rect(Rect2i(Vector2i((r.position - g.position).floor()), Vector2i(r.size.ceil())), Color.BLACK)
	for r: Rect2 in OWN_LAWNS:
		black.call(r)
	for id in Zone.PAVED:
		var o := Maps.offset_of(Maps.find(id))
		for r: Rect2 in Zone.PAVED[id]:
			black.call(Rect2(r.position + Vector2(o.x, o.z), r.size))
	for x in int(g.size.x):
		var wx := g.position.x + x + 0.5
		black.call(Rect2(wx - 0.5, river_z(wx) - HALF_WATER - 2.0, 1, (HALF_WATER + 2.0) * 2.0))
	for y in int(g.size.y):
		for x in int(g.size.x):
			var p := g.position + Vector2(x + 0.5, y + 0.5)
			if p.length() < 36.0 or Roads.on_road(p, 0.5):
				img.set_pixel(x, y, Color.BLACK)
	_mask = img
	_mask_rect = g
	var tex := ImageTexture.create_from_image(img)
	var grass: Node3D = Grass.new()   # 14.1: fixed near grass (big + small blocks) over the whole world
	add_child(grass)
	grass.set("world", world)
	grass.call("setup", g, tex, img)
	FarGrass.build(self, g, img, 4242)   # whole-world grass on all the empty ground, built once

func _process(_delta: float) -> void:
	var pl := world.get("player") as Node3D if world else null
	if pl:
		FarGrass.set_hole(pl.global_position)

# Footsteps: is this spot (world x, z) grass? The world grass mask plus the older maps' own lawns.
func is_grass(p: Vector2) -> bool:
	for r: Rect2 in OWN_LAWNS:
		if r.has_point(p):
			return true
	# the Meadow draws its own grass (round the stone fort), so the world mask is black there
	if p.length() > 13.6 and p.length() < 36.0 and not Roads.on_road(p, 0.0):
		return true
	if _mask == null or not _mask_rect.has_point(p):
		return false
	var q := (p - _mask_rect.position).floor()
	return _mask.get_pixel(int(q.x), int(q.y)).r > 0.5
