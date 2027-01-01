extends RefCounted
# Whole-map grass, built ONCE when the map loads (static, nothing follows the player): big tufts on a jittered
# grid, in 48 m blocks (one draw call per block, culled by the camera frustum). It is what you see from above
# (dragon) and in the distance, up to a FIXED 210 m from the camera (engine culling + a smooth shrink over the
# last 40 m). The dense near grass (grass.gd) is fixed in the world too; the two layers simply overlap. Nothing
# here depends on where the player is or how high.
# Use: FarGrass.build(parent, Rect2(x0, z0, w, d), mask_image, seed)   (white pixel = grass)

const Graphics := preload("res://scripts/graphics.gd")
const River := preload("res://scripts/river.gd")
const BLOCK := 48.0

const SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec4 base_color : source_color = vec4(0.17, 0.29, 0.07, 1.0);
uniform vec4 tip_color : source_color = vec4(0.44, 0.59, 0.19, 1.0);
uniform float fade_from = 170.0;
uniform float fade_to = 210.0;
varying float up;
varying float tint;
void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float vis = 1.0 - smoothstep(fade_from, fade_to, distance(base.xz, CAMERA_POSITION_WORLD.xz));   // 14.1: fixed 210 m range, nothing follows the player
	up = clamp(length(VERTEX.xz) / 1.0, 0.0, 1.0);
	tint = INSTANCE_CUSTOM.x;
	float h = VERTEX.y;
	float sway = sin(TIME * 2.0 + base.x * 0.72 + base.z * 0.58) * 0.28 + sin(TIME * 3.7 + base.x * 2.0) * 0.09;
	float gust = 0.6 + 0.4 * sin(TIME * 0.7 + base.x * 0.11 - base.z * 0.07);
	VERTEX.x += sway * gust * h * h / 0.22;
	VERTEX *= vis;
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = mix(base_color.rgb, tip_color.rgb, up) * (0.82 + 0.3 * tint);
	ROUGHNESS = 1.0;
}
"""

static var _mat: ShaderMaterial
static var _mesh: ArrayMesh

static func ensure() -> void:
	if _mat:
		return
	var shader := Shader.new()
	shader.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	if Graphics.is_low():
		_mat.set_shader_parameter("fade_from", 95.0)
		_mat.set_shader_parameter("fade_to", 130.0)
	_mat.set_shader_parameter("base_color", Color("#2c4a12"))
	_mat.set_shader_parameter("tip_color", Color("#76a030"))
	# a clump of 6 leaves leaning outward (seen from above it is a green star; a standing blade would be a sliver)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := i * TAU / 6.0 + (i % 2) * 0.35
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x)
		var len := 0.8 + 0.3 * float(i % 3) / 2.0
		for v in [dir * 0.05 - side * 0.17, dir * 0.05 + side * 0.17, dir * len + Vector3(0, 0.34 + 0.12 * (i % 2), 0)]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	_mesh = st.commit()

static func build(parent: Node3D, rect: Rect2, mask: Image, seed_value: int) -> void:
	ensure()
	var low := Graphics.is_low()
	var cell := 3.4 if low else 1.9
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var w := mask.get_width()
	var h := mask.get_height()
	var origin := Vector2(parent.global_position.x, parent.global_position.z)
	var nx := ceili(rect.size.x / BLOCK)
	var nz := ceili(rect.size.y / BLOCK)
	for bz in nz:
		for bx in nx:
			var x0 := rect.position.x + bx * BLOCK
			var z0 := rect.position.y + bz * BLOCK
			var spots := PackedVector3Array()
			var gz := z0
			while gz < minf(z0 + BLOCK, rect.end.y):
				var gx := x0
				while gx < minf(x0 + BLOCK, rect.end.x):
					var x := gx + rng.randf() * cell
					var z := gz + rng.randf() * cell
					var r := rng.randf()
					if x < rect.end.x and z < rect.end.y:
						var px := clampi(int((x - rect.position.x) / rect.size.x * w), 0, w - 1)
						var py := clampi(int((z - rect.position.y) / rect.size.y * h), 0, h - 1)
						if mask.get_pixel(px, py).r > 0.5:
							var wp := origin + Vector2(x, z)
							if not River.on_water(wp, River.MAX_BANK + 2.5) and not River.on_bridge(wp, 1.5):
								spots.append(Vector3(x, z, r))
					gx += cell
				gz += cell
			if spots.is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = _mesh
			mm.instance_count = spots.size()
			for i in spots.size():
				var s := 1.0 + rng.randf() * 0.5
				var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * (0.8 + 0.4 * rng.randf()), s))
				mm.set_instance_transform(i, Transform3D(basis, Vector3(spots[i].x, 0.0, spots[i].y)))
				mm.set_instance_custom_data(i, Color(spots[i].z, 0, 0, 0))
			var inst := MultiMeshInstance3D.new()
			inst.multimesh = mm
			inst.material_override = _mat
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			inst.visibility_range_end = (130.0 if low else 210.0) + BLOCK * 0.71   # engine culling, fixed distance
			parent.add_child(inst)
