extends Node3D
# Day / night sky, fluffy clouds and shadows for the open world (world.gd adds one).
#   * Time of day comes from the real clock (CYCLE_SECONDS per full day), so every phone in a live map
#     sees the same sky without any network message. `override_time` (0..1, 0 = midnight, 0.5 = noon) is for tests.
#   * Sun + moon light, sky colours, ambient light, stars and a moon follow the time.
#   * Clouds (assets/models/fluffy_cloud.glb) drift with the wind over the whole world, tinted by the time of day.
#   * Shadows: the sun casts real shadows near the camera (normal graphics only), and every cloud throws a soft
#     moving shadow on the ground (one cheap shader on one big plane, also on low graphics).

const Graphics := preload("res://scripts/graphics.gd")
const CLOUD_SCENE := "res://assets/models/fluffy_cloud.glb"

const CYCLE_SECONDS := 720.0        # one whole day in real seconds (12 min)
const SUN_SHADOWS := true           # real sun shadows (normal graphics only)
const WORLD := Rect2(-480, -560, 960, 860)   # x, z: where clouds drift (the world is about -200..200 / -340..180)
const WIND := Vector2(3.2, 1.1)     # m/s
const CLOUD_Y := Vector2(95.0, 150.0)
const FADE := 70.0                  # m: clouds fade in/out at the edge of WORLD
const MAX_SHADOWS := 12             # clouds that throw a ground shadow (array size in the shader)

var override_time := -1.0
var world_env: WorldEnvironment
var sky_mat: ProceduralSkyMaterial
var ground_bottom := Color("#8fc97c")
var sun: DirectionalLight3D
var moon_light: DirectionalLight3D
var viewer: Node3D                  # player (the stars and the moon follow the camera)

var t := 0.5                        # 0..1
var elevation := 1.0                # sun height, -1 (below) .. 1 (overhead)
var clouds: Array = []              # {node, speed, ...}
var cloud_mats: Array = []
var stars: MeshInstance3D
var moon: MeshInstance3D
var shadow_plane: MeshInstance3D
var shadow_mat: ShaderMaterial

const SKY_DAY_TOP := Color("#3fa9f5")
const SKY_DAY_HORIZON := Color("#cdeeff")
const SKY_DUSK_TOP := Color("#4b5fae")
const SKY_DUSK_HORIZON := Color("#ffb27a")
const SKY_NIGHT_TOP := Color("#050a1e")
const SKY_NIGHT_HORIZON := Color("#17224a")

func setup(env_node: WorldEnvironment, material: ProceduralSkyMaterial, sun_light: DirectionalLight3D, ground: Color, player: Node3D) -> void:
	world_env = env_node
	sky_mat = material
	sun = sun_light
	ground_bottom = ground
	viewer = player
	var low := Graphics.is_low()

	moon_light = DirectionalLight3D.new()
	moon_light.light_color = Color("#9db4ff")
	moon_light.light_energy = 0.0
	moon_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	add_child(moon_light)

	if SUN_SHADOWS and not low:
		sun.shadow_enabled = true
		# 22.2: ONE shadow pass over 55 m (was 2 passes over 80 m): the two passes drew the near geometry twice
		# and cost about 40 % of all draw calls / triangles in the Xvfb Mobile-renderer test
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 55.0
		sun.shadow_bias = 0.06
		sun.shadow_normal_bias = 1.2
		sun.shadow_blur = 1.4

	_build_stars()
	_build_moon()
	_build_clouds(6 if low else 12)
	_build_cloud_shadows()
	_apply(_clock())

func _clock() -> float:
	if override_time >= 0.0:
		return override_time
	return fposmod(Time.get_unix_time_from_system() / CYCLE_SECONDS, 1.0)

func _process(delta: float) -> void:
	_apply(_clock())
	_drift(delta)
	var cam := get_viewport().get_camera_3d()
	if cam:
		if stars:
			stars.global_position = cam.global_position
		if moon:
			moon.global_position = cam.global_position + _moon_dir() * 420.0
			moon.look_at(cam.global_position, Vector3.UP)

# --------------------------------------------------------------------------- time of day

static func sun_dir_of(time: float) -> Vector3:
	# direction FROM the world TO the sun: east at 6:00, overhead at noon, west at 18:00, slightly south
	var a := (time - 0.25) * TAU
	return Vector3(cos(a) * 0.9, sin(a), -0.35).normalized()

func _sun_dir() -> Vector3:
	return sun_dir_of(t)

func _moon_dir() -> Vector3:
	return -_sun_dir()   # the moon is opposite the sun

