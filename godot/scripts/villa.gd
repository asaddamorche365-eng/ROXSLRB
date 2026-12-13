extends "res://scripts/map_kit.gd"
# Step 7.2 - Luxury Villa map (web/plaza_villa.js buildVilla): garden, front terrace, house with
# living room (fireplace, piano), office, hall, dining room, kitchen. Walkable, furniture collides.
# Web units * UNIT = metres, origin = villa centre, y = 0 ground. Not done (later): sitting on
# chairs/sofas, coffee cups in hand, piano sound, wall fading (the roof just hides while you are inside).

const Graphics := preload("res://scripts/graphics.gd")
const F := 0.08            # house floor top (web: 0.5, kept tiny so the capsule walks in without a step)
const TD := 0.1            # terrace deck top
const WH := 13.5           # wall height
const SPAWN := Vector3(1.0, 0.3, 66.0) * UNIT   # garden path, looking at the house

var roof: Node3D
var world_player: Node3D
var paint_cache := {}

func _ready() -> void:
	_kit_ready()
	_materials()
	_ground()
	_house_floor()
	_walls()
	_roof_parts()
	_living()
	_office()
	_hall()
	_dining()
	_kitchen()
	_terrace()
	_garden()
	_flush()
	_plants()

func _process(delta: float) -> void:
	_kit_process(delta)
	if world_player == null:
		world_player = get_parent().get("player") as Node3D
	if world_player != null and roof != null:
		var p := world_player.position / UNIT
		roof.visible = not (absf(p.x) < 36.0 and absf(p.z) < 22.0)

# ---------------------------------------------------------------- materials

func _materials() -> void:
	mats["floor"] = _tex_mat(_pattern(128, 8, 3, Color("#3a2411"), Vector2(24, 32) / 360.0, Vector2(0.38, 0.5), Vector2(0.45, 0.62), 21), 10.0)
	mats["tile"] = _tex_mat(_pattern(64, 2, 2, Color("#9a9288"), Vector2(30, 40) / 360.0, Vector2(0.02, 0.07), Vector2(0.9, 0.97), 22), 7.0)
	mats["stone"] = _tex_mat(_pattern(128, 8, 4, Color("#4a463f"), Vector2(28, 36) / 360.0, Vector2(0.05, 0.12), Vector2(0.45, 0.62), 23), 6.0)
	mats["deck"] = _tex_mat(_pattern(64, 6, 1, Color("#3d2b1a"), Vector2(26, 32) / 360.0, Vector2(0.2, 0.3), Vector2(0.5, 0.62), 24), 6.0)
	mats["grass"] = _tex_mat(_grass_tex(), 7.0)
	mats["books"] = _tex_mat(_books_tex(), 6.0)
	var named := {"cream": "#f0e8da", "plasterIn": "#f4ede0", "wood": "#9a6a3c", "woodDark": "#5b3a1f", "woodLight": "#c99a62",
		"black": "#22262c", "white": "#f7f5f0", "fabric": "#6b7f94", "fabric2": "#b86b4b", "cushion": "#e8d9b5", "leather": "#5a3b2a",
		"green": "#3f7d3a", "pot": "#b3623f", "marble": "#eeeae2", "steel": "#b5bcc4", "piano": "#15171b", "roofdark": "#3b3f47",
		"fascia": "#e9e1d2", "soffit": "#b98652", "cup": "#ffffff", "coffee": "#3a2113", "pink": "#e0527a", "gold": "#f5c542",
		"trunk": "#6b4428", "leaf": "#4f8f2e", "chim": "#555049", "fridge": "#f0ede6"}
	for k in named:
		mats[k] = _plain(Color(named[k]))
	mats["lamp"] = _plain(Color("#fff2c4"), true)
	var glass := _plain(Color(0.67, 0.85, 0.94, 0.22))
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mats["glass"] = glass
	for k in ["cream", "plasterIn"]:
		(mats[k] as StandardMaterial3D).roughness = 0.95

