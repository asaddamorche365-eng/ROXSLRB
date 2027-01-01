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
const River := preload("res://scripts/river.gd")
const HALF_WATER := River.HALF_WATER
const BRIDGES := River.BRIDGES
# the older maps draw their own lawns (world rects), no second layer there
const OWN_LAWNS := [Rect2(-76, -90, 65, 65), Rect2(-36, -167, 51, 44), Rect2(-2.6, -241, 13.5, 6.5)]
const BOOM := Rect2(-73, -327, 134, 144)

var world: Node
var _mask: Image          # white = world grass (see _grass)
var _mask_rect := Rect2()

static func river_z(x: float) -> float:
	return River.center(x)

static func on_river(p: Vector2, margin := 0.0) -> bool:
	return River.on_water(p, margin)

static func draw_river_map(canvas: CanvasItem, world_rect: Rect2, screen_rect: Rect2) -> void:
	River.draw_map(canvas, world_rect, screen_rect)

func setup(game: Node, ground: Rect2) -> void:
	world = game
	add_to_group("landscape")
	_river(ground)
	_bridges()
	_sky_stairs()
	_trees_and_lamps(ground)
	_grass(ground)

func _river(g: Rect2) -> void:
	# The wilderness supplies the actual outer world bounds.
	# Store the central section so the extensions never overlap it.
	world.set_meta("roxs_river_ground", g)
	world.set_meta(River.WATER_META, River.water_material(self))
	_river_sections(g.position.x, g.end.x)
	_extend_river.call_deferred(g)

func _extend_river(g: Rect2) -> void:
	if not is_instance_valid(world):
		return
	var far: Rect2 = world.get_meta("roxs_river_far", g)
	if far.position.x < g.position.x:
		_river_sections(far.position.x, g.position.x)
	if far.end.x > g.end.x:
		_river_sections(g.end.x, far.end.x)

func _river_sections(left: float, right: float) -> void:
	# Separate meshes allow the renderer to cull distant river sections.
	# The same path supplies both banks of the central and extended river.
	var low := Graphics.is_low()
	var x := left
	while x < right:
		var x2 := minf(x + 192.0, right)
		River.build(self, x, x2)
		River.add_reeds(self, x, x2, low)
		x = x2

func _bridges() -> void:
	var b := Builder.new()
	var half := River.BRIDGE_HALF
	var span := half * 2.0
	var width := River.BRIDGE_WIDTH
	var plank_count := ceili(span / 1.0)
	var plank_length := span / float(plank_count)
	var rail_length := span - 2.0
	var post_intervals := ceili(rail_length / 3.0)
	for x: float in BRIDGES:
		var z := river_z(x)
		# One uninterrupted collision surface. Its top is at ground level;
		# the visible boards match the height of the adjoining road.
		b.box(Vector3(x, -0.075, z), Vector3(width, 0.15, span), "#68421f", true)
		for i in plank_count:
			var pz := z - half + (float(i) + 0.5) * plank_length
			var color := "#956437" if i % 2 == 0 else "#86562b"
			b.box(Vector3(x, 0.015, pz), Vector3(width, 0.03, plank_length), color)
		for direction: float in [-1.0, 1.0]:
			var sx := x + direction * (width * 0.5 + 0.12)
			b.box(Vector3(sx, 1.03, z), Vector3(0.18, 0.16, rail_length), "#5b3a1a")
			b.box(Vector3(sx, 0.5, z), Vector3(0.12, 0.12, rail_length), "#704522")
			# One smooth rail collider per side, with no protruding post colliders.
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.22, 1.1, rail_length)
			var col := CollisionShape3D.new()
			col.shape = shape
			col.position = Vector3(sx, 0.55, z)
			b.body.add_child(col)
			for i in range(post_intervals + 1):
				var pz := z - rail_length * 0.5 + rail_length * float(i) / float(post_intervals)
				b.box(Vector3(sx, 0.56, pz), Vector3(0.24, 1.12, 0.24), "#5b3a1a")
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
	if Roads.on_road(p, 3.5) or on_river(p, River.MAX_BANK + 4.0) or River.on_bridge(p, 3.5) or BOOM.grow(4).has_point(p):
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
				if not (Roads.on_road(p, 0.4) or on_river(p, River.MAX_BANK + 1.5) or River.on_bridge(p, 1.5) or BOOM.has_point(p) or (absf(p.x + 43.0) < 3.0 and p.y < 47.0 and p.y > -15.0)):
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
	# Allow for the full sand bank, mask pixel rounding and the longest
	# wind-blown far-grass blades.
	var river_clearance := HALF_WATER + River.MAX_BANK + 3.0
	for x in int(g.size.x):
		var wx := g.position.x + x + 0.5
		var z := river_z(wx)
		var y0 := clampi(floori(z - river_clearance - g.position.y), 0, img.get_height())
		var y1 := clampi(ceili(z + river_clearance - g.position.y), 0, img.get_height())
		if y1 > y0:
			img.fill_rect(Rect2i(x, y0, 1, y1 - y0), Color.BLACK)
	for bx: float in BRIDGES:
		black.call(Rect2(bx - River.BRIDGE_WIDTH * 0.5 - 2.0, river_z(bx) - River.BRIDGE_HALF - 2.0, River.BRIDGE_WIDTH + 4.0, River.BRIDGE_HALF * 2.0 + 4.0))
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

# Footsteps: is this spot (world x, z) grass? The world grass mask plus the older maps' own lawns.
func is_grass(p: Vector2) -> bool:
	if on_river(p, River.MAX_BANK) or River.on_bridge(p, 0.5):
		return false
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