func _apply(time: float) -> void:
	t = time
	var sd := _sun_dir()
	elevation = sd.y
	var day := smoothstep(0.02, 0.38, elevation)          # 1 = full day
	var night := smoothstep(-0.02, -0.28, elevation)      # 1 = full night
	var dusk := clampf(1.0 - day - night, 0.0, 1.0)       # red band around sunrise / sunset

	# lights: the sun points from sd to the origin, so its -Z axis looks along -sd
	sun.look_at_from_position(Vector3.ZERO, -sd, Vector3.UP)
	sun.light_energy = clampf(elevation * 4.0, 0.0, 1.0) * 1.0
	sun.light_color = Color("#ff9d5c").lerp(Color("#fff6e6"), smoothstep(0.0, 0.45, elevation))
	var md := _moon_dir()
	moon_light.look_at_from_position(Vector3.ZERO, -md, Vector3.UP)
	moon_light.light_energy = night * 0.32

	# sky
	var top := SKY_DUSK_TOP.lerp(SKY_DAY_TOP, day).lerp(SKY_NIGHT_TOP, night)
	var hor := SKY_DUSK_HORIZON.lerp(SKY_DAY_HORIZON, day).lerp(SKY_NIGHT_HORIZON, night)
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = hor
	sky_mat.ground_horizon_color = hor
	var dark := lerpf(1.0, 0.12, night) * lerpf(0.75, 1.0, day + night)
	sky_mat.ground_bottom_color = ground_bottom * dark
	var env := world_env.environment
	env.fog_light_color = hor
	env.ambient_light_color = Color.WHITE.lerp(Color("#7f95d6"), night).lerp(Color("#ffd9c0"), dusk * 0.6)
	env.ambient_light_energy = lerpf(0.5, 0.3, night)

	# stars / moon
	if stars:
		(stars.material_override as ShaderMaterial).set_shader_parameter("strength", night)
		stars.visible = night > 0.01
	if moon:
		moon.visible = night > 0.05
		(moon.material_override as ShaderMaterial).set_shader_parameter("strength", night)

	# clouds
	var tint := Color(0.72, 0.5, 0.45).lerp(Color.WHITE, day).lerp(Color(0.13, 0.16, 0.27), night)
	tint = tint.lerp(Color("#ffb890"), dusk * 0.35)
	var alpha := lerpf(0.95, 0.75, night)
	for m: StandardMaterial3D in cloud_mats:
		m.albedo_color = Color(tint.r, tint.g, tint.b, alpha)
	if shadow_mat:
		var sun_strength := clampf(elevation * 3.0, 0.0, 1.0)
		shadow_mat.set_shader_parameter("strength", 0.34 * sun_strength)
		shadow_mat.set_shader_parameter("sun_dir", sd)

# --------------------------------------------------------------------------- stars + moon