func _books_tex() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var img := Image.create_empty(64, 32, false, Image.FORMAT_RGB8)
	img.fill(Color("#3b2412"))
	var x := 0
	while x < 64:
		var w := 2 + rng.randi() % 3
		img.fill_rect(Rect2i(x, 1 + rng.randi() % 4, w - 1, 30), Color.from_hsv(rng.randf(), 0.4 + rng.randf() * 0.3, 0.3 + rng.randf() * 0.25))
		x += w
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _paint_tex(i: int) -> ImageTexture:
	if paint_cache.has(i % 4):
		return paint_cache[i % 4]
	var pal: Array = [["#1e3a8a", "#f59e0b", "#fde68a"], ["#7f1d1d", "#fca5a5", "#fef3c7"], ["#064e3b", "#6ee7b7", "#fef9c3"], ["#312e81", "#f472b6", "#e0e7ff"]][i % 4]
	var rng := RandomNumberGenerator.new()
	rng.seed = 50 + i
	var img := Image.create_empty(64, 48, false, Image.FORMAT_RGB8)
	img.fill(Color(pal[0]))
	for k in 9:
		img.fill_rect(Rect2i(rng.randi() % 50, rng.randi() % 36, 6 + rng.randi() % 14, 6 + rng.randi() % 12), Color(pal[1 + k % 2]).lerp(Color(pal[0]), 0.4))
	img.fill_rect(Rect2i(44, 8, 10, 10), Color(pal[2]))
	img.fill_rect(Rect2i(0, 38, 64, 10), Color(pal[0]).darkened(0.35))
	var t := ImageTexture.create_from_image(img)
	paint_cache[i % 4] = t
	return t

func _rug_tex(c1: String, c2: String) -> ImageTexture:
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
	img.fill(Color(c1))
	img.fill_rect(Rect2i(3, 3, 58, 58), Color(c2))
	img.fill_rect(Rect2i(5, 5, 54, 54), Color(c1))
	img.fill_rect(Rect2i(9, 9, 46, 46), Color(c2))
	img.fill_rect(Rect2i(11, 11, 42, 42), Color(c1))
	img.fill_rect(Rect2i(26, 26, 12, 12), Color(c2))
	return ImageTexture.create_from_image(img)

# ---------------------------------------------------------------- short helpers (web style)

# Box by centre.
func _bc(key: String, w: float, h: float, d: float, x: float, y: float, z: float, ry := 0.0) -> void:
	_boxb(key, w, h, d, Vector3(x, y, z), Basis(Vector3.UP, ry))

# Cylinder by centre height.
func _cc(key: String, r_top: float, r_bottom: float, h: float, x: float, y: float, z: float, seg := 10) -> void:
	_cyl(key, r_top, r_bottom, h, x, y - h / 2.0, z, seg)

func _sph(key: String, r: float, x: float, y: float, z: float, ysq := 1.0) -> void:
	var m := SphereMesh.new()
	m.radius = r * UNIT
	m.height = 2.0 * r * ysq * UNIT
	m.radial_segments = 10
	m.rings = 5
	_st(key).append_from(m, 0, Transform3D(Basis.IDENTITY, Vector3(x, y, z) * UNIT))

func _vcol(x0: float, x1: float, z0: float, z1: float, top: float) -> void:
	_solid(x0, x1, z0, z1, 0.0, top)

func _fcol(cx: float, cz: float, w: float, d: float, ry: float, top: float) -> void:
	if absf(sin(ry)) > 0.7:
		var t := w
		w = d
		d = t
	_vcol(cx - w / 2.0, cx + w / 2.0, cz - d / 2.0, cz + d / 2.0, top)

func _cupat(x: float, y: float, z: float) -> void:
	_cc("cup", 0.3, 0.24, 0.5, x, y + 0.25, z, 8)
	_cc("coffee", 0.26, 0.26, 0.04, x, y + 0.46, z, 8)

func _plant(lx: float, lz: float, s := 1.0) -> void:
	_cc("pot", 0.9 * s, 0.7 * s, 1.5 * s, lx, F + 0.75 * s, lz)
	_sph("green", 1.4 * s, lx, F + 2.6 * s, lz, 1.1)
	_sph("green", 1.0 * s, lx + 0.5 * s, F + 3.5 * s, lz - 0.3 * s, 1.1)
	_vcol(lx - 0.8 * s, lx + 0.8 * s, lz - 0.8 * s, lz + 0.8 * s, F + 1.6 * s)

