extends Node3D
# Step 7.1 - Sky Castle map: floating island, curtain walls with a wall-walk, 6 towers, a hollow
# keep with a roof terrace, courtyard, road, trees, flowers, clouds. Walkable.
# Numbers are the web game's (web/sky_castle.js) in web units, relative to the island centre,
# y = 0 is the deck. Every helper takes web units and multiplies by UNIT (metres).
# Static pieces are merged per material (one mesh each) to keep draw calls low on phones.
# Stairs are drawn as steps but collide as a smooth ramp (CharacterBody3D cannot climb 0.17 m steps).

const Graphics := preload("res://scripts/graphics.gd")
const UNIT := 1.8 / 5.25
const ISL_R := 74.0             # island radius
const CW := 34.0                # half size of the wall square
const SPAWN := Vector3(0.0, 0.3, (ISL_R - 10.0) * UNIT)   # on the road, south of the gate, looking at the castle

var solids: StaticBody3D
var bk := {}                    # material key -> SurfaceTool
var mats := {}
var flames: Array = []
var flags: Array = []
var clouds: Array = []
var flame_mats := {}
var tree_mats := {}
var clock := 0.0
var tree_scene: PackedScene
var tree_info := {}

func _ready() -> void:
	solids = StaticBody3D.new()
	add_child(solids)
	_materials()
	_island()
	_clouds()
	_curtain_walls()
	_keep()
	_courtyard()
	_flush()
	_trees()
	_plants()

func _process(delta: float) -> void:
	clock += delta
	for f in flames:
		var n: Node3D = f["node"]
		var k := 1.0 + sin(clock * 11.0 + f["phase"]) * 0.12 + sin(clock * 17.0 + f["phase"] * 2.0) * 0.06
		n.scale = Vector3(1.0, k, 1.0)
	for f in flags:
		(f["node"] as Node3D).rotation.y = sin(clock * 2.2 + f["phase"]) * 0.35
	for c in clouds:
		var a: float = c["a"] + clock * c["speed"]
		(c["node"] as Node3D).position = Vector3(cos(a) * c["r"], c["y"], sin(a) * c["r"])

# ---------------------------------------------------------------- materials and textures

