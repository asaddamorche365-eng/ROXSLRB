extends "res://scripts/map_kit.gd"
# Step 7.3 - Skate Plaza (web/plaza_villa.js buildPlaza): half-pipe (west), fun box with kickers and
# a grind rail (middle), mini ramp + stair set (east), lookout tower (south-east), street section with
# ledges, rail and a bank (south-west), fence with an entrance arch, lamps, benches, bins, board rack.
# Web units * UNIT = metres, origin = plaza centre, y = 0 ground. Ramps are real curves: visual mesh
# plus one convex collision piece per segment, so the player walks up them (floor angle raised).
# Not done (later): skateboards, sitting on benches, plaza lights at night.

const Graphics := preload("res://scripts/graphics.gd")
const S := 0.1                  # painted slab top (web: 0.15)
const SPAWN := Vector3(0.0, 0.3, 48.0) * UNIT   # on the path in front of the gate, looking at the plaza
const RAMP_SEGMENTS := 10

var world_player: CharacterBody3D

func _ready() -> void:
	_kit_ready()
	_materials()
	_ground()
	_floor()
	_halfpipe()
	_funbox()
	_miniramp()
	_stair_set()
	_lookout()
	_street()
	_fence()
	_gate()
	_lamps()
	_props()
	_trees()
	_flush()
	_plants()

func _process(delta: float) -> void:
	_kit_process(delta)
	if world_player == null:
		world_player = get_parent().get("player") as CharacterBody3D
		if world_player != null:
			world_player.floor_max_angle = deg_to_rad(56.0)   # the half-pipe ends are about 47 degrees

# ---------------------------------------------------------------- materials

func _materials() -> void:
	var named := {"concrete": "#c4cad2", "deck": "#aab3bd", "teal": "#14b8a6", "orange": "#f97316", "pink": "#ec4899",
		"yellow": "#facc15", "dark": "#1f2937", "wood": "#b4783c", "bin": "#15803d", "trunk": "#6b4428", "leaf": "#4f8f2e"}
	for k in named:
		mats[k] = _plain(Color(named[k]))
	var ramp := _plain(Color("#8f9aa8"))
	ramp.cull_mode = BaseMaterial3D.CULL_DISABLED   # ramp meshes are built by hand, show both sides
	mats["ramp"] = ramp
	var coping := _plain(Color("#e5e9ef"))
	coping.metallic = 0.7
	coping.roughness = 0.3
	mats["coping"] = coping
	var steel := _plain(Color("#6b7787"))
	steel.metallic = 0.6
	steel.roughness = 0.4
	mats["steel"] = steel
	mats["lamp"] = _plain(Color("#fef9c3"), true)
	mats["grass"] = _tex_mat(_grass_tex(), 7.0)

# Floor texture of the slab: concrete with joints, teal + orange ring, white stripes, yellow bars.
func _floor_tex() -> ImageTexture:
	var w := 384
	var h := 270
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGB8)
	var base := Color("#b9c0c9")
	var joint := Color("#7f8896")
	var teal := Color("#14b8a6")
	var orange := Color("#f97316")
	for y in h:
		for x in w:
			var c := base.darkened(rng.randf() * 0.1)
			if x % 40 == 0 or y % 40 == 0:
				c = joint
			var dx := (float(x) / w - 0.5) / 0.117
			var dy := (float(y) / h - 0.58) / 0.125
			var d := sqrt(dx * dx + dy * dy)
			if absf(d - 1.0) < 0.067:
				c = teal
			elif absf(d - 1.27) < 0.035:
				c = orange
			img.set_pixel(x, y, c)
	for i in 7:   # white stripes
		img.fill_rect(Rect2i(int(w * 0.1 + i * 13.5), int(h * 0.84), 8, int(h * 0.125)), Color(0.93, 0.95, 0.97))
	img.fill_rect(Rect2i(int(w * 0.7), int(h * 0.08), 56, 6), Color("#facc15"))
	img.fill_rect(Rect2i(int(w * 0.7), int(h * 0.08) + 11, 56, 6), Color("#facc15"))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# ---------------------------------------------------------------- short helpers (web style)