func _table(lx: float, lz: float, w: float, d: float, h: float, key: String, round_top := false) -> void:
	if round_top:
		_cc(key, w / 2.0, w / 2.0, 0.3, lx, F + h, lz, 20)
		_cc("woodDark", 0.35, 0.5, h, lx, F + h / 2.0, lz, 8)
		_cc("woodDark", 1.2, 1.2, 0.12, lx, F + 0.06, lz, 12)
		_vcol(lx - w / 2.0, lx + w / 2.0, lz - w / 2.0, lz + w / 2.0, F + h + 0.3)
		return
	_bc(key, w, 0.3, d, lx, F + h, lz)
	for ab in [[-1, -1], [1, -1], [-1, 1], [1, 1]]:
		_bc("woodDark", 0.45, h, 0.45, lx + ab[0] * (w / 2.0 - 0.5), F + h / 2.0, lz + ab[1] * (d / 2.0 - 0.5))
	_vcol(lx - w / 2.0, lx + w / 2.0, lz - d / 2.0, lz + d / 2.0, F + h + 0.3)

func _chair(lx: float, lz: float, yaw: float) -> void:
	var sx := sin(yaw)
	var cz := cos(yaw)
	_bc("woodDark", 2.6, 0.3, 2.6, lx, F + 1.55, lz, yaw)
	for ab in [[-1.1, -1.1], [1.1, -1.1], [-1.1, 1.1], [1.1, 1.1]]:
		_bc("woodDark", 0.25, 1.5, 0.25, lx + ab[0] * cz + ab[1] * sx, F + 0.75, lz - ab[0] * sx + ab[1] * cz)
	_bc("woodDark", 2.6, 2.6, 0.25, lx - sx * 1.2, F + 3.0, lz - cz * 1.2, yaw)
	_bc("fabric2", 2.3, 0.18, 2.3, lx, F + 1.78, lz, yaw)
	_fcol(lx, lz, 2.8, 2.8, yaw, F + 1.7)
	_seat(lx, lz, yaw, F + 2.1, "chair")

func _sofa(lx: float, lz: float, yaw: float, length: float, n: int) -> void:
	var sx := sin(yaw)
	var cz := cos(yaw)
	var p := func(a: float, b: float) -> Vector2: return Vector2(lx + a * cz + b * sx, lz - a * sx + b * cz)
	var part := func(key: String, w: float, h: float, d: float, a: float, b: float, y: float) -> void:
		var q: Vector2 = p.call(a, b)
		_bc(key, w, h, d, q.x, y, q.y, yaw)
	part.call("fabric", length, 1.4, 4.4, 0.0, 0.0, F + 0.9)
	part.call("fabric", length, 3.2, 1.1, 0.0, -1.65, F + 2.6)
	part.call("fabric", 1.2, 2.5, 4.4, -length / 2.0 + 0.6, 0.0, F + 1.7)
	part.call("fabric", 1.2, 2.5, 4.4, length / 2.0 - 0.6, 0.0, F + 1.7)
	var cw := (length - 2.4) / n
	for i in n:
		part.call("cushion", cw - 0.12, 0.45, 3.1, -length / 2.0 + 1.2 + cw * (i + 0.5), 0.35, F + 1.8)
	_fcol(lx, lz, length, 4.4, yaw, F + 2.2)
	for i in n:
		var at: Vector2 = p.call(-length / 2.0 + 1.2 + cw * (i + 0.5), 0.2)
		_seat(at.x, at.y, yaw, F + 2.25, "sofa")

func _stool(lx: float, lz: float) -> void:
	_cc("woodDark", 0.9, 0.9, 0.3, lx, F + 2.4, lz, 12)
	_cc("steel", 0.12, 0.12, 2.3, lx, F + 1.2, lz, 6)
	_cc("steel", 0.9, 0.9, 0.12, lx, F + 0.06, lz, 12)
	_vcol(lx - 0.9, lx + 0.9, lz - 0.9, lz + 0.9, F + 2.6)
	_seat(lx, lz, 0.0, F + 2.95, "stool")   # kitchen: faces the island

func _frame(i: int, w: float, h: float, x: float, y: float, z: float, ry: float) -> void:
	_bc("woodLight", w + 0.5, h + 0.5, 0.15, x, F + y, z, ry)
	var q := QuadMesh.new()
	q.size = Vector2(w, h) * UNIT
	var m := StandardMaterial3D.new()
	m.albedo_texture = _paint_tex(i)
	m.roughness = 0.6
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.position = Vector3(x + sin(ry) * 0.1, F + y, z + cos(ry) * 0.1) * UNIT
	mi.rotation.y = ry
	add_child(mi)

func _rug(c1: String, c2: String, w: float, d: float, x: float, z: float) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(w, d) * UNIT
	var m := StandardMaterial3D.new()
	m.albedo_texture = _rug_tex(c1, c2)
	m.roughness = 1.0
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.rotation.x = -PI / 2.0
	mi.position = Vector3(x, F + 0.06, z) * UNIT
	add_child(mi)

