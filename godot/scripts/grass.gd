extends MultiMeshInstance3D
# Web "tall meadow grass" (worker/public/index.html, grass()): tufts of 5 thin blades that wrap around
# the player (one draw call, no matter how big the lawn is), swaying in the wind. A mask image made from
# allowed(x, z) (metres) keeps them off floors, paths and soil.
# Use: Grass.add(map, Rect2(x0, z0, w, d), func(x, z): return ...)

const Graphics := preload("res://scripts/graphics.gd")
const UNIT := 1.8 / 5.25
const MASK := 256
const Roads := preload("res://scripts/roads.gd")

const SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec4 base_color : source_color = vec4(0.17, 0.29, 0.07, 1.0);
uniform vec4 tip_color : source_color = vec4(0.44, 0.59, 0.19, 1.0);
uniform sampler2D mask : filter_nearest, repeat_disable;
uniform vec4 area;
uniform vec2 center;
uniform float patch_size;
uniform float height_mul = 1.0;   // 9.7: 1.0 = big grass, ~0.45 = small grass
uniform float wind_amp = 1.0;
uniform float lod_scale = 1.0;   // 13.x: grows with altitude so grass stays visible from the dragon
varying float up;
void vertex() {
	vec2 w = mod(INSTANCE_CUSTOM.xy * patch_size - center, patch_size) - 0.5 * patch_size + center;
	vec2 uv = (w - area.xy) / area.zw;
	float keep = 0.0;
	if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
		keep = step(0.5, textureLod(mask, uv, 0.0).r);
	}
	float k = keep * (0.65 + INSTANCE_CUSTOM.z * 0.7) * (1.0 - smoothstep(patch_size * 0.36, patch_size * 0.5, distance(w, center)));
	up = clamp(VERTEX.y / 0.34, 0.0, 1.0);
	float h = VERTEX.y;
	vec3 p = VERTEX * k * lod_scale;
	float a = INSTANCE_CUSTOM.z * 6.283;
	p.xz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p.xz;
	// 9.7: stronger wind (was 0.18 / 0.06), the same for big and small grass
	float sway = sin(TIME * 2.0 + w.x * 0.72 + w.y * 0.58) * 0.28 + sin(TIME * 3.7 + w.x * 2.0) * 0.09;
	float gust = 0.6 + 0.4 * sin(TIME * 0.7 + w.x * 0.11 - w.y * 0.07);
	p.x += sway * gust * h * h * k * wind_amp * lod_scale / 0.22;
	p.y *= height_mul;
	p.xz += w;
	VERTEX = p;
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);   // same light on both sides
	ALBEDO = mix(base_color.rgb, tip_color.rgb, up);
	ROUGHNESS = 1.0;
}
"""

static var _ground: StandardMaterial3D

# The one textured grass ground used by the world and every lawn, so no map shows as a
# different coloured square. World triplanar: the tiles continue across meshes.
static func ground_material() -> StandardMaterial3D:
	if _ground:
		return _ground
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
	_ground = StandardMaterial3D.new()
	_ground.albedo_texture = ImageTexture.create_from_image(img)
	_ground.roughness = 1.0
	_ground.uv1_triplanar = true
	_ground.uv1_world_triplanar = true
	_ground.uv1_scale = Vector3.ONE / (7.0 * UNIT)
	return _ground

var material: ShaderMaterial
var world: Node
var lawn := Rect2()
var base_size := 30.0

# 9.7: two layers over the whole map, big grass (as before) + small grass (short, denser, lighter),
# both in the same wind. The mask is built once and shared.
static func add(map: Node3D, area: Rect2, allowed: Callable) -> void:
	var img := Image.create_empty(MASK, MASK, false, Image.FORMAT_L8)
	for j in MASK:
		for i in MASK:
			var x := area.position.x + (i + 0.5) / MASK * area.size.x
			var z := area.position.y + (j + 0.5) / MASK * area.size.y
			if allowed.call(x, z) and not Roads.on_road(Vector2(map.position.x + x, map.position.z + z)):
				img.set_pixel(i, j, Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	for small in [false, true]:
		var g: MultiMeshInstance3D = load("res://scripts/grass.gd").new()
		map.add_child(g)
		g.call("setup", area, tex, small)

func setup(area: Rect2, tex: Texture2D, small: bool) -> void:
	lawn = area
	var low := Graphics.is_low()
	var size := (22.0 if low else 30.0) if not small else (14.0 if low else 18.0)
	var count := (5500 if low else 14000) if not small else (3500 if low else 9000)
	var shader := Shader.new()
	shader.code = SHADER
	material = ShaderMaterial.new()
	material.shader = shader
	# set from code: the phone renderer only converts sRGB colours that are passed in like this
	material.set_shader_parameter("base_color", Color("#2c4a12") if not small else Color("#3a5f1a"))
	material.set_shader_parameter("tip_color", Color("#76a030") if not small else Color("#93bd3e"))
	material.set_shader_parameter("mask", tex)
	material.set_shader_parameter("area", Vector4(area.position.x, area.position.y, area.size.x, area.size.y))
	base_size = size
	material.set_shader_parameter("patch_size", size)
	material.set_shader_parameter("height_mul", 1.0 if not small else 0.45)
	material.set_shader_parameter("wind_amp", 1.0 if not small else 0.7)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _tuft()
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = 41 if not small else 77
	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), 0))
	multimesh = mm
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-500, -5, -500), Vector3(1000, 10, 1000))   # blades move in the shader

# 5 blades (web numbers, in web units)
func _tuft() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 5:
		var a := b * 1.26
		var r := 0.12 + 0.07 * b
		var x := cos(a) * r
		var z := sin(a) * r
		var dx := cos(a + 1.6) * 0.085
		var dz := sin(a + 1.6) * 0.085
		var h := 0.6 + (b % 3) * 0.2
		for v in [Vector3(x - dx, 0, z - dz), Vector3(x + dx, 0, z + dz), Vector3(x * 2.1, h, z * 2.1)]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v * UNIT)
	return st.commit()

func _process(_delta: float) -> void:
	if material == null:
		return
	if world == null:
		world = get_parent().get_parent()   # map -> world (holds player + camera)
	var player := world.get("player") as Node3D
	var camera := world.get("camera") as Node3D
	if player == null or camera == null:
		return
	var ahead := player.global_position - camera.global_position
	ahead.y = 0.0
	var c := player.global_position + ahead.limit_length(4.0)
	var local := to_local(c)   # 11.1: the mask and tufts are in chunk space
	# 11.1: only draw the grass of the chunk I am on (each lawn is ~23k tufts)
	# 13.x: also when flying (dragon): no more hiding above 14 m. The higher I am, the bigger the patch and
	# the tufts (same count, same cost), so the lawn still looks like grass from far above.
	var alt := absf(local.y)
	var lod := clampf(alt / 12.0, 1.0, 6.0)
	visible = lawn.grow(16.0 + 20.0 * lod).has_point(Vector2(local.x, local.z)) and alt < 160.0
	material.set_shader_parameter("center", Vector2(local.x, local.z))
	material.set_shader_parameter("patch_size", base_size * lod)
	material.set_shader_parameter("lod_scale", lod)