func _pattern(size: int, rows: int, cols: int, mortar: Color, hue: Vector2, sat: Vector2, val: Vector2, seed_value: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	img.fill(mortar)
	var rh := size / rows
	var bw := size / cols
	for r in rows:
		var off := (r % 2) * bw / 2
		for i in range(-1, cols + 1):
			var c := Color.from_hsv(rng.randf_range(hue.x, hue.y), rng.randf_range(sat.x, sat.y), rng.randf_range(val.x, val.y))
			img.fill_rect(Rect2i(i * bw + off + 1, r * rh + 1, bw - 2, rh - 2), c)
	for k in size * size / 30:
		var p := Vector2i(rng.randi() % size, rng.randi() % size)
		img.set_pixelv(p, img.get_pixelv(p).darkened(rng.randf() * 0.18))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _grass_tex() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var img := Image.create_empty(128, 128, false, Image.FORMAT_RGB8)
	img.fill(Color("#69a63e"))
	var tones := [Color("#5b9835"), Color("#7bbb4b"), Color("#4e8a2f"), Color("#8ac85a"), Color("#74b244")]
	for i in 1800:
		var x := rng.randi() % 128
		var y := rng.randi() % 128
		var c: Color = tones[rng.randi() % tones.size()]
		img.set_pixel(x, y, c)
		img.set_pixel(x, (y + 1) % 128, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _rock_tex() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
	for y in range(0, 64, 2):
		var c := Color.from_hsv((28.0 + rng.randf() * 10.0) / 360.0, 0.14 + rng.randf() * 0.1, 0.38 + rng.randf() * 0.2)
		img.fill_rect(Rect2i(0, y, 64, 2), c)
	for i in 500:
		var p := Vector2i(rng.randi() % 64, rng.randi() % 64)
		img.set_pixelv(p, img.get_pixelv(p).lightened(0.1) if i % 2 == 0 else img.get_pixelv(p).darkened(0.15))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _banner_tex() -> ImageTexture:
	var img := Image.create_empty(32, 64, false, Image.FORMAT_RGB8)
	var gold := Color("#e8b94c")
	img.fill(gold)
	img.fill_rect(Rect2i(2, 2, 28, 60), Color("#8f1d2c"))
	img.fill_rect(Rect2i(11, 14, 10, 10), gold)
	img.fill_rect(Rect2i(14, 24, 4, 20), gold)
	img.fill_rect(Rect2i(9, 32, 14, 4), gold)
	return ImageTexture.create_from_image(img)

func _glow_tex() -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t

func _tex_mat(tex: Texture2D, tile: float, tint := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tint
	m.roughness = 1.0
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / (tile * UNIT)
	return m

func _plain(color: Color, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func _materials() -> void:
	mats["stone"] = _tex_mat(_pattern(128, 8, 4, Color("#7d786d"), Vector2(34, 44) / 360.0, Vector2(0.08, 0.18), Vector2(0.55, 0.72), 7), 5.0)
	mats["roof"] = _tex_mat(_pattern(64, 8, 6, Color("#4d1d19"), Vector2(7, 13) / 360.0, Vector2(0.42, 0.54), Vector2(0.33, 0.45), 9), 6.0)
	mats["wood"] = _tex_mat(_pattern(60, 1, 6, Color("#2a1a0e"), Vector2(26, 32) / 360.0, Vector2(0.38, 0.5), Vector2(0.28, 0.4), 13), 3.0)
	mats["cobble"] = _tex_mat(_pattern(128, 8, 8, Color("#4a463f"), Vector2(30, 42) / 360.0, Vector2(0.05, 0.14), Vector2(0.48, 0.66), 3), 4.0)
	mats["dark"] = _plain(Color("#17130f"), true)
	mats["glow"] = _plain(Color("#ffd27a"), true)
	mats["carpet"] = _plain(Color("#9b1c2b"))
	mats["wax"] = _plain(Color("#f2ead2"))
	mats["water"] = _plain(Color("#2a5f86"), true)
	var gold := _plain(Color("#e0b040"))
	gold.emission_enabled = true
	gold.emission = Color("#55380a")
	mats["gold"] = gold
	var flag_mat := _plain(Color("#a31f34"))
	flag_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flag_mat.emission_enabled = true
	flag_mat.emission = Color("#330008")
	mats["flag"] = flag_mat
	var banner_mat := _tex_mat(_banner_tex(), 1.0)
	banner_mat.uv1_triplanar = false
	banner_mat.uv1_scale = Vector3.ONE
	banner_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats["banner"] = banner_mat

# ---------------------------------------------------------------- batching helpers

func _st(key: String) -> SurfaceTool:
	if not bk.has(key):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		bk[key] = s
	return bk[key]

# Box with its bottom at y0, centre x/z, turned ry round Y.
func _box(key: String, w: float, h: float, d: float, x: float, y0: float, z: float, ry := 0.0) -> void:
	_boxb(key, w, h, d, Vector3(x, y0 + h / 2.0, z), Basis(Vector3.UP, ry))

# Box by centre and basis (handrails are tilted).
func _boxb(key: String, w: float, h: float, d: float, centre: Vector3, basis: Basis) -> void:
	var m := BoxMesh.new()
	m.size = Vector3(w, h, d) * UNIT
	_st(key).append_from(m, 0, Transform3D(basis, centre * UNIT))

func _cyl(key: String, r_top: float, r_bottom: float, h: float, x: float, y0: float, z: float, segments := 10, ry := 0.0) -> void:
	var m := CylinderMesh.new()
	m.top_radius = r_top * UNIT
	m.bottom_radius = r_bottom * UNIT
	m.height = h * UNIT
	m.radial_segments = segments
	m.rings = 1
	m.cap_bottom = false
	_st(key).append_from(m, 0, Transform3D(Basis(Vector3.UP, ry), Vector3(x, y0 + h / 2.0, z) * UNIT))

func _pyramid(r: float, h: float, x: float, y0: float, z: float) -> void:
	_cyl("roof", 0.0, r, h, x, y0, z, 4, PI / 4.0)

func _solid(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(x1 - x0, y1 - y0, z1 - z0) * UNIT
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position = Vector3((x0 + x1) / 2.0, (y0 + y1) / 2.0, (z0 + z1) / 2.0) * UNIT
	solids.add_child(c)

func _flush() -> void:
	for key in bk:
		var mi := MeshInstance3D.new()
		mi.mesh = (bk[key] as SurfaceTool).commit()
		mi.material_override = mats[key]
		add_child(mi)
	bk.clear()

# ---------------------------------------------------------------- small props

func _flame_mat(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if flame_mats.has(key):
		return flame_mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = _glow_tex()
	m.albedo_color = color
	m.disable_receive_shadows = true
	flame_mats[key] = m
	return m

func _flame(x: float, y: float, z: float, w: float, h: float, color: Color, phase: float) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(w, h) * UNIT
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = _flame_mat(color)
	mi.position = Vector3(x, y, z) * UNIT
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	flames.append({"node": mi, "phase": phase})

func _torch(x: float, z: float, h := 2.3) -> void:
	_box("dark", 0.14, h, 0.14, x, 0.0, z)
	_box("dark", 0.5, 0.32, 0.5, x, h - 0.05, z)
	_flame(x, h + 0.7, z, 1.5, 1.9, Color("#ffa84a"), x * 1.7 + z)

func _flag(x: float, y: float, z: float) -> void:
	_box("dark", 0.1, 4.2, 0.1, x, y, z)
	var pivot := Node3D.new()
	pivot.position = Vector3(x, y + 3.2, z) * UNIT
	var q := QuadMesh.new()
	q.size = Vector2(3.2, 1.8) * UNIT
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mats["flag"]
	mi.position = Vector3(1.6, 0, 0) * UNIT
	pivot.add_child(mi)
	add_child(pivot)
	flags.append({"node": pivot, "phase": x + z})

func _banner(x: float, y: float, z: float, ry: float, sc: float) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(1.5 * sc, 3.0 * sc) * UNIT
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mats["banner"]
	mi.position = Vector3(x, y, z) * UNIT
	mi.rotation.y = ry
	add_child(mi)

func _slits(cx: float, cz: float, size: float, y: float, glow: bool) -> void:
	for d in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]:
		var px: float = cx + d.x * (size / 2.0 + 0.06)
		var pz: float = cz + d.y * (size / 2.0 + 0.06)
		_box("glow" if glow else "dark", 0.15 if d.x != 0.0 else 0.55, 1.7, 0.15 if d.y != 0.0 else 0.55, px, y, pz)

# A door leaf swung open on a hinge (web numbers).
func _door(hx: float, hz: float, w: float, open: float, side: float) -> void:
	var ph := open if side < 0.0 else PI - open
	_box("wood", w, 6.2, 0.28, hx + cos(ph) * w / 2.0, 0.0, hz - sin(ph) * w / 2.0, ph)

func _merlons(x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	var length := Vector2(x1 - x0, z1 - z0).length()
	var n := maxi(1, roundi(length / 2.0))
	var dx := (x1 - x0) / length
	var dz := (z1 - z0) / length
	var ry := atan2(-dz, dx)
	for i in n:
		var s := (i + 0.5) * length / n
		_box("stone", 1.2, 1.5, 0.9, x0 + dx * s, y, z0 + dz * s, ry)

# ---------------------------------------------------------------- island

func _island() -> void:
	var r := ISL_R * UNIT
	# grass top (triplanar so the texture tiles without UV work)
	var top := CylinderMesh.new()
	top.top_radius = r
	top.bottom_radius = r
	top.height = 0.02
	top.radial_segments = 64
	top.rings = 1
	top.cap_bottom = false
	var top_mi := MeshInstance3D.new()
	top_mi.mesh = top
	top_mi.position.y = -0.01
	top_mi.material_override = _tex_mat(_grass_tex(), 7.0)
	add_child(top_mi)
	var rock_mat := _tex_mat(_rock_tex(), 8.0)
	# rock face under the rim
	var face := CylinderMesh.new()
	face.top_radius = r
	face.bottom_radius = (ISL_R - 1.5) * UNIT
	face.height = 2.4 * UNIT
	face.radial_segments = 64
	face.rings = 1
	face.cap_top = false
	face.cap_bottom = false
	var face_mi := MeshInstance3D.new()
	face_mi.mesh = face
	face_mi.position.y = -1.2 * UNIT
	face_mi.material_override = rock_mat
	add_child(face_mi)
	# jagged cone below
	var depth := 58.0 * UNIT
	var cone := CylinderMesh.new()
	cone.top_radius = (ISL_R - 1.5) * UNIT
	cone.bottom_radius = 0.2
	cone.height = depth
	cone.radial_segments = 40
	cone.rings = 9
	cone.cap_top = false
	cone.cap_bottom = false
	var arrays := cone.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		var v := verts[i]
		var a := atan2(v.z, v.x)
		var j := 1.0 + 0.14 * sin(a * 5.0 + v.y * 0.9) + 0.09 * sin(a * 11.0 - v.y * 1.4) + 0.05 * sin(a * 23.0 + v.y * 3.0)
		verts[i] = Vector3(v.x * j, v.y, v.z * j)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.generate_normals()
	var cone_mi := MeshInstance3D.new()
	cone_mi.mesh = st.commit()
	cone_mi.position.y = -2.4 * UNIT - depth / 2.0
	cone_mi.material_override = rock_mat
	add_child(cone_mi)
	# floating rocks round the island
	var dark := _plain(Color("#7a6a58"))
	for i in 7:
		var a := i * 0.9 + 2.0
		var rr := ISL_R + 10.0 + float((i * 31) % 14)
		var s := 2.5 + float((i * 17) % 5)
		var sphere := SphereMesh.new()
		sphere.radius = s * UNIT
		sphere.height = s * 2.0 * UNIT * 1.6
		sphere.radial_segments = 6
		sphere.rings = 3
		var mi := MeshInstance3D.new()
		mi.mesh = sphere
		mi.material_override = dark
		mi.position = Vector3(cos(a) * rr, -6.0 + float((i * 41) % 16) - 8.0, sin(a) * rr) * UNIT
		add_child(mi)
	# collision: the deck and an invisible fence on the rim
	var deck := CylinderShape3D.new()
	deck.radius = (ISL_R - 0.4) * UNIT
	deck.height = 2.0
	var deck_c := CollisionShape3D.new()
	deck_c.shape = deck
	deck_c.position.y = -1.0
	solids.add_child(deck_c)
	var count := 40
	var fence_r := (ISL_R - 0.5) * UNIT
	for i in count:
		var a := TAU * i / count
		var box := BoxShape3D.new()
		box.size = Vector3(TAU * fence_r / count + 0.5, 8.0, 0.6)
		var c := CollisionShape3D.new()
		c.shape = box
		c.position = Vector3(sin(a) * fence_r, 4.0, cos(a) * fence_r)
		c.rotation.y = a
		solids.add_child(c)

func _clouds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var n := 14 if Graphics.is_low() else 26
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = _glow_tex()
	mat.albedo_color = Color(1, 1, 1, 0.8)
	mat.no_depth_test = false
	for i in n:
		var q := QuadMesh.new()
		var sc := (34.0 + float((i * 19) % 6) * 9.0) * UNIT
		q.size = Vector2(sc, sc * 0.5)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var a := float(i) / n * TAU
		clouds.append({"node": mi, "a": a, "r": ISL_R * (0.6 + 0.7 * float((i * 13) % 7) / 7.0) * UNIT,
			"y": -(22.0 + float((i * 23) % 7) * 4.0) * UNIT, "speed": 0.012 + float((i * 5) % 4) * 0.004})

# ---------------------------------------------------------------- castle

func _tower(cx: float, cz: float, size: float, h: float, roof_h: float, with_flag: bool) -> void:
	_box("stone", size, h + 1.0, size, cx, -1.0, cz)
	_box("stone", size + 1.2, 1.3, size + 1.2, cx, h - 1.3, cz)
	_box("stone", size + 0.5, 0.6, size + 0.5, cx, h * 0.45, cz)
	_slits(cx, cz, size, h * 0.62, false)
	_slits(cx, cz, size, h * 0.25, false)
	_pyramid((size + 1.8) / 2.0 * sqrt(2.0), roof_h, cx, h, cz)
	if with_flag:
		_flag(cx, h + roof_h, cz)
	_solid(cx - size / 2.0, cx + size / 2.0, cz - size / 2.0, cz + size / 2.0, -2.0, h)

# 'x' or 'z' = the axis the steps climb along; c0..c1 = across; start = where step 1 begins.
func _stair_run(axis: String, start: float, dir: float, c0: float, c1: float, steps: int, rise: float, depth: float, open: float) -> void:
	var e := (c1 - 0.14) if open > 0.0 else (c0 + 0.14)
	var mid := start + dir * steps * depth / 2.0
	var length := Vector2(steps * depth, steps * rise).length()
	var hy := rise * (steps + 1) / 2.0 + 1.15
	var phi := atan2(rise, depth)
	if axis == "x":
		_boxb("wood", length, 0.18, 0.18, Vector3(mid, hy, e), Basis(Vector3.BACK, dir * phi))
	else:
		_boxb("wood", 0.18, 0.18, length, Vector3(e, hy, mid), Basis(Vector3.RIGHT, -dir * phi))
	for i in steps:
		var s := start + dir * (i + 0.5) * depth
		var hgt := rise * (i + 1)
		if i % 3 == 0 or i == steps - 1:
			if axis == "x":
				_box("wood", 0.16, 1.15, 0.16, s, hgt, e)
			else:
				_box("wood", 0.16, 1.15, 0.16, e, hgt, s)
		var s0 := start + dir * i * depth
		var s1 := start + dir * (i + 1) * depth
		var a0 := minf(s0, s1)
		var a1 := maxf(s0, s1)
		if axis == "x":
			_box("stone", a1 - a0, hgt + 0.1, c1 - c0, (a0 + a1) / 2.0, -0.1, (c0 + c1) / 2.0)
		else:
			_box("stone", c1 - c0, hgt + 0.1, a1 - a0, (c0 + c1) / 2.0, -0.1, (a0 + a1) / 2.0)
	# collision: a wedge whose top is the ramp through the middle of the treads
	var s_end := start + dir * steps * depth
	var top0 := rise * 0.25
	var top1 := steps * rise + rise * 0.25
	var pts := PackedVector3Array()
	for c in [c0, c1]:
		pts.append(_axis_point(axis, start, c, -2.0))
		pts.append(_axis_point(axis, start, c, top0))
		pts.append(_axis_point(axis, s_end, c, -2.0))
		pts.append(_axis_point(axis, s_end, c, top1))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = shape
	solids.add_child(cs)

func _axis_point(axis: String, a: float, c: float, y: float) -> Vector3:
	return (Vector3(a, y, c) if axis == "x" else Vector3(c, y, a)) * UNIT

func _wall_box(x0: float, x1: float, z0: float, z1: float, outer: String) -> void:
	_box("stone", x1 - x0, 10.0, z1 - z0, (x0 + x1) / 2.0, -1.0, (z0 + z1) / 2.0)
	_solid(x0, x1, z0, z1, -2.0, 9.0)
	if outer == "n":
		_merlons(x0, z0 + 0.45, x1, z0 + 0.45, 9.0)
		_solid(x0, x1, z0, z0 + 0.9, 8.5, 10.7)
	elif outer == "s":
		_merlons(x0, z1 - 0.45, x1, z1 - 0.45, 9.0)
		_solid(x0, x1, z1 - 0.9, z1, 8.5, 10.7)
	elif outer == "w":
		_merlons(x0 + 0.45, z0, x0 + 0.45, z1, 9.0)
		_solid(x0, x0 + 0.9, z0, z1, 8.5, 10.7)
	elif outer == "e":
		_merlons(x1 - 0.45, z0, x1 - 0.45, z1, 9.0)
		_solid(x1 - 0.9, x1, z0, z1, 8.5, 10.7)

func _curtain_walls() -> void:
	var t := 3.0
	var e := CW + t / 2.0
	_wall_box(-e, e, -CW - t / 2.0, -CW + t / 2.0, "n")
	_wall_box(-CW - t / 2.0, -CW + t / 2.0, -e, e, "w")
	_wall_box(CW - t / 2.0, CW + t / 2.0, -e, e, "e")
	_wall_box(-e, -4.0, CW - t / 2.0, CW + t / 2.0, "s")
	_wall_box(4.0, e, CW - t / 2.0, CW + t / 2.0, "s")
	# gate: lintel with a walkable top, raised portcullis, doors swung open
	_box("stone", 8.0, 2.5, t, 0.0, 6.5, CW)
	_solid(-4.0, 4.0, CW - t / 2.0, CW + t / 2.0, 6.5, 9.0)
	_merlons(-4.0, CW + t / 2.0 - 0.45, 4.0, CW + t / 2.0 - 0.45, 9.0)
	_solid(-4.0, 4.0, CW + t / 2.0 - 0.9, CW + t / 2.0, 8.5, 10.7)
	for i in 9:
		_box("dark", 0.16, 1.3, 0.16, -3.6 + i * 0.9, 5.2, CW + 0.9)
	_box("dark", 7.6, 0.18, 0.18, 0.0, 5.9, CW + 0.9)
	_door(-3.9, CW - 1.0, 3.8, 1.3, -1.0)
	_door(3.9, CW - 1.0, 3.8, 1.3, 1.0)
	_banner(-6.5, 8.0, CW + 4.6, 0.0, 1.2)
	_banner(6.5, 8.0, CW + 4.6, 0.0, 1.2)
	# towers: 4 corners + 2 gatehouse towers
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_tower(sx * CW, sz * CW, 10.0, 16.0, 6.5, true)
	_tower(-8.5, CW, 9.0, 13.0, 5.5, true)
	_tower(8.5, CW, 9.0, 13.0, 5.5, true)
	# arrow slits along the outer faces
	for i in range(-28, 29, 8):
		_box("dark", 0.5, 1.5, 0.15, i, 4.5, -CW - t / 2.0 - 0.05)
		_box("dark", 0.15, 1.5, 0.5, -CW - t / 2.0 - 0.05, 4.5, i)
		_box("dark", 0.15, 1.5, 0.5, CW + t / 2.0 + 0.05, 4.5, i)
		if absi(i) > 14:
			_box("dark", 0.5, 1.5, 0.15, i, 4.5, CW + t / 2.0 + 0.05)
	# wall-walk stairs on the inside
	var ci := CW - t / 2.0
	_stair_run("z", -6.0, 1.0, ci - 3.0, ci, 18, 0.5, 0.62, -1.0)
	_stair_run("z", 6.0, -1.0, -ci, -ci + 3.0, 18, 0.5, 0.62, 1.0)
	_stair_run("x", -6.0, 1.0, -ci, -ci + 3.0, 18, 0.5, 0.62, 1.0)
	_stair_run("x", -14.0, -1.0, ci - 3.0, ci, 18, 0.5, 0.62, -1.0)
	_stair_run("x", 14.0, 1.0, ci - 3.0, ci, 18, 0.5, 0.62, -1.0)
	# torches at the gate
	_torch(-5.2, CW + 4.2)
	_torch(5.2, CW + 4.2)
	_torch(-5.2, CW - 4.5)
	_torch(5.2, CW - 4.5)

func _keep() -> void:
	var kx := 0.0
	var kz := -8.0
	var h := 9.2
	var walls := [[kx - 11, kx - 9, kz - 8, kz + 8], [kx + 9, kx + 11, kz - 8, kz + 8], [kx - 9, kx + 9, kz - 8, kz - 6],
		[kx - 9, kx - 2.25, kz + 6, kz + 8], [kx + 2.25, kx + 9, kz + 6, kz + 8]]
	for w in walls:
		_box("stone", w[1] - w[0], h + 1.0, w[3] - w[2], (w[0] + w[1]) / 2.0, -1.0, (w[2] + w[3]) / 2.0)
		_solid(w[0], w[1], w[2], w[3], -2.0, h)
	_box("stone", 4.5, h - 5.6, 2.0, kx, 5.6, kz + 7.0)
	_solid(kx - 2.25, kx + 2.25, kz + 6.0, kz + 8.0, 5.6, h)
	# ceiling slab (top = terrace floor); a hole over the stairs along the east inner wall
	for s in [[kx - 9, kx + 6.6, kz - 6, kz + 6], [kx + 6.6, kx + 9, kz - 6, kz - 5.5], [kx + 6.6, kx + 9, kz + 5.5, kz + 6]]:
		_box("stone", s[1] - s[0], 1.2, s[3] - s[2], (s[0] + s[1]) / 2.0, 8.0, (s[2] + s[3]) / 2.0)
		_solid(s[0], s[1], s[2], s[3], 8.0, h)
	_stair_run("z", kz + 5.5, -1.0, kx + 6.6, kx + 9.0, 20, 0.46, 0.55, -1.0)
	# terrace parapet
	_merlons(kx - 10.5, kz - 7.5, kx + 10.5, kz - 7.5, h)
	_merlons(kx - 10.5, kz + 7.5, kx + 10.5, kz + 7.5, h)
	_merlons(kx - 10.5, kz - 7.5, kx - 10.5, kz + 7.5, h)
	_merlons(kx + 10.5, kz - 7.5, kx + 10.5, kz + 7.5, h)
	_solid(kx - 11, kx + 11, kz - 8, kz - 7.1, h - 0.5, h + 1.6)
	_solid(kx - 11, kx + 11, kz + 7.1, kz + 8, h - 0.5, h + 1.6)
	_solid(kx - 11, kx - 10.1, kz - 8, kz + 8, h - 0.5, h + 1.6)
	_solid(kx + 10.1, kx + 11, kz - 8, kz + 8, h - 0.5, h + 1.6)
	_box("stone", 22.8, 0.5, 16.8, kx, h - 0.1, kz)
	# tall tower on the terrace
	var tx := kx - 3.5
	var tz := kz - 2.0
	_box("stone", 9.0, 11.0, 8.0, tx, h, tz)
	_box("stone", 10.2, 1.3, 9.2, tx, h + 9.7, tz)
	_slits(tx, tz, 8.5, h + 6.0, true)
	_pyramid(7.2, 7.0, tx, h + 11.0, tz)
	_flag(tx, h + 18.0, tz)
	_solid(tx - 4.5, tx + 4.5, tz - 4.0, tz + 4.0, h - 1.0, h + 11.0)
	# windows
	for wx in [-7.0, 7.0]:
		_box("dark", 1.5, 2.5, 0.2, kx + wx, 3.6, kz + 8.08)
		_box("glow", 1.1, 2.1, 0.2, kx + wx, 3.8, kz + 8.12)
	for wz in [-4.0, 4.0]:
		_box("dark", 0.2, 2.5, 1.5, kx - 11.08, 3.6, kz + wz)
		_box("glow", 0.2, 2.1, 1.1, kx - 11.12, 3.8, kz + wz)
		_box("dark", 0.2, 2.5, 1.5, kx + 11.08, 3.6, kz + wz)
		_box("glow", 0.2, 2.1, 1.1, kx + 11.12, 3.8, kz + wz)
	_door(kx - 2.25, kz + 7.0, 2.2, 1.35, -1.0)
	_door(kx + 2.25, kz + 7.0, 2.2, 1.35, 1.0)
	_torch(kx - 4.2, kz + 10.5)
	_torch(kx + 4.2, kz + 10.5)
	# interior: floor, carpet, dais + throne, long tables, fireplace, chandeliers, banners
	_box("wood", 18.0, 0.09, 12.0, kx, 0.0, kz)
	_box("carpet", 3.0, 0.13, 10.0, kx, 0.0, kz + 1.0)
	_box("gold", 3.4, 0.17, 0.2, kx, 0.0, kz - 4.0)
	_box("stone", 7.0, 0.35, 3.4, kx, 0.0, kz - 4.3)
	_solid(kx - 3.5, kx + 3.5, kz - 6.0, kz - 2.6, 0.0, 0.35)
	_box("stone", 4.4, 0.35, 2.2, kx, 0.35, kz - 4.9)
	_solid(kx - 2.2, kx + 2.2, kz - 6.0, kz - 3.8, 0.0, 0.7)
	_box("gold", 1.7, 0.9, 1.5, kx, 0.7, kz - 5.0)
	_box("gold", 1.9, 3.4, 0.3, kx, 0.7, kz - 5.8)
	_box("gold", 2.4, 0.5, 0.35, kx, 4.1, kz - 5.8)
	for sx in [-1.0, 1.0]:
		_box("wood", 1.3, 0.9, 8.0, kx + sx * 4.4, 0.0, kz + 0.5)
		_solid(kx + sx * 4.4 - 0.65, kx + sx * 4.4 + 0.65, kz - 3.5, kz + 4.5, 0.0, 0.9)
		for sd in [-1.0, 1.0]:
			_box("wood", 0.55, 0.5, 8.0, kx + sx * 4.4 + sd * 1.35, 0.0, kz + 0.5)
			_solid(kx + sx * 4.4 + sd * 1.35 - 0.28, kx + sx * 4.4 + sd * 1.35 + 0.28, kz - 3.5, kz + 4.5, 0.0, 0.5)
	_box("stone", 1.6, 3.2, 5.0, kx - 8.2, 0.0, kz + 1.0)
	_box("dark", 1.6, 1.6, 2.6, kx - 7.5, 0.3, kz + 1.0)
	_solid(kx - 9.0, kx - 7.4, kz - 1.5, kz + 3.5, 0.0, 3.2)
	for i in 3:
		_flame(kx - 7.2, 1.2, kz + 0.2 + i * 0.9, 1.4, 1.8, Color("#ff8a2a"), i * 2.1)
	for cz in [kz - 1.5, kz + 3.2]:
		for k in 8:
			var a := k / 8.0 * TAU
			var px := kx + cos(a) * 1.3
			var pz: float = cz + sin(a) * 1.3
			_box("wax", 0.14, 0.3, 0.14, px, 6.45, pz)
			if k % 2 == 0:
				_flame(px, 6.85, pz, 0.5, 0.65, Color("#ffc060"), k + cz)
		_box("dark", 2.8, 0.1, 0.1, kx, 6.2, cz)
		_box("dark", 0.1, 0.1, 2.8, kx, 6.2, cz)
		_box("dark", 0.08, 1.8, 0.08, kx, 6.3, cz)
	_banner(kx - 3.0, 5.2, kz - 7.85, 0.0, 1.2)
	_banner(kx + 3.0, 5.2, kz - 7.85, 0.0, 1.2)
	_banner(kx, 6.5, kz - 7.85, 0.0, 1.4)
	_banner(kx - 8.85, 5.4, kz - 4.0, PI / 2.0, 1.0)
	_banner(kx - 8.85, 5.4, kz + 4.8, PI / 2.0, 1.0)

func _courtyard() -> void:
	var inner := 2.0 * CW - 4.0
	_box("cobble", inner, 0.05, inner, 0.0, 0.0, 0.0)
	# the road from the gate to the stairs' end of the island
	var z0 := CW - 3.0
	var z1 := ISL_R - 0.6
	_box("cobble", 6.0, 0.07, z1 - z0, 0.0, 0.0, (z0 + z1) / 2.0)
	var z := CW + 9.0
	while z < ISL_R - 4.0:
		_torch(-3.8, z)
		_torch(3.8, z + 4.5)
		z += 9.0
	# well
	var wx := 17.0
	var wz := 14.0
	_cyl("stone", 1.8, 1.95, 1.2, wx, 0.0, wz, 12)
	_cyl("water", 1.45, 1.45, 0.05, wx, 1.0, wz, 12)
	for s in [-1.0, 1.0]:
		_box("wood", 0.22, 3.2, 0.22, wx + s * 1.7, 0.8, wz)
	_box("wood", 4.0, 0.22, 0.22, wx, 3.9, wz)
	_pyramid(2.9, 1.5, wx, 4.0, wz)
	_solid(wx - 1.9, wx + 1.9, wz - 1.9, wz + 1.9, 0.0, 1.2)
	# crates and barrels
	for c in [[-22, 24, 1.4], [-19.6, 25, 1.1], [-21, 22, 1.0], [24, 23, 1.3], [22, 25, 1.0]]:
		_box("wood", c[2], c[2], c[2], c[0], 0.0, c[1], c[0] * 0.3)
		_solid(c[0] - c[2] / 2.0, c[0] + c[2] / 2.0, c[1] - c[2] / 2.0, c[1] + c[2] / 2.0, 0.0, c[2])
	for b in [[-24, 20], [25.5, 20.5], [-23.5, 18.8]]:
		_cyl("wood", 0.55, 0.55, 1.1, b[0], 0.0, b[1], 9)
		_solid(b[0] - 0.55, b[0] + 0.55, b[1] - 0.55, b[1] + 0.55, 0.0, 1.1)

# ---------------------------------------------------------------- trees and plants

func _in_castle(dx: float, dz: float, m: float) -> bool:
	return absf(dx) < CW + 5.0 + m and absf(dz) < CW + 5.0 + m

func _in_path(dx: float, dz: float, w: float) -> bool:
	return absf(dx) < w and dz > CW - 2.0

func _spot(rng: RandomNumberGenerator, rmax: float, path_w: float, castle_margin: float) -> Vector2:
	for k in 40:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * rmax
		var dx := cos(a) * r
		var dz := sin(a) * r
		if not _in_castle(dx, dz, castle_margin) and not _in_path(dx, dz, path_w):
			return Vector2(dx, dz)
	return Vector2(ISL_R * 0.8, 0.0)

# The glb is a Sketchfab export with odd units; measure it once, then reuse for every tree.
func _tree_setup() -> bool:
	tree_scene = load("res://assets/models/meadow_tree.glb") as PackedScene
	if tree_scene == null:
		return false
	var probe := tree_scene.instantiate() as Node3D
	if probe == null:
		return false
	add_child(probe)
	var inverse := probe.global_transform.affine_inverse()
	var box := AABB()
	var trunk := AABB()
	var has_trunk := false
	var first := true
	for m in probe.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var a: AABB = inverse * mi.global_transform * mi.get_aabb()
		box = a if first else box.merge(a)
		if "trunk" in mi.name.to_lower():
			trunk = a
			has_trunk = true
		first = false
	remove_child(probe)
	probe.queue_free()
	if box.size.y < 0.001:
		return false
	tree_info = {"height": box.size.y, "mid": trunk.get_center() if has_trunk else box.get_center(), "bottom": box.position.y}
	return true

func _tree_at(p: Vector2, height_m: float, rot: float) -> void:
	var tree := tree_scene.instantiate() as Node3D
	add_child(tree)
	for m in tree.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for i in mi.get_surface_override_material_count():
			var base := mi.get_active_material(i) as BaseMaterial3D
			if base == null:
				continue
			var key := "%s_%d" % [mi.name, i]
			if not tree_mats.has(key):
				var mat := base.duplicate() as BaseMaterial3D
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				if base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					mat.alpha_scissor_threshold = 0.5
				tree_mats[key] = mat
			mi.set_surface_override_material(i, tree_mats[key])
	var k: float = height_m / float(tree_info["height"])
	var mid: Vector3 = tree_info["mid"]
	tree.scale = Vector3.ONE * k
	tree.rotation.y = rot
	var local := Vector3(-mid.x * k, -float(tree_info["bottom"]) * k, -mid.z * k)
	tree.position = Vector3(p.x, 0.0, p.y) * UNIT + local.rotated(Vector3.UP, rot)
	var shape := CylinderShape3D.new()
	shape.radius = 0.45
	shape.height = 4.0
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position = Vector3(p.x * UNIT, 2.0, p.y * UNIT)
	solids.add_child(c)

func _trees() -> void:
	if not _tree_setup():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var count := 7 if Graphics.is_low() else 12
	var taken: Array = []
	var fixed := [Vector2(-24, 14), Vector2(24, 16), Vector2(-24, -14), Vector2(24, -16)]   # yard trees by hand
	for p in fixed:
		taken.append(p)
		_tree_at(p, 5.5 + rng.randf() * 2.0, rng.randf() * TAU)
	var tries := 0
	var placed := 0
	while placed < count and tries < 400:
		tries += 1
		var p := _spot(rng, ISL_R - 3.5, 8.0, 2.0)
		var ok := true
		for q in taken:
			if (q as Vector2).distance_to(p) < 12.0:
				ok = false
				break
		if not ok:
			continue
		taken.append(p)
		placed += 1
		_tree_at(p, 5.5 + rng.randf() * 3.0, rng.randf() * TAU)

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

func _head_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := i * 1.047
		for v in [Vector3.ZERO, Vector3(cos(a + 0.45), 0, sin(a + 0.45)) * 0.1, Vector3(cos(a - 0.45), 0, sin(a - 0.45)) * 0.1]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	return st.commit()

func _plants() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6162
	var low := Graphics.is_low()
	var tufts := 800 if low else 2000
	var flowers := 300 if low else 700
	var grass := MultiMesh.new()
	grass.transform_format = MultiMesh.TRANSFORM_3D
	grass.mesh = _blade_mesh()
	grass.instance_count = tufts
	for i in tufts:
		var p := _spot(rng, ISL_R - 1.2, 3.6, 0.0)
		var s := 0.7 + rng.randf() * 0.8
		grass.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x, 0, p.y) * UNIT))
	var grass_node := MultiMeshInstance3D.new()
	grass_node.multimesh = grass
	var blade_mat := _plain(Color("#6fa032"))
	blade_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	grass_node.material_override = blade_mat
	add_child(grass_node)
	var stems := MultiMesh.new()
	stems.transform_format = MultiMesh.TRANSFORM_3D
	var stem_mesh := BoxMesh.new()
	stem_mesh.size = Vector3(0.02, 1.0, 0.02)
	stems.mesh = stem_mesh
	stems.instance_count = flowers
	var heads := MultiMesh.new()
	heads.transform_format = MultiMesh.TRANSFORM_3D
	heads.use_colors = true
	heads.mesh = _head_mesh()
	heads.instance_count = flowers
	var tones := [Color("#ff5d8f"), Color("#ffd23f"), Color.WHITE, Color("#b06cff"), Color("#ff7a3d"), Color("#5ec8ff")]
	for i in flowers:
		var p := _spot(rng, ISL_R - 2.0, 4.0, 0.0)
		var at := Vector3(p.x, 0, p.y) * UNIT
		var h := (0.55 + rng.randf() * 0.7) * UNIT
		stems.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(1, h, 1)), at + Vector3(0, h / 2.0, 0)))
		var tilt := Basis.from_euler(Vector3((rng.randf() - 0.5) * 0.6, rng.randf() * TAU, (rng.randf() - 0.5) * 0.6))
		heads.set_instance_transform(i, Transform3D(tilt.scaled(Vector3.ONE * (0.7 + rng.randf() * 0.6)), at + Vector3(0, h + 0.02, 0)))
		heads.set_instance_color(i, tones[i % 6])
	var stem_node := MultiMeshInstance3D.new()
	stem_node.multimesh = stems
	stem_node.material_override = _plain(Color("#3f7a22"))
	add_child(stem_node)
	var head_node := MultiMeshInstance3D.new()
	head_node.multimesh = heads
	var head_mat := _plain(Color.WHITE)
	head_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	head_mat.vertex_color_use_as_albedo = true
	head_node.material_override = head_mat
	add_child(head_node)