func _lamp(lx: float, lz: float, y: float) -> void:
	_cc("black", 0.12, 0.12, y, lx, F + y / 2.0, lz, 6)
	_cc("black", 0.5, 0.5, 0.1, lx, F + 0.05, lz)
	_cc("lamp", 0.6, 0.9, 1.2, lx, F + y + 0.4, lz)

# ---------------------------------------------------------------- ground, floor, walls, roof

func _ground() -> void:
	_box("grass", 190.0, 1.0, 190.0, 0.0, -1.0, 5.0)
	_solid(-95.0, 95.0, -90.0, 100.0, -1.0, 0.0)
	# invisible fence round the lawn
	_solid(-96.0, -95.0, -90.0, 100.0, 0.0, 40.0)
	_solid(95.0, 96.0, -90.0, 100.0, 0.0, 40.0)
	_solid(-96.0, 96.0, -91.0, -90.0, 0.0, 40.0)
	_solid(-96.0, 96.0, 100.0, 101.0, 0.0, 40.0)

func _house_floor() -> void:
	_box("floor", 74.0, F, 46.0, 0.0, 0.0, 0.0)
	_box("tile", 28.0, 0.04, 44.0, 22.0, F, 0.0)
	_box("tile", 14.0, 0.04, 44.0, 1.0, F, 0.0)
	_solid(-36.6, 36.6, -22.6, 22.6, 0.0, F)
	_box("deck", 46.0, TD, 13.0, 0.0, 0.0, 28.5)
	_solid(-23.0, 23.0, 22.4, 35.0, 0.0, TD)
	for i in 10:
		_box("stone", 2.4, 0.12, 1.6, 1.0 + (0.7 if i % 2 == 1 else -0.7), 0.0, 38.6 + i * 2.4)
	# stone skirt round the house
	for s in [[74.3, 1.5, 0.0, -21.9], [1.5, 44.0, -35.9, 0.0], [1.5, 44.0, 35.9, 0.0], [33.0, 1.5, -19.6, 21.9], [30.0, 1.5, 21.0, 21.9]]:
		_box("stone", s[0], 2.4, s[1], s[2], 0.0, s[3])

func _win(a: float, b: float, y0 := 3.4) -> Dictionary:
	return {"a": a, "b": b, "y0": y0, "y1": 10.6, "glass": true}

func _dooropening(a: float, b: float) -> Dictionary:
	return {"a": a, "b": b, "y0": 0.0, "y1": 10.0, "glass": false}

# ax "x": wall runs along x at z = c; "z": runs along z at x = c.
func _wall(ax: String, c: float, a0: float, a1: float, ops: Array, thick := 1.2, key := "cream") -> void:
	var th := thick
	ops.sort_custom(func(p, q): return p["a"] < q["a"])
	var pieces: Array = []
	var cur := a0
	for o in ops:
		if o["a"] > cur:
			pieces.append([cur, o["a"], 0.0, WH])
		if o["y0"] > 0.0:
			pieces.append([o["a"], o["b"], 0.0, o["y0"]])
		if o["y1"] < WH:
			pieces.append([o["a"], o["b"], o["y1"], WH])
		if o["glass"]:
			var mid: float = (o["a"] + o["b"]) / 2.0
			var gh: float = o["y1"] - o["y0"]
			var gl: float = o["b"] - o["a"]
			var gy: float = F + o["y0"]
			if ax == "x":
				_box("glass", gl, gh, 0.25, mid, gy, c)
				_box("black", 0.25, gh, 0.45, mid, gy, c)
			else:
				_box("glass", 0.25, gh, gl, c, gy, mid)
				_box("black", 0.45, gh, 0.25, c, gy, mid)
		cur = o["b"]
	if a1 > cur:
		pieces.append([cur, a1, 0.0, WH])
	for p in pieces:
		var length: float = p[1] - p[0]
		var h: float = p[3] - p[2]
		var mid: float = (p[0] + p[1]) / 2.0
		if ax == "x":
			_box(key, length, h, th, mid, F + p[2], c)
		else:
			_box(key, th, h, length, c, F + p[2], mid)
	# collision: solid runs plus window spans (windows are solid)
	var pad := 0.3
	var solid_runs: Array = []
	cur = a0
	for o in ops:
		if o["a"] > cur:
			solid_runs.append([cur, o["a"]])
		if o["y0"] > 0.0:
			solid_runs.append([o["a"], o["b"]])
		cur = o["b"]
	if a1 > cur:
		solid_runs.append([cur, a1])
	for r in solid_runs:
		var s0: float = r[0] - (pad if r[0] == a0 else 0.0)
		var s1: float = r[1] + (pad if r[1] == a1 else 0.0)
		if ax == "x":
			_solid(s0, s1, c - th / 2.0 - pad, c + th / 2.0 + pad, 0.0, WH + 1.0)
		else:
			_solid(c - th / 2.0 - pad, c + th / 2.0 + pad, s0, s1, 0.0, WH + 1.0)