func _bc(key: String, w: float, h: float, d: float, x: float, y: float, z: float, ry := 0.0) -> void:
	_boxb(key, w, h, d, Vector3(x, y, z), Basis(Vector3.UP, ry))

func _cc(key: String, r_top: float, r_bottom: float, h: float, x: float, y: float, z: float, seg := 10) -> void:
	_cyl(key, r_top, r_bottom, h, x, y - h / 2.0, z, seg)

func _sph(key: String, r: float, x: float, y: float, z: float, ysq := 1.0) -> void:
	var m := SphereMesh.new()
	m.radius = r * UNIT
	m.height = 2.0 * r * ysq * UNIT
	m.radial_segments = 10
	m.rings = 5
	_st(key).append_from(m, 0, Transform3D(Basis.IDENTITY, Vector3(x, y, z) * UNIT))

# Cylinder between two points (rails, coping).
func _rod(key: String, a: Vector3, b: Vector3, r: float, segments := 8) -> void:
	var m := CylinderMesh.new()
	m.top_radius = r * UNIT
	m.bottom_radius = r * UNIT
	m.height = a.distance_to(b) * UNIT
	m.radial_segments = segments
	m.rings = 1
	var dir := (b - a).normalized()
	_st(key).append_from(m, 0, Transform3D(Basis(Quaternion(Vector3.UP, dir)), (a + b) / 2.0 * UNIT))

