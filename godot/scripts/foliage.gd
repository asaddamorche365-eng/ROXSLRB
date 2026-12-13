extends RefCounted
# Web "lush trees" (worker/public/index.html, build()): textured leaf-card trees from trees.glb
# (CC-BY, Igor_K.) in green / pink / autumn, darker inside the crown, swaying in the wind.

const MODEL := "res://assets/models/trees.glb"
const WIND := """
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float recolor = 0.0;
uniform vec3 glow : source_color = vec3(0.0);
uniform float strength = 1.0;
varying float tall;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tall = VERTEX.y;
	float h = clamp(wp.y - 1.0, 0.0, 6.0);
	float phase = MODEL_MATRIX[3].x * 0.3 + MODEL_MATRIX[3].z * 0.2;
	vec3 push = vec3(sin(TIME * 1.6 + phase) * 0.030, 0.0, cos(TIME * 1.2 + phase) * 0.018) * h;
	push.x += sin(TIME * 3.9 + wp.y * 3.1 + wp.z * 2.3) * 0.012 * min(h, 1.0);
	push.y += sin(TIME * 3.1 + wp.x * 2.7 + wp.z * 3.3) * 0.009 * min(h, 1.0);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * (push * strength);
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

static func add_tree(parent: Node3D, pos: Vector3, height: float, tone: String, yaw: float, variant: int) -> void:
	_load()
	var proto: Dictionary = _protos[variant % _protos.size()]
	var mi := MeshInstance3D.new()
	mi.mesh = proto["mesh"]
	mi.position = pos
	mi.rotation.y = yaw
	mi.scale = Vector3.ONE * height
	for s in proto["leaf"].size():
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
		mi.set_surface_override_material(s, _mats[key])
	mi.extra_cull_margin = 1.0
	parent.add_child(mi)

# the same wind for an already loaded model (the big Meadow tree)
static func sway(mi: MeshInstance3D, surface: int, base: BaseMaterial3D, leaf: bool) -> void:
	if base.albedo_texture == null:
		return
	var m := _shader(LEAF if leaf else BARK, base.albedo_texture)
	m.set_shader_parameter("tint", base.albedo_color)
	m.set_shader_parameter("strength", 0.6)
	if leaf:
		m.set_shader_parameter("glow", Color("#141c06"))
	mi.set_surface_override_material(surface, m)
	mi.extra_cull_margin = 1.0