func _walls() -> void:
	_wall("x", -21.4, -36.0, 36.0, [_win(-33, -23), _win(-19, -9), _win(10, 17), _win(27, 34)])                       # back
	_wall("x", 21.4, -36.0, 36.0, [_win(-33, -23), _win(-19, -9), _dooropening(-3, 5), _win(13, 21, 4.8), _win(25, 33, 4.8)])   # front, door in the hall
	_wall("z", -35.4, -22.0, 22.0, [])
	_wall("z", 35.4, -22.0, 22.0, [_win(-18, -8)])
	_wall("z", -6.0, -22.0, 22.0, [_dooropening(-13, -1), _dooropening(8, 15)], 0.8, "plasterIn")   # living|office -> hall
	_wall("z", 8.0, -22.0, 22.0, [_dooropening(-15, -5), _dooropening(5, 15)], 0.8, "plasterIn")    # hall -> dining|kitchen
	_wall("x", 2.0, -36.0, -6.0, [_dooropening(-29, -15)], 0.8, "plasterIn")                         # living | office
	_wall("x", -2.0, 8.0, 36.0, [_dooropening(13, 27)], 0.8, "plasterIn")                            # dining | kitchen

func _roof_box(key: String, w: float, h: float, d: float, x: float, y: float, z: float) -> void:
	var m := BoxMesh.new()
	m.size = Vector3(w, h, d) * UNIT
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mats[key]
	mi.position = Vector3(x, y, z) * UNIT
	roof.add_child(mi)

func _roof_parts() -> void:
	roof = Node3D.new()
	add_child(roof)
	var top := F + WH
	_roof_box("roofdark", 80.0, 0.9, 52.0, 0.0, top + 0.45, 0.0)
	_roof_box("fascia", 80.4, 1.1, 0.8, 0.0, top + 1.1, -26.0)
	_roof_box("fascia", 80.4, 1.1, 0.8, 0.0, top + 1.1, 26.0)
	_roof_box("fascia", 0.8, 1.1, 52.4, -40.0, top + 1.1, 0.0)
	_roof_box("fascia", 0.8, 1.1, 52.4, 40.0, top + 1.1, 0.0)
	_roof_box("soffit", 80.0, 0.2, 52.0, 0.0, top - 0.05, 0.0)
	# porch canopy + columns stay visible
	_bc("fascia", 46.0, 0.7, 14.0, 0.0, F + 12.1, 29.0)
	_bc("soffit", 46.0, 0.15, 14.0, 0.0, F + 11.7, 29.0)
	for x in [-21.0, -10.0, 11.0, 21.0]:
		_cc("white", 0.45, 0.5, 11.6, x, F + 5.8, 34.3)
		_vcol(x - 1.0, x + 1.0, 33.3, 35.3, 12.0)
	# chimney
	_bc("stone", 4.0, WH + 0.3, 8.0, -33.3, F + 8.2 + (WH + 0.3) / 2.0, -10.0)
	_bc("chim", 5.0, 0.8, 8.8, -33.3, F + WH + 8.6, -10.0)

# ---------------------------------------------------------------- rooms

