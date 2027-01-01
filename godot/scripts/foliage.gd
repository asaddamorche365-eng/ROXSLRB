extends RefCounted
# Web "lush trees" (worker/public/index.html, build()): textured leaf-card trees from trees.glb
# (CC-BY, Igor_K.) in green / pink / autumn, darker inside the crown, swaying in the wind.

const Graphics := preload("res://scripts/graphics.gd")
const Wind := preload("res://scripts/wind.gd")
const MODEL := "res://assets/models/trees.glb"
const LEAF_COLORS := {"green": Color("#7fb23a"), "pink": Color("#f096b4"), "autumn": Color("#d7822d")}
const WIND := Wind.VEGETATION_WIND + """
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float recolor = 0.0;
uniform vec3 glow : source_color = vec3(0.0);
uniform float strength = 1.0;
uniform bool unit_tree = true;
uniform float root_y = 0.0;
uniform float tree_height = 1.0;
varying float tall;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tall = VERTEX.y;
	// Baked trees have their foot at local zero and their crown at one.
	// Imported models use their supplied local bounds instead.
	float fraction = unit_tree ? VERTEX.y : (VERTEX.y - root_y) / max(tree_height, 0.001);
	float height = length(MODEL_MATRIX[1].xyz) * (unit_tree ? 1.0 : tree_height);
	float bend = smoothstep(0.14, 1.0, clamp(fraction, 0.0, 1.0));
	vec3 push = vegetation_wind(wp, MODEL_MATRIX[3].xz, TIME);
	// Both bark and leaves use the same displacement at branch junctions.
	// The lowest trunk vertices always receive exactly zero displacement.
	push *= bend * min(height * 0.062, 0.48) * strength;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * push;
}
"""
const LEAF := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
""" + WIND + """
void fragment() {
	vec4 t = texture(tex, UV);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.22;
	float shade = pow(clamp((tall * 11.0 - 3.5) / 7.0, 0.18, 1.0), 0.7);
	float lum = dot(t.rgb, vec3(0.3, 0.6, 0.1)) * 3.2;
	vec3 base = mix(t.rgb * tint, tint * lum, recolor);
	ALBEDO = base * shade;
	EMISSION = glow;
	ROUGHNESS = 1.0;
}
"""
const BARK := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
""" + WIND + """
void fragment() {
	ALBEDO = texture(tex, UV).rgb * tint;
	ROUGHNESS = 1.0;
}
"""
# leaf tint, recolour (1 = paint over the green texture), glow
const TONES := {
	"green": [Color("#d6ea9c"), 0.0, Color("#18240a")],
	"pink": [Color("#f096b4"), 1.0, Color("#4a2430")],
	"autumn": [Color("#d7822d"), 1.0, Color("#321a05")],
}

static var _protos: Array = []   # [{mesh, leaf: [bool per surface], tex: [Texture2D per surface]}]
static var _mats := {}

static func _shader(code: String, tex: Texture2D) -> ShaderMaterial:
	var s := Shader.new()
	s.code = code
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("tex", tex)
	Wind.bind_vegetation(m)
	return m

