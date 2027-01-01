extends Node3D
# Step 20.3 - the open land outside the maps. Trees are made in 100 m cells round the player (the same
# cell always gets the same trees), far cells are freed. Patches of forest and clearings come from a
# noise. Nothing here is saved or sent: every phone makes the same trees.
const Foliage := preload("res://scripts/foliage.gd")
const Graphics := preload("res://scripts/graphics.gd")
const Roads := preload("res://scripts/roads.gd")
const River := preload("res://scripts/river.gd")
const CELL := 100.0
const TONES := ["green", "green", "green", "autumn", "pink"]

var world: Node
var land := Rect2()                # the far ground
var holes: Array = []              # Rect2: the maps, the corridor, the base (no wilderness there)
var radius := 140.0 if Graphics.is_low() else 200.0
var cells := {}                    # Vector2i -> Node3D
var _noise := FastNoiseLite.new()
var _wait := 0.0

func setup(game: Node, far: Rect2, avoid: Array) -> void:
	world = game
	land = far
	holes = avoid
	# Landscape reads this after world setup to extend the river to
	# both actual edges of the far ground, independent of setup order.
	world.set_meta("roxs_river_far", far)
	_noise.seed = 2026
	_noise.frequency = 1.0 / 260.0

func _process(delta: float) -> void:
	_wait -= delta
	var player = world.get("player") if world else null
	if _wait > 0.0 or player == null:
		return
	_wait = 0.4
	var p: Vector3 = player.global_position
	var here := Vector2(p.x, p.z)
	for c: Vector2i in cells.keys():
		if _center(c).distance_to(here) > radius + 80.0:
			cells[c].queue_free()
			cells.erase(c)
	var n := int(ceil(radius / CELL))
	var pc := Vector2i(int(floor(p.x / CELL)), int(floor(p.z / CELL)))
	var best := Vector2i.ZERO
	var best_d := 1.0e9
	for dx in range(-n, n + 1):
		for dz in range(-n, n + 1):
			var c := Vector2i(pc.x + dx, pc.y + dz)
			var d := _center(c).distance_to(here)
			if d < radius and d < best_d and not cells.has(c):
				best_d = d
				best = c
	if best_d < 1.0e9:
		_build(best)   # one cell per check, nearest first

func _center(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * CELL, (c.y + 0.5) * CELL)

func _build(c: Vector2i) -> void:
	var cell := Node3D.new()
	cells[c] = cell
	add_child(cell)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(c.x * 7919, c.y * 104729))
	var trees := []
	for i in 9:
		var p := Vector2((c.x + rng.randf()) * CELL, (c.y + rng.randf()) * CELL)
		var h := rng.randf_range(5.5, 8.0)
		var tone: String = TONES[rng.randi() % TONES.size()]
		var yaw := rng.randf() * TAU
		var variant := rng.randi() % 2
		if _noise.get_noise_2d(p.x, p.y) < -0.12:   # clearing
			continue
		if not land.grow(-40.0).has_point(p) or p.y > 150.0 or Roads.on_road(p, 5.0):
			continue
		if River.on_water(p, River.MAX_BANK + 5.0) or River.on_bridge(p, 5.0):
			continue
		var blocked := false
		for r: Rect2 in holes:
			if r.has_point(p):
				blocked = true
		if not blocked:
			trees.append([Vector3(p.x, 0, p.y), h, tone, yaw, variant])
	if not trees.is_empty():
		var centre := _center(c)
		Foliage.add_forest(cell, Vector3(centre.x, 0, centre.y), trees, radius + 60.0)