func _living() -> void:
	_rug("#c9b8a0", "#8a3b2b", 18, 15, -22, -10)
	# fireplace: stone surround with an open niche, chimney breast above
	_bc("stone", 3.8, 5.2, 2.6, -32.9, F + 2.6, -13.9)
	_bc("stone", 3.8, 5.2, 2.6, -32.9, F + 2.6, -6.1)
	_bc("stone", 3.8, 3.0, 10.4, -32.9, F + 6.7, -10.0)
	_bc("black", 0.2, 5.2, 5.2, -34.6, F + 2.6, -10.0)
	_bc("black", 3.6, 0.3, 5.2, -32.9, F + 0.15, -10.0)
	_bc("black", 1.6, 0.25, 11.0, -30.4, F + 0.12, -10.0)
	_bc("woodLight", 1.2, 0.35, 11.6, -30.6, F + 8.4, -10.0)
	_vcol(-34.8, -31.0, -15.2, -4.8, WH)
	for i in 4:
		_flame(-33.3, F + 2.7, -10.0 + (i - 1.5) * 1.1, 3.0, 4.0, Color("#ff9a3a"), i * 1.7)
	_sofa(-18.6, -10.0, -PI / 2.0, 12.0, 3)
	_sofa(-26.0, -17.8, 0.0, 5.0, 1)
	_sofa(-26.0, -2.2, PI, 5.0, 1)
	_table(-25.5, -10.0, 4.5, 8.0, 1.7, "woodLight")
	_cupat(-25.5, F + 2.0, -12.0)
	_cupat(-25.0, F + 2.0, -8.0)
	# grand piano
	_bc("piano", 5.2, 0.4, 7.2, -10.0, F + 3.4, -16.5)
	_bc("piano", 5.0, 0.5, 6.8, -10.0, F + 2.9, -16.5)
	for ab in [[-1.9, -2.9], [1.9, -2.9], [0.0, 2.9]]:
		_cc("piano", 0.3, 0.25, 3.0, -10.0 + ab[0], F + 1.5, -16.5 + ab[1], 8)
	_boxb("piano", 5.0, 0.18, 6.6, Vector3(-10.2, F + 4.6, -16.5), Basis(Vector3.BACK, 0.55))
	_bc("white", 1.1, 0.25, 6.0, -12.9, F + 3.35, -16.5)
	_vcol(-13.5, -7.4, -20.1, -12.9, F + 4.2)
	_cc("woodDark", 1.2, 1.2, 0.35, -15.2, F + 1.9, -16.5, 14)
	_cc("woodDark", 0.15, 0.15, 1.8, -15.2, F + 0.9, -16.5, 6)
	_plant(-34.0, -2.2, 1.3)
	_plant(-34.0, -19.5, 1.2)
	_lamp(-16.6, -3.0, 5.5)
	_frame(1, 7, 5, -6.55, 8.8, -17.5, -PI / 2.0)
	_frame(2, 5, 4, -10.5, 8.8, 1.45, PI)

func _office() -> void:
	_rug("#6b7c93", "#d8c18b", 12, 9, -17, 10)
	_bc("books", 2.4, 10.5, 15.0, -34.0, F + 5.25, 13.5)
	_bc("woodDark", 2.6, 0.3, 15.2, -34.0, F + 10.7, 13.5)
	_vcol(-35.2, -32.8, 5.8, 21.2, WH)
	_bc("books", 8.0, 9.0, 1.6, -10.5, F + 4.5, 3.1)
	_vcol(-14.5, -6.5, 2.4, 3.9, WH)
	_table(-21.0, 17.8, 11.0, 4.2, 3.2, "wood")
	_bc("black", 2.6, 1.7, 0.2, -21.0, F + 4.9, 18.4)
	_bc("black", 2.2, 0.15, 1.2, -21.0, F + 3.45, 17.2)
	_chair(-21.0, 13.6, 0.0)
	_table(-12.0, 8.2, 5.0, 5.0, 2.4, "woodLight", true)
	_chair(-15.8, 8.2, PI / 2.0)
	_chair(-8.2, 8.2, -PI / 2.0)
	_plant(-34.0, 4.2, 1.1)
	_lamp(-8.0, 20.0, 6.0)
	_frame(3, 5, 4, -32.5, 8.8, 2.55, 0.0)
	_frame(2, 6, 4.4, 2.0, 8.8, 20.6, PI)

func _hall() -> void:
	_rug("#3b4a63", "#e0c98e", 7, 30, 1, 0)
	_bc("woodDark", 9.0, 0.3, 2.2, 1.0, F + 3.2, -20.1)
	_bc("woodDark", 0.4, 3.2, 2.0, -3.0, F + 1.6, -20.1)
	_bc("woodDark", 0.4, 3.2, 2.0, 5.0, F + 1.6, -20.1)
	_vcol(-3.6, 5.6, -21.0, -19.0, F + 3.5)
	_cupat(-1.0, F + 3.35, -20.1)
	_frame(0, 8, 5.4, 1, 8.5, -20.6, 0.0)
	for p in [[-4.6, -17.5, 1.2], [6.6, -17.5, 1.2], [-4.6, 18.0, 1.1], [6.6, 18.0, 1.1]]:
		_plant(p[0], p[1], p[2])
	_bc("leather", 7.4, 0.9, 2.6, 1.0, F + 1.3, -4.0)
	_bc("woodDark", 7.4, 0.25, 0.25, 1.0, F + 0.6, -2.8)
	_fcol(1.0, -4.0, 7.4, 2.6, 0.0, F + 1.8)
	for a in [-1.8, 1.8]:
		_seat(1.0 + a, -4.0, 0.0, F + 2.15, "bench")
	_sph("lamp", 1.6, 1.0, F + 10.8, 0.0)
	_cc("black", 0.08, 0.08, 2.6, 1.0, F + 12.2, 0.0, 6)

