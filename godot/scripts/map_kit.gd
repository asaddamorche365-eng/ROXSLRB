extends Node3D
# Shared helpers for hand-built maps (Sky Castle 7.1, Villa 7.2, ...): generated textures,
# triplanar materials, boxes merged per material key (one mesh per material), box colliders
# in one StaticBody3D, billboard flames. All helpers take web units (* UNIT = metres).

const UNIT := 1.8 / 5.25
const Sitting := preload("res://scripts/sitting.gd")

var solids: StaticBody3D
var bk := {}                    # material key -> SurfaceTool
var mats := {}
var flames: Array = []
var flame_mats := {}
var clock := 0.0

func _kit_ready() -> void:
	solids = StaticBody3D.new()
	add_child(solids)

func _kit_process(delta: float) -> void:
	clock += delta
	for f in flames:
		var n: Node3D = f["node"]
		var k := 1.0 + sin(clock * 11.0 + f["phase"]) * 0.12 + sin(clock * 17.0 + f["phase"] * 2.0) * 0.06
		n.scale = Vector3(1.0, k, 1.0)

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

func _solid(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(x1 - x0, y1 - y0, z1 - z0) * UNIT
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position = Vector3((x0 + x1) / 2.0, (y0 + y1) / 2.0, (z0 + z1) / 2.0) * UNIT
	solids.add_child(c)

# 9.5 - hip point in web units (about 0.25 above the seat surface)
func _seat(x: float, z: float, yaw: float, hip: float, kind: String) -> void:
	Sitting.add_seat(self, Vector3(x, hip, z) * UNIT, yaw, kind)

func _flush() -> void:
	for key in bk:
		var mi := MeshInstance3D.new()
		mi.mesh = (bk[key] as SurfaceTool).commit()
		mi.material_override = mats[key]
		add_child(mi)
	bk.clear()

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

func _grass_tex() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var img := Image.create_empty(128, 128, false, Image.FORMAT_RGB8)
	img.fill(Color("#4a7a2a"))
	var tones := [Color("#3d6a20"), Color("#5a8c30"), Color("#355c1c"), Color("#659a37"), Color("#528429")]
	for i in 1800:
		var x := rng.randi() % 128
		var y := rng.randi() % 128
		var c: Color = tones[rng.randi() % tones.size()]
		img.set_pixel(x, y, c)
		img.set_pixel(x, (y + 1) % 128, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