# Bake tree4 / tree6: 1 unit tall, trunk foot on the origin.
static func _load() -> void:
	if not _protos.is_empty():
		return
	var root := (load(MODEL) as PackedScene).instantiate() as Node3D
	for tree_name in ["tree4", "tree6"]:
		var node := root.find_child(tree_name, true, false) as Node3D
		var parts := []
		var box := AABB()
		var bark := AABB()
		for n in node.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var xf := mi.transform
			var up := mi.get_parent() as Node3D
			while up != null and up != root:
				xf = up.transform * xf
				up = up.get_parent() as Node3D
			var leaf := "leaves" in String(mi.name)
			var a: AABB = xf * mi.get_aabb()
			box = a if parts.is_empty() else box.merge(a)
			if not leaf:
				bark = a
			parts.append({"mi": mi, "xf": xf, "leaf": leaf})
		# trunk foot = average of the lowest bark vertices
		var foot := Vector2.ZERO
		var count := 0
		for p in parts:
			if p["leaf"]:
				continue
			for v in (p["mi"] as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var at: Vector3 = p["xf"] * v
				if at.y < bark.position.y + bark.size.y * 0.08:
					foot += Vector2(at.x, at.z)
					count += 1
		foot /= maxi(count, 1)
		var k := 1.0 / box.size.y
		var norm := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * k), Vector3(-foot.x, -box.position.y, -foot.y) * k)
		var mesh := ArrayMesh.new()
		var leaves := []
		var textures := []
		for p in parts:
			var mi := p["mi"] as MeshInstance3D
			var st := SurfaceTool.new()
			st.append_from(mi.mesh, 0, norm * p["xf"])
			st.commit(mesh)
			leaves.append(p["leaf"])
			textures.append((mi.get_active_material(0) as BaseMaterial3D).albedo_texture)
		_protos.append({"mesh": mesh, "leaf": leaves, "tex": textures})
	root.free()

static func _mat_for(variant: int, s: int, tone: String) -> ShaderMaterial:
	var proto: Dictionary = _protos[variant % _protos.size()]
	var leaf: bool = proto["leaf"][s]
	var key := "%d_%s" % [variant % _protos.size(), tone if leaf else "bark"]
	if not _mats.has(key):
		var m := _shader(LEAF if leaf else BARK, proto["tex"][s])
		if leaf:
			m.set_shader_parameter("tint", TONES[tone][0])
			m.set_shader_parameter("recolor", TONES[tone][1])
			m.set_shader_parameter("glow", TONES[tone][2])
		else:
			m.set_shader_parameter("tint", Color("#d9a888"))
		_mats[key] = m
	return _mats[key]

static var _forest_meshes := {}

# 15.1: many trees in few draw calls. entries = [[pos, height, tone, yaw, variant], ...] (positions in
# `parent` space), drawn as one MultiMesh per (shape, tone) plus one for the soil mounds. The node sits
# at `origin` so the visibility range (distance from the camera, `far` m) is measured from the middle
# of the group.
static func add_forest(parent: Node3D, origin: Vector3, entries: Array, far: float) -> void:
	if entries.is_empty():
		return
	_load()
	var groups := {}
	for e in entries:
		var v: int = int(e[4]) % _protos.size()
		var key := "%d_%s" % [v, e[2]]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(e)
	var mound := []
	for key in groups:
		var list: Array = groups[key]
		var v: int = int(str(key).split("_")[0])
		var tone: String = str(list[0][2])
		if not _forest_meshes.has(key):
			var m: ArrayMesh = (_protos[v]["mesh"] as ArrayMesh).duplicate()
			for s in m.get_surface_count():
				m.surface_set_material(s, _mat_for(v, s, tone))
			_forest_meshes[key] = m
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _forest_meshes[key]
		mm.instance_count = list.size()
		for i in list.size():
			var e: Array = list[i]
			var h: float = e[1]
			var at: Vector3 = e[0] - origin
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(e[3])).scaled(Vector3.ONE * h), at - Vector3(0, 0.1, 0)))
			mound.append([at, h])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.position = origin
		mmi.extra_cull_margin = 2.0
		mmi.visibility_range_end = far
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi)
	# soil mounds, one draw call
	_soil_resources()
	var sm := MultiMesh.new()
	sm.transform_format = MultiMesh.TRANSFORM_3D
	sm.mesh = _soil_mesh
	sm.instance_count = mound.size()
	for i in mound.size():
		var sc: float = float(mound[i][1]) * 0.13
		sm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(sc, sc * 0.15, sc)), mound[i][0] + Vector3(0, sc * 0.075 - 0.02, 0)))
	var smi := MultiMeshInstance3D.new()
	smi.multimesh = sm
	smi.material_override = _soil_mat
	smi.position = origin
	smi.visibility_range_end = far
	smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(smi)