func _dining() -> void:
	_rug("#d9cdb4", "#7a5a3a", 22, 14, 22, -12)
	_table(22.0, -12.0, 16.0, 7.0, 3.1, "woodLight")
	for x in [14.5, 18.5, 22.5, 26.5]:
		_chair(x, -17.4, 0.0)
		_chair(x + 1.0, -6.6, PI)
	_chair(11.6, -12.0, PI / 2.0)
	_chair(32.4, -12.0, -PI / 2.0)
	_cc("white", 0.4, 0.5, 1.3, 22.0, F + 3.95, -12.0)
	_sph("pink", 0.9, 22.0, F + 5.1, -12.0, 0.9)
	_sph("gold", 0.7, 23.0, F + 4.9, -11.6, 0.9)
	_cc("white", 0.2, 0.2, 1.2, 18.0, F + 3.9, -12.0, 8)
	_cc("white", 0.2, 0.2, 1.2, 26.0, F + 3.9, -12.0, 8)
	_frame(1, 8, 5.6, 22, 8.5, -20.6, 0.0)
	_cc("lamp", 3.5, 3.5, 0.5, 22.0, F + 11.0, -12.0, 16)
	_plant(34.0, -4.0, 1.2)
	_plant(34.0, -20.0, 1.2)
	_bc("woodDark", 5.0, 3.6, 2.2, 31.8, F + 1.8, -20.2)
	_vcol(29.3, 34.3, -21.3, -19.0, F + 3.8)
	_bc("steel", 1.0, 1.4, 1.0, 30.6, F + 4.3, -20.2)
	_cupat(32.4, F + 3.7, -20.2)
	_cupat(33.4, F + 3.7, -20.2)

func _kitchen() -> void:
	_bc("marble", 15.0, 0.35, 5.0, 24.0, F + 4.1, 11.0)
	_bc("woodDark", 14.4, 3.9, 4.4, 24.0, F + 1.95, 11.0)
	_vcol(16.5, 31.5, 8.5, 13.5, F + 4.3)
	for x in [19.0, 22.3, 25.6, 28.9]:
		_stool(x, 6.6)
		_cupat(x, F + 4.28, 9.4)
	_bc("woodDark", 3.4, 3.8, 22.0, 33.3, F + 1.9, 10.0)
	_bc("marble", 3.6, 0.3, 22.2, 33.3, F + 3.95, 10.0)
	_vcol(31.5, 35.2, -1.0, 21.2, F + 4.2)
	_bc("steel", 3.2, 10.0, 3.6, 33.4, F + 5.0, 0.2)
	_vcol(31.6, 35.2, -1.6, 2.2, WH)
	_bc("black", 2.2, 1.3, 2.8, 33.2, F + 4.8, 8.0)
	_bc("steel", 1.4, 0.8, 0.8, 33.4, F + 5.9, 8.0)
	_bc("black", 3.0, 0.2, 4.0, 33.2, F + 4.2, 15.0)
	_bc("steel", 3.2, 1.6, 4.4, 33.3, F + 11.5, 15.0)
	_bc("woodDark", 12.0, 3.8, 3.4, 15.0, F + 1.9, 19.6)
	_bc("marble", 12.2, 0.3, 3.6, 15.0, F + 3.95, 19.6)
	_vcol(8.9, 21.1, 17.8, 21.2, F + 4.2)
	_cupat(31.4, F + 4.1, 11.5)
	_cupat(31.4, F + 4.1, 12.6)
	_cupat(14.0, F + 4.1, 19.0)
	_bc("fridge", 4.5, 3.2, 0.4, 11.0, F + 7.5, 20.7)
	_cc("lamp", 2.5, 2.5, 0.4, 24.0, F + 11.0, 8.0, 14)
	_plant(10.0, 1.0, 1.1)