func _tri(key: String, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	var st := _st(key)
	for p in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(p * UNIT)

func _quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	_tri(key, a, b, c, n)
	_tri(key, a, c, d, n)

func _hull(points: PackedVector3Array) -> void:
	var shape := ConvexPolygonShape3D.new()
	var scaled := PackedVector3Array()
	for p in points:
		scaled.append(p * UNIT)
	shape.points = scaled
	var cs := CollisionShape3D.new()
	cs.shape = shape
	solids.add_child(cs)

func _deck(x0: float, x1: float, z0: float, z1: float, h: float, key := "deck") -> void:
	_box(key, x1 - x0, h, z1 - z0, (x0 + x1) / 2.0, 0.0, (z0 + z1) / 2.0)
	_solid(x0, x1, z0, z1, 0.0, h)

# Flat paint on top of something (visual only).
func _patch(key: String, w: float, d: float, x: float, top: float, z: float) -> void:
	_box(key, w, 0.04, d, x, top - 0.01, z)

func _ledge(x0: float, x1: float, z0: float, z1: float, h: float, stripe: String) -> void:
	_box("concrete", x1 - x0, h, z1 - z0, (x0 + x1) / 2.0, 0.0, (z0 + z1) / 2.0)
	_patch(stripe, x1 - x0 + 0.04, z1 - z0 + 0.04, (x0 + x1) / 2.0, h, (z0 + z1) / 2.0)
	_solid(x0, x1, z0, z1, 0.0, h)

func _rail(x0: float, z0: float, x1: float, z1: float, h: float) -> void:
	_rod("steel", Vector3(x0, h, z0), Vector3(x1, h, z1), 0.13)
	var posts := maxi(2, roundi(Vector2(x1 - x0, z1 - z0).length() / 4.0))
	for i in posts + 1:
		var u := float(i) / posts
		_cyl("steel", 0.1, 0.1, h, lerpf(x0, x1, u), 0.0, lerpf(z0, z1, u), 6)

# Curved ramp: rises from the slab at (sx,sz) along (dx,dz) over `length`, `wid` wide (centred on the
# start line), height h at the lip, profile h * (u/length)^pw. Coping tube along the lip.
func _ramp(sx: float, sz: float, dx: float, dz: float, length: float, wid: float, h: float, pw: float) -> void:
	var n := RAMP_SEGMENTS
	var hw := wid / 2.0
	var side := Vector2(-dz, dx)
	var hs: Array = []
	for i in n + 1:
		hs.append(S + (h - S) * pow(float(i) / n, pw))
	var pt := func(u: float, w: float, y: float) -> Vector3:
		return Vector3(sx + dx * u + side.x * w, y, sz + dz * u + side.y * w)
	var along := Vector3(dx, 0.0, dz)
	var sidev := Vector3(side.x, 0.0, side.y)
	for i in n:
		var u0 := length * i / n
		var u1 := length * (i + 1) / n
		var h0: float = hs[i]
		var h1: float = hs[i + 1]
		var nrm := Vector3(-(h1 - h0) * dx, u1 - u0, -(h1 - h0) * dz).normalized()
		_quad("ramp", pt.call(u0, -hw, h0), pt.call(u1, -hw, h1), pt.call(u1, hw, h1), pt.call(u0, hw, h0), nrm)
		for sgn in [-1.0, 1.0]:
			_quad("ramp", pt.call(u0, sgn * hw, S), pt.call(u1, sgn * hw, S), pt.call(u1, sgn * hw, h1), pt.call(u0, sgn * hw, h0), sidev * sgn)
		var pts := PackedVector3Array()
		for sgn in [-1.0, 1.0]:
			pts.append(pt.call(u0, sgn * hw, -0.5))
			pts.append(pt.call(u0, sgn * hw, h0))
			pts.append(pt.call(u1, sgn * hw, -0.5))
			pts.append(pt.call(u1, sgn * hw, h1))
		_hull(pts)
	_quad("ramp", pt.call(length, -hw, S), pt.call(length, hw, S), pt.call(length, hw, h), pt.call(length, -hw, h), along)
	_rod("coping", pt.call(length, -hw, h + 0.04), pt.call(length, hw, h + 0.04), 0.22, 10)

# Stair set: first step (highest) at the start, going down along (dx,dz). Visible steps, wedge collision.
func _stairs(sx: float, sz: float, dx: float, dz: float, n: int, rise: float, run: float, wid: float) -> void:
	for i in n:
		var a := i * run
		var b := (i + 1) * run
		var top := (n - i) * rise
		var cx := sx + dx * (a + b) / 2.0
		var cz := sz + dz * (a + b) / 2.0
		var w := run if dx != 0.0 else wid
		var d := wid if dx != 0.0 else run
		_box("concrete", w, top, d, cx, 0.0, cz)
	var pts := PackedVector3Array()
	for c in [-wid / 2.0, wid / 2.0]:
		for e in [[0.0, -0.5], [0.0, n * rise + rise * 0.25], [n * run, -0.5], [n * run, rise * 0.25]]:
			pts.append(Vector3(sx + dx * e[0] - dz * c, e[1], sz + dz * e[0] + dx * c))
	_hull(pts)

# ---------------------------------------------------------------- ground and floor

func _ground() -> void:
	_box("grass", 150.0, 1.0, 130.0, 0.0, -1.0, 5.0)
	_solid(-75.0, 75.0, -60.0, 70.0, -1.0, 0.0)
	# invisible fence round the grass
	_solid(-76.0, -75.0, -60.0, 70.0, 0.0, 40.0)
	_solid(75.0, 76.0, -60.0, 70.0, 0.0, 40.0)
	_solid(-76.0, 76.0, -61.0, -60.0, 0.0, 40.0)
	_solid(-76.0, 76.0, 70.0, 71.0, 0.0, 40.0)
	# path from the gate
	_box("concrete", 12.0, 0.12, 31.0, 0.0, 0.0, 43.5)
	_solid(-6.0, 6.0, 28.0, 59.0, 0.0, 0.12)

func _floor() -> void:
	_box("concrete", 76.0, S, 54.0, 0.0, 0.0, 0.0)
	_solid(-38.0, 38.0, -27.0, 27.0, -1.0, S)
	var q := QuadMesh.new()
	q.size = Vector2(76.0, 54.0) * UNIT
	var m := StandardMaterial3D.new()
	m.albedo_texture = _floor_tex()
	m.roughness = 0.9
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	mi.position = Vector3(0.0, S + 0.03, 0.0) * UNIT
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ---------------------------------------------------------------- features

func _halfpipe() -> void:
	_ramp(-23.0, -17.0, 0.0, -1.0, 7.0, 26.0, 4.4, 1.7)
	_ramp(-23.0, -9.0, 0.0, 1.0, 7.0, 26.0, 4.4, 1.7)
	_deck(-36.0, -10.0, -27.0, -24.0, 4.4)
	_deck(-36.0, -10.0, -2.0, 1.0, 4.4)
	_bc("teal", 26.0, 0.5, 0.3, -23.0, 4.7, -27.1)    # back guards
	_bc("teal", 26.0, 0.5, 0.3, -23.0, 4.7, 1.1)
	_solid(-36.0, -10.0, -27.3, -26.9, 4.4, 5.0)
	_solid(-36.0, -10.0, 0.9, 1.3, 4.4, 5.0)
	_patch("orange", 26.0, 8.0, -23.0, S, -13.0)       # bowl floor paint

func _funbox() -> void:
	_deck(0.0, 12.0, -20.0, -12.0, 1.8)
	_ramp(-6.0, -16.0, 1.0, 0.0, 6.0, 8.0, 1.8, 1.4)
	_ramp(18.0, -16.0, -1.0, 0.0, 6.0, 8.0, 1.8, 1.4)
	_rail(1.5, -16.0, 10.5, -16.0, 3.0)
	_patch("pink", 12.0, 8.0, 6.0, 1.8, -16.0)

func _miniramp() -> void:
	_ramp(26.0, -14.0, 0.0, -1.0, 5.0, 11.0, 2.4, 1.6)
	_ramp(26.0, -6.0, 0.0, 1.0, 5.0, 11.0, 2.4, 1.6)
	_deck(20.5, 31.5, -21.0, -19.0, 2.4)
	_deck(20.5, 31.5, -1.0, 1.0, 2.4)

func _stair_set() -> void:
	_deck(26.0, 38.0, 8.0, 16.0, 3.0)
	_stairs(26.0, 12.0, -1.0, 0.0, 6, 0.5, 1.1, 5.0)
	_rail(19.5, 9.5, 26.0, 9.5, 3.6)
	_rail(19.5, 14.5, 26.0, 14.5, 3.6)
	_patch("yellow", 12.0, 8.0, 32.0, 3.0, 12.0)

func _lookout() -> void:
	_deck(22.0, 36.0, 18.0, 26.0, 4.8)
	_stairs(22.0, 22.5, -1.0, 0.0, 9, 4.8 / 9.0, 0.9, 5.0)
	for p in [[22.4, 18.4], [35.6, 18.4], [22.4, 25.6], [35.6, 25.6]]:
		_bc("dark", 0.5, 5.0, 0.5, p[0], 4.8 + 2.5, p[1])
		_solid(p[0] - 0.25, p[0] + 0.25, p[1] - 0.25, p[1] + 0.25, 4.8, 9.8)
	_bc("teal", 15.5, 0.5, 9.5, 29.0, 4.8 + 5.2, 22.0)
	_rail(22.0, 18.0, 36.0, 18.0, 5.8)
	_rail(22.0, 26.0, 36.0, 26.0, 5.8)
	_rail(36.0, 18.0, 36.0, 26.0, 5.8)
	_bc("pink", 15.5, 0.25, 0.3, 29.0, 4.8 + 4.9, 17.2)
	_bc("pink", 15.5, 0.25, 0.3, 29.0, 4.8 + 4.9, 26.8)

func _street() -> void:
	_ledge(-35.0, -19.0, 7.0, 9.0, 1.0, "orange")
	_ledge(-35.0, -25.0, 12.0, 14.0, 1.6, "teal")
	_rail(-35.0, 18.0, -17.0, 18.0, 1.5)
	_ramp(-12.0, 8.0, 0.0, 1.0, 7.0, 10.0, 1.9, 1.3)
	_deck(-17.0, -7.0, 15.0, 20.0, 1.9)
	_patch("yellow", 10.0, 5.0, -12.0, 1.9, 17.5)
	_ledge(-5.0, 11.0, 9.0, 10.5, 0.7, "pink")

# ---------------------------------------------------------------- fence, gate, lamps, props

func _fence_line(x0: float, z0: float, x1: float, z1: float, glass: Material) -> void:
	var length := Vector2(x1 - x0, z1 - z0).length()
	var n := roundi(length / 5.0)
	for i in n + 1:
		var u := float(i) / n
		_cyl("dark", 0.14, 0.14, 4.4, lerpf(x0, x1, u), 0.0, lerpf(z0, z1, u), 6)
	_rod("steel", Vector3(x0, 4.3, z0), Vector3(x1, 4.3, z1), 0.09, 6)
	var q := QuadMesh.new()
	q.size = Vector2(length, 3.6) * UNIT
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = glass
	mi.position = Vector3((x0 + x1) / 2.0, 2.2, (z0 + z1) / 2.0) * UNIT
	mi.rotation.y = atan2(-(z1 - z0), x1 - x0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _fence() -> void:
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.albedo_color = Color(0.61, 0.64, 0.69, 0.22)
	_fence_line(-38.0, -27.0, 38.0, -27.0, glass)
	_fence_line(-38.0, -27.0, -38.0, 27.0, glass)
	_fence_line(38.0, -27.0, 38.0, 27.0, glass)
	_fence_line(-38.0, 27.0, -6.0, 27.0, glass)
	_fence_line(6.0, 27.0, 38.0, 27.0, glass)
	# collision (the fence is 8 units high for the collider, a jump only reaches about 3)
	_solid(-38.4, 38.4, -27.4, -26.6, 0.0, 8.0)
	_solid(-38.4, -37.6, -27.0, 27.0, 0.0, 8.0)
	_solid(37.6, 38.4, -27.0, 27.0, 0.0, 8.0)
	_solid(-38.4, -6.0, 26.6, 27.4, 0.0, 8.0)
	_solid(6.0, 38.4, 26.6, 27.4, 0.0, 8.0)

func _gate() -> void:
	for x in [-6.2, 6.2]:
		_bc("dark", 0.8, 7.5, 0.8, x, 3.75, 27.0)
		_solid(x - 0.4, x + 0.4, 26.6, 27.4, 0.0, 8.0)
	_bc("dark", 13.6, 0.8, 0.8, 0.0, 7.6, 27.0)
	_bc("dark", 12.0, 3.0, 0.3, 0.0, 9.4, 27.0)
	for x in [-5.0, 5.0]:
		_bc("dark", 0.5, 2.6, 0.5, x, 8.2, 27.0)
	for side in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = "ROXSLOB SKATE PLAZA"
		l.font_size = 96
		l.pixel_size = 0.0027
		l.outline_size = 10
		l.modulate = Color("#facc15")
		l.outline_modulate = Color("#0f172a")
		l.double_sided = false
		l.position = Vector3(0.0, 9.4, 27.2 if side > 0.0 else 26.8) * UNIT
		l.rotation.y = 0.0 if side > 0.0 else PI
		add_child(l)

func _lamps() -> void:
	for p in [[-36.0, -25.0], [36.0, -25.0], [-36.0, 25.0], [36.0, 3.0], [0.0, -25.0], [-14.0, 25.0]]:
		_cc("dark", 0.18, 0.28, 11.0, p[0], 5.5, p[1], 8)
		_bc("dark", 2.2, 0.35, 0.8, p[0], 11.1, p[1])
		_bc("lamp", 2.0, 0.25, 0.65, p[0], 10.85, p[1])
		_solid(p[0] - 0.35, p[0] + 0.35, p[1] - 0.35, p[1] + 0.35, 0.0, 11.0)

func _bench(lx: float, lz: float, ry: float) -> void:
	var s := 1.7
	var c := cos(ry)
	var sn := sin(ry)
	var place := func(w: float, h: float, d: float, x: float, y: float, z: float, key: String) -> void:
		_bc(key, w * s, h * s, d * s, lx + (x * c + z * sn) * s, y * s, lz + (-x * sn + z * c) * s, ry)
	place.call(2.8, 0.22, 0.9, 0.0, 0.9, 0.0, "wood")
	place.call(2.8, 0.8, 0.18, 0.0, 1.4, -0.4, "wood")
	for px in [-1.2, 1.2]:
		place.call(0.2, 0.9, 0.8, px, 0.45, 0.0, "dark")
	_solid(lx - 2.5, lx + 2.5, lz - 1.0, lz + 1.0, 0.0, 2.0)
	for x in [-1.0, 1.0]:   # 9.5 two seats
		_seat(lx + x * c * s, lz - x * sn * s, ry, 1.97, "bench")

func _props() -> void:
	for b in [[-24.0, 24.2, PI], [-17.0, 24.2, PI], [14.0, 24.2, PI], [-2.0, -24.5, 0.0]]:
		_bench(b[0], b[1], b[2])
	for p in [[-30.0, 21.0], [33.0, 0.0], [8.0, -23.0]]:
		_cc("bin", 0.8, 0.7, 2.2, p[0], 1.1, p[1], 10)
		_cc("dark", 0.85, 0.85, 0.2, p[0], 2.3, p[1], 10)
		_solid(p[0] - 0.85, p[0] + 0.85, p[1] - 0.85, p[1] + 0.85, 0.0, 2.4)
	# board rack (west of the gate so the way in stays open)
	var rx := -31.5
	_bc("dark", 9.0, 0.35, 1.4, rx, 0.18, 23.3)
	_bc("dark", 9.0, 0.35, 0.25, rx, 1.5, 24.1)
	for dx in [-4.2, 4.2]:
		_bc("dark", 0.3, 1.8, 0.3, rx + dx, 0.9, 24.1)
	_solid(rx - 4.5, rx + 4.5, 22.6, 24.3, 0.0, 1.8)

func _trees() -> void:
	var spots := [Vector2(-58, -36), Vector2(-62, 6), Vector2(-56, 42), Vector2(56, -42), Vector2(63, 2), Vector2(58, 40),
		Vector2(-28, 62), Vector2(34, 63), Vector2(2, -52), Vector2(-46, -53), Vector2(48, -54), Vector2(-20, 48), Vector2(22, 50)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	for p in spots:
		var s := 0.9 + rng.randf() * 0.6
		_cc("trunk", 0.7 * s, 1.0 * s, 8.0 * s, p.x, 4.0 * s, p.y, 7)
		_sph("leaf", 5.0 * s, p.x, 11.0 * s, p.y, 0.9)
		_sph("leaf", 3.4 * s, p.x + 2.2 * s, 13.0 * s, p.y + 0.8 * s, 0.9)
		_solid(p.x - 1.0 * s, p.x + 1.0 * s, p.y - 1.0 * s, p.y + 1.0 * s, 0.0, 20.0)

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
	rng.seed = 61
	var tufts := 500 if Graphics.is_low() else 1300
	var grass := MultiMesh.new()
	grass.transform_format = MultiMesh.TRANSFORM_3D
	grass.mesh = _blade_mesh()
	grass.instance_count = tufts
	for i in tufts:
		var p := Vector2.ZERO
		for k in 20:
			p = Vector2(rng.randf_range(-73, 73), rng.randf_range(-58, 68))
			if not (absf(p.x) < 41.0 and absf(p.y) < 30.0) and not (absf(p.x) < 7.0 and p.y > 26.0 and p.y < 60.0):
				break
		var s := 0.7 + rng.randf() * 0.8
		grass.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x, 0, p.y) * UNIT))
	var node := MultiMeshInstance3D.new()
	node.multimesh = grass
	var m := _plain(Color("#6fa032"))
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = m
	add_child(node)