func _build_stars() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, blend_add, fog_disabled;
uniform float strength = 0.0;
varying vec3 dir;
float h(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
void vertex() { dir = VERTEX; }
void fragment() {
	vec3 d = normalize(dir);
	vec3 p = d * 70.0;
	vec3 id = floor(p);
	vec3 f = fract(p) - 0.5;
	float r = h(id);
	vec3 jitter = vec3(h(id + 1.3), h(id + 7.1), h(id + 3.7)) - 0.5;
	float star = smoothstep(0.1, 0.0, length(f - jitter * 0.6)) * step(0.955, r);
	star *= 0.65 + 0.35 * sin(TIME * (1.5 + r * 3.0) + r * 40.0);
	star *= smoothstep(-0.02, 0.18, d.y);
	ALBEDO = vec3(0.85, 0.9, 1.0) * star * strength;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var sphere := SphereMesh.new()
	sphere.radius = 600.0
	sphere.height = 1200.0
	sphere.radial_segments = 24
	sphere.rings = 12
	stars = MeshInstance3D.new()
	stars.mesh = sphere
	stars.material_override = mat
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stars.custom_aabb = AABB(Vector3(-700, -700, -700), Vector3(1400, 1400, 1400))
	add_child(stars)

func _build_moon() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;
uniform float strength = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float disc = smoothstep(0.32, 0.29, r);
	float glow = smoothstep(1.0, 0.25, r) * 0.28;
	float crater = 0.88 + 0.12 * sin(p.x * 17.0 + p.y * 9.0) * sin(p.y * 13.0 - p.x * 5.0);
	ALBEDO = (vec3(1.0, 0.97, 0.86) * disc * crater + vec3(0.55, 0.65, 1.0) * glow) * strength;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var quad := QuadMesh.new()
	quad.size = Vector2(150, 150)
	moon = MeshInstance3D.new()
	moon.mesh = quad
	moon.material_override = mat
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(moon)

# --------------------------------------------------------------------------- clouds

func _build_clouds(count: int) -> void:
	var packed := load(CLOUD_SCENE) as PackedScene
	if packed == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261214   # same cloud layout on every phone
	for i in count:
		var holder := Node3D.new()
		var model := packed.instantiate() as Node3D
		holder.add_child(model)
		model.position = Vector3(-0.5, -0.5, -0.5)   # the model sits in a 0..1 box
		add_child(holder)
		var w := rng.randf_range(80.0, 150.0)
		holder.scale = Vector3(w, rng.randf_range(26.0, 42.0), w * rng.randf_range(0.6, 1.0))
		holder.rotation.y = rng.randf() * TAU
		holder.position = Vector3(
			rng.randf_range(WORLD.position.x, WORLD.end.x),
			rng.randf_range(CLOUD_Y.x, CLOUD_Y.y),
			rng.randf_range(WORLD.position.y, WORLD.end.y))
		var meshes: Array = []
		for mi in holder.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # blend meshes would throw square shadows
			meshes.append(m)
			if cloud_mats.size() < 3:
				var base := m.mesh.surface_get_material(0) as StandardMaterial3D
				var mat := base.duplicate() as StandardMaterial3D
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				mat.emission_enabled = false
				mat.albedo_color = Color(1, 1, 1, 0.9)
				cloud_mats.append(mat)
		# all clouds share the 3 material copies (one per plane texture)
		for k in meshes.size():
			(meshes[k] as MeshInstance3D).material_override = cloud_mats[mini(k, cloud_mats.size() - 1)]
		clouds.append({"node": holder, "meshes": meshes, "speed": rng.randf_range(0.7, 1.3)})

func _drift(delta: float) -> void:
	var count := 0
	for c: Dictionary in clouds:
		var n: Node3D = c["node"]
		n.position.x += WIND.x * c["speed"] * delta
		n.position.z += WIND.y * c["speed"] * delta
		if n.position.x > WORLD.end.x:
			n.position.x -= WORLD.size.x
		if n.position.z > WORLD.end.y:
			n.position.z -= WORLD.size.y
		# fade near the edge of the drift area so a cloud never pops in or out
		var edge := minf(minf(n.position.x - WORLD.position.x, WORLD.end.x - n.position.x),
				minf(n.position.z - WORLD.position.y, WORLD.end.y - n.position.z))
		var fade := 1.0 - clampf(edge / FADE, 0.0, 1.0)
		for m: MeshInstance3D in c["meshes"]:
			m.transparency = fade
	if shadow_mat == null:
		return
	# the shadow of a cloud lands where the line from the sun through the cloud hits the ground
	var sd := _sun_dir()
	var k := 0.0 if sd.y < 0.05 else 1.0 / sd.y
	var arr_a := PackedVector4Array()
	var arr_b := PackedVector4Array()
	for c: Dictionary in clouds:
		if count >= MAX_SHADOWS:
			break
		var n: Node3D = c["node"]
		var ground := Vector2(n.position.x - sd.x * k * n.position.y, n.position.z - sd.z * k * n.position.y)
		var edge := minf(minf(n.position.x - WORLD.position.x, WORLD.end.x - n.position.x),
				minf(n.position.z - WORLD.position.y, WORLD.end.y - n.position.z))
		var fade := clampf(edge / FADE, 0.0, 1.0)
		arr_a.append(Vector4(ground.x, ground.y, n.scale.x * 0.5, n.scale.z * 0.5))
		arr_b.append(Vector4(n.rotation.y, fade, float(count) * 1.7, 0.0))
		count += 1
	while arr_a.size() < MAX_SHADOWS:
		arr_a.append(Vector4(0, 0, 0.001, 0.001))
		arr_b.append(Vector4(0, 0, 0, 0))
	shadow_mat.set_shader_parameter("clouds_a", arr_a)
	shadow_mat.set_shader_parameter("clouds_b", arr_b)

# --------------------------------------------------------------------------- cloud shadows on the ground

func _build_cloud_shadows() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float strength = 0.4;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec4 clouds_a[12];   // ground x, ground z, half width, half depth
uniform vec4 clouds_b[12];   // yaw, edge fade, noise seed
varying vec3 wpos;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float s = 0.0;
	for (int i = 0; i < 12; i++) {
		vec4 a = clouds_a[i];
		vec4 b = clouds_b[i];
		vec2 d = wpos.xz - a.xy;
		float c = cos(b.x); float sn = sin(b.x);
		d = vec2(c * d.x - sn * d.y, sn * d.x + c * d.y);
		d /= max(a.zw, vec2(0.001)) * 1.05;
		if (dot(d, d) > 1.5) continue;   // far from this cloud: skip the noise (cheap)
		float r = length(d);
		float n = noise(d * 3.0 + b.z) * 0.35 + noise(d * 7.0 - b.z) * 0.15;   // fluffy edge
		float v = 1.0 - smoothstep(0.35, 0.95, r + n - 0.25);
		s = max(s, v * b.y);
	}
	ALBEDO = vec3(0.03, 0.06, 0.14);
	ALPHA = clamp(s, 0.0, 1.0) * strength;
}
"""
	shadow_mat = ShaderMaterial.new()
	shadow_mat.shader = sh
	var quad := PlaneMesh.new()
	quad.size = Vector2(WORLD.size.x, WORLD.size.y)
	shadow_plane = MeshInstance3D.new()
	shadow_plane.mesh = quad
	shadow_plane.material_override = shadow_mat
	shadow_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow_plane.position = Vector3(WORLD.get_center().x, 0.045, WORLD.get_center().y)
	shadow_plane.extra_cull_margin = 16384.0
	add_child(shadow_plane)