func _terrace() -> void:
	var x := -12.0
	var z := 28.0
	_cc("woodLight", 3.25, 3.25, 0.3, x, TD + 2.9, z, 20)
	_cc("woodDark", 0.35, 0.5, 2.9, x, TD + 1.45, z, 8)
	_vcol(x - 3.25, x + 3.25, z - 3.25, z + 3.25, TD + 3.2)
	for ab in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
		var sx: float = x + ab[0] * 4.2
		var sz: float = z + ab[1] * 4.2
		_cc("woodDark", 1.1, 1.1, 0.3, sx, TD + 1.6, sz, 10)
		_cc("woodDark", 0.15, 0.15, 1.6, sx, TD + 0.8, sz, 6)
		_vcol(sx - 1.1, sx + 1.1, sz - 1.1, sz + 1.1, TD + 2.2)
		_seat(sx, sz, atan2(x - sx, z - sz), TD + 2.0, "stool")
	_cc("white", 0.12, 0.12, 8.0, x, TD + 4.0, z, 6)
	_cc("pink", 0.1, 6.0, 1.4, x, TD + 8.4, z, 12)
	var sx2 := 13.0
	for o in [-3.4, 3.4]:
		_bc("white", 3.0, 0.7, 7.0, sx2 + o, TD + 1.2, z)
		_bc("white", 3.0, 1.7, 1.0, sx2 + o, TD + 2.1, z - 3.2)
		_vcol(sx2 + o - 1.5, sx2 + o + 1.5, z - 3.5, z + 3.5, TD + 1.7)
		_seat(sx2 + o, z - 1.2, 0.0, TD + 1.8, "sofa")
	_plant(-22.0, 28.0, 1.4)
	_plant(22.0, 28.0, 1.4)
	var px := -22.0
	while px <= 22.0:
		if absf(px - 1.0) >= 6.5:
			_cc("black", 0.08, 0.08, 2.4, px, TD + 1.2, 34.7, 5)
		px += 2.75
	_bc("black", 15.5, 0.1, 0.1, -14.8, TD + 2.5, 34.7)
	_bc("black", 15.0, 0.1, 0.1, 16.3, TD + 2.5, 34.7)
	_solid(-22.6, -7.4, 34.2, 35.2, 0.0, 4.0)
	_solid(8.4, 23.2, 34.2, 35.2, 0.0, 4.0)

# ---------------------------------------------------------------- garden

func _garden() -> void:
	var spots := [Vector2(-60, -10), Vector2(-62, 30), Vector2(60, -12), Vector2(62, 28), Vector2(-45, 62), Vector2(48, 64),
		Vector2(-20, -50), Vector2(25, -52), Vector2(0, -60), Vector2(-78, 8), Vector2(78, 4), Vector2(-30, 80), Vector2(35, 82)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for p in spots:
		var s := 0.9 + rng.randf() * 0.6
		_cc("trunk", 0.7 * s, 1.0 * s, 8.0 * s, p.x, 4.0 * s, p.y, 7)
		_sph("leaf", 5.0 * s, p.x, 11.0 * s, p.y, 0.9)
		_sph("leaf", 3.4 * s, p.x + 2.2 * s, 13.0 * s, p.y + 0.8 * s, 0.9)
		_vcol(p.x - 1.0 * s, p.x + 1.0 * s, p.y - 1.0 * s, p.y + 1.0 * s, 20.0)

func _blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var a := i * 1.26
		var x := cos(a) * 0.06
		var z := sin(a) * 0.06
		var w := 0.025
		for v in [Vector3(x - w, 0, z), Vector3(x + w, 0, z), Vector3(x * 2.6, 0.3 + (i % 3) * 0.08, z * 2.6)]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	return st.commit()

func _plants() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var tufts := 700 if Graphics.is_low() else 1800
	var grass := MultiMesh.new()
	grass.transform_format = MultiMesh.TRANSFORM_3D
	grass.mesh = _blade_mesh()
	grass.instance_count = tufts
	for i in tufts:
		var p := Vector2.ZERO
		for k in 20:
			p = Vector2(rng.randf_range(-92, 92), rng.randf_range(-88, 98))
			if not (absf(p.x) < 42.0 and p.y > -26.0 and p.y < 38.0) and not (absf(p.x - 1.0) < 3.5 and p.y > 36.0):
				break
		var s := 0.7 + rng.randf() * 0.8
		grass.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x, 0, p.y) * UNIT))
	var node := MultiMeshInstance3D.new()
	node.multimesh = grass
	var m := _plain(Color("#6fa032"))
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = m
	add_child(node)