static func add_tree(parent: Node3D, pos: Vector3, height: float, tone: String, yaw: float, variant: int) -> void:
	_load()
	var proto: Dictionary = _protos[variant % _protos.size()]
	var mi := MeshInstance3D.new()
	mi.mesh = proto["mesh"]
	mi.position = pos - Vector3(0, 0.1, 0)   # 9.7: trunk sunk into the ground, no flat cut on top of the grass
	mi.rotation.y = yaw
	mi.scale = Vector3.ONE * height
	for s in proto["leaf"].size():
		mi.set_surface_override_material(s, _mat_for(variant, s, tone))
	mi.extra_cull_margin = 1.0
	parent.add_child(mi)
	_soil(parent, pos, height)
	if variant % 3 == 0:   # 9.7: every third tree sheds leaves in the wind
		var box: AABB = (proto["mesh"] as ArrayMesh).get_aabb()
		leaf_fall(parent, pos, height * 0.5, maxf(box.size.x, box.size.z) * 0.5 * height * 0.7, tone)

# 9.7 - a low mound of soil round the trunk foot (shared mesh + material)
static var _soil_mesh: CylinderMesh
static var _soil_mat: StandardMaterial3D

static func _soil_resources() -> void:
	if _soil_mesh == null:
		_soil_mesh = CylinderMesh.new()
		_soil_mesh.top_radius = 0.4
		_soil_mesh.bottom_radius = 1.0
		_soil_mesh.height = 1.0
		_soil_mesh.radial_segments = 14
		_soil_mesh.rings = 1
		_soil_mesh.cap_bottom = false
		_soil_mat = StandardMaterial3D.new()
		_soil_mat.albedo_color = Color("#5b3a22")
		_soil_mat.roughness = 1.0

static func _soil(parent: Node3D, pos: Vector3, height: float) -> void:
	_soil_resources()
	var s := height * 0.13   # 6 m tree -> 0.8 m wide, 0.12 m high mound
	var mound := MeshInstance3D.new()
	mound.mesh = _soil_mesh
	mound.material_override = _soil_mat
	mound.scale = Vector3(s, s * 0.15, s)
	mound.position = pos + Vector3(0, s * 0.15 * 0.5 - 0.02, 0)
	mound.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mound)

# 9.7 - leaves that blow off the crown and drift down in the wind (+x), shrinking away at the ground
static func leaf_fall(parent: Node3D, pos: Vector3, crown_y: float, crown_r: float, tone: String) -> void:
	var low := Graphics.is_low()
	var p := CPUParticles3D.new()
	p.position = pos + Vector3(0, crown_y, 0)
	p.amount = 5 if low else 10
	p.lifetime = crown_y / 0.8
	p.preprocess = p.lifetime
	p.local_coords = false
	p.fixed_fps = 30
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(crown_r, 0.15, crown_r)
	p.direction = Vector3(0.55, -1.0, 0.15)
	p.spread = 14.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.75
	p.initial_velocity_max = 1.1
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.angular_velocity_min = -140.0
	p.angular_velocity_max = 140.0
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(0.85, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curve
	var quad := QuadMesh.new()
	quad.size = Vector2(0.2, 0.14)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = LEAF_COLORS.get(tone, LEAF_COLORS["green"])
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	quad.material = mat
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)

# the same wind for an already loaded model (the big Meadow tree)
static func sway(mi: MeshInstance3D, surface: int, base: BaseMaterial3D, leaf: bool) -> void:
	if base.albedo_texture == null:
		return
	var m := _shader(LEAF if leaf else BARK, base.albedo_texture)
	m.set_shader_parameter("tint", base.albedo_color)
	m.set_shader_parameter("strength", 0.6)
	var bounds := mi.get_aabb()
	m.set_shader_parameter("unit_tree", false)
	m.set_shader_parameter("root_y", bounds.position.y)
	m.set_shader_parameter("tree_height", maxf(bounds.size.y, 0.001))
	if leaf:
		m.set_shader_parameter("glow", Color("#141c06"))
	mi.set_surface_override_material(surface, m)
	mi.extra_cull_margin = 1.0
