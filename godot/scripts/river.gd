extends RefCounted
# The wide river across the whole map: shape, bridge areas and meshes (used by landscape, roads, grass).
const Wind := preload("res://scripts/wind.gd")
const HALF_WATER := 13.0
const MAX_BANK := 3.0
const BRIDGES := [-90.0, -8.9, 100.0]
const BRIDGE_HALF := 16.0
const BRIDGE_WIDTH := 6.0
# river centre (z) at each bridge: the decks and road ends are laid out round these
const AT_BRIDGE := [-106.6, -103.4, -101.5]

# Wave vectors are (direction.x, direction.z, amplitude, wave number).
# Both directions are unit vectors. The clock wraps at a common period.
const WAVE_A := Vector4(0.96, 0.28, 0.055, 0.92)
const WAVE_B := Vector4(-0.6, 0.8, 0.032, 1.55)
const RATE_A := 2.0
const RATE_B := 3.0
const CHOP := 0.55
const WATER_LEVEL := 0.112
const EDGE_LEVEL := 0.014
const GRID := 1.0
const ROWS := 26
const WATER_META := "roxs_water_material"
const WAKE_COUNT := 32

# One shared opaque, double-sided mesh for every reed clump.
# UV.y measures blade height, independent of instance rotation and scale.
const REED_SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
""" + Wind.VEGETATION_WIND + """
uniform vec3 root_colour : source_color = vec3(0.18, 0.31, 0.10);
uniform vec3 tip_colour : source_color = vec3(0.68, 0.78, 0.28);
varying float blade_height;
varying float blade_tone;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	blade_height = UV.y;
	blade_tone = UV.x;
	float bend = UV.y * UV.y;
	float height = length(MODEL_MATRIX[1].xyz);
	vec3 push = vegetation_wind(wp, MODEL_MATRIX[3].xz, TIME);
	push *= bend * height * 0.19;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * push;
}

void fragment() {
	vec3 green = mix(root_colour, tip_colour, blade_height);
	ALBEDO = green * (0.78 + 0.22 * blade_tone);
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
"""

static var _reed_mesh: ArrayMesh

const WATER_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

// Water optics inspired by Aureliengmz/clearwater (MIT license).
// Analytic river waves and procedural shading; no FFT, screen reads,
// reflection viewport, depth texture or floating-point render targets.
uniform vec4 wave_a;
uniform vec4 wave_b;
uniform float rate_a;
uniform float rate_b;
uniform float chop;
uniform float wave_time = 0.0;
uniform vec3 sky_top : source_color = vec3(0.247, 0.663, 0.961);
uniform vec3 sky_horizon : source_color = vec3(0.804, 0.933, 1.0);
uniform vec3 sun_direction = vec3(0.32, 0.77, 0.55);
uniform vec3 sun_tint : source_color = vec3(1.0, 0.955, 0.84);
uniform float daylight = 1.0;
uniform float night_glow = 0.0;
// World XZ, inverse squared radius, fading disturbance strength.
// Keep the array capacity in sync with WAKE_COUNT.
uniform vec4 wake_points[32];
uniform int wake_count = 0;
uniform float half_water = 13.0;
uniform vec3 shore_colour : source_color = vec3(0.55, 0.91, 0.87);
uniform vec3 mid_colour : source_color = vec3(0.075, 0.62, 0.76);
uniform vec3 deep_colour : source_color = vec3(0.018, 0.18, 0.40);
uniform vec3 foam_colour : source_color = vec3(0.91, 0.98, 1.0);

varying vec3 water_position;
varying vec3 wave_normal;
varying vec3 bed_transmission;
varying float shallow;
varying float crest_height;
varying float wake_energy;

vec3 gerstner(vec2 p, vec4 w, float rate, float weight) {
	float phase = dot(p, w.xy) * w.w - rate * wave_time;
	float a = w.z * weight;
	vec2 horizontal = w.xy * (chop * a * cos(phase));
	return vec3(horizontal.x, a * sin(phase), horizontal.y);
}

void vertex() {
	vec2 p = VERTEX.xz;
	float weight = UV.y;
	vec3 a = gerstner(p, wave_a, rate_a, weight);
	vec3 b = gerstner(p, wave_b, rate_b, weight);
	VERTEX += a + b;

	// The horizontal Gerstner components already contain cos(phase).
	vec2 slope = (a.xz * wave_a.w + b.xz * wave_b.w) / chop;
	wave_normal = normalize(vec3(-slope.x, 1.0, -slope.y));
	water_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

	// Only positive wave displacement lights the crests. The original
	// amplitude mask naturally suppresses them beneath bridge decks.
	crest_height = (a.y + b.y) / max(wave_a.z + wave_b.z, 0.001);
	wake_energy = 0.0;
	if (night_glow > 0.0 && wake_count > 0) {
		// Evaluate the short wake history on the metre grid rather than
		// looping over samples for every screen pixel on mobile.
		for (int i = 0; i < 32; i++) {
			if (i >= wake_count) {
				break;
			}
			vec4 trail = wake_points[i];
			vec2 offset = water_position.xz - trail.xy;
			float falloff = max(0.0, 1.0 - dot(offset, offset) * trail.z);
			wake_energy = max(wake_energy, falloff * falloff * trail.w);
		}
	}

	// UV.x is zero at either bank and one along the river centre.
	// Keep optical depth independent of wave damping under bridges.
	float optical_depth = 0.05 + 7.5 * smoothstep(0.0, 0.95, UV.x);
	bed_transmission = exp(-vec3(1.25, 0.48, 0.28) * optical_depth);
	shallow = 1.0 - smoothstep(0.08, 0.52, UV.x);
}

void fragment() {
	vec2 p = water_position.xz;
	float t = wave_time;

	// Two crossing, scrolling capillary ripple fields.
	vec2 ripple = vec2(
		sin(dot(p, vec2(5.7, 2.3)) - 4.0 * t),
		cos(dot(p, vec2(-3.1, 7.4)) + 5.0 * t)
	);
	float detail = 1.0 - smoothstep(22.0, 75.0,
		length(CAMERA_POSITION_WORLD - water_position));
	vec3 n = normalize(wave_normal + vec3(ripple.x, 0.0, ripple.y)
		* (0.043 * detail));
	vec3 v = normalize(CAMERA_POSITION_WORLD - water_position);
	vec3 reflected = reflect(-v, n);

	float grazing = 1.0 - clamp(dot(n, v), 0.0, 1.0);
	float g2 = grazing * grazing;
	float fresnel = 0.025 + 0.975 * g2 * g2 * grazing;
	vec3 sky = mix(sky_horizon, sky_top,
		smoothstep(0.0, 0.88, max(reflected.y, 0.0)));

	// Interpolated bank distance follows every bend and mesh section.
	float bank_distance = UV.x * half_water;
	float depth_fade = smoothstep(0.18, 0.88, UV.x);
	vec3 body_colour = mix(mid_colour, deep_colour, depth_fade);

	// Virtual bed transmission keeps the shoreline clear and turquoise
	// while the deeper channel absorbs the lighter colours.
	vec3 water = mix(body_colour, shore_colour, bed_transmission);

	// Thin moving interference lines only illuminate the shallow bed.
	float caustic = abs(
		sin(dot(p, vec2(2.6, 1.7)) + t + ripple.x * 0.38)
		+ cos(dot(p, vec2(-1.8, 3.1)) - 2.0 * t + ripple.y * 0.34)
	);
	float lines = 1.0 - smoothstep(0.015, 0.115, caustic);
	water += vec3(0.12, 0.23, 0.20) * lines * shallow * detail;

	// A soft foam fringe hugs both banks. Reuse the animated ripple
	// fields to break up the edge without extra textures or draw calls.
	float foam_motion = (ripple.x * 0.075 + ripple.y * 0.045) * detail;
	float foam_width = 0.46 + foam_motion;
	float foam = 1.0 - smoothstep(0.035, foam_width, bank_distance);
	float foam_fringe = 1.0 - smoothstep(0.12, 0.85 + foam_motion, bank_distance);
	float foam_pattern = 0.5 + 0.25 * (ripple.x + ripple.y);
	foam = clamp(foam * 0.78 + foam_fringe * foam_pattern * 0.24 * detail, 0.0, 1.0);

	float water_light = mix(0.13, 1.0, daylight);
	water *= water_light;

	float alignment = max(dot(reflected, sun_direction), 0.0);
	float glint = pow(alignment, 256.0);
	vec3 colour = mix(water, sky, fresnel);
	colour += sun_tint * glint * 2.4 * daylight;
	colour = mix(colour, foam_colour * water_light, foam);

	// Bioluminescence is additive in this unshaded water pass. Reuse
	// the moving ripple, caustic and foam fields; no extra draw or texture.
	if (night_glow > 0.0) {
		float shimmer = mix(0.58, 0.30 + 0.70 * foam_pattern, detail);
		float sparks = lines * detail;
		float crest = smoothstep(0.30, 0.83,
			crest_height + foam_motion * 0.55);
		float wash = 1.0 - smoothstep(0.08, 1.25 + foam_motion * 2.0,
			bank_distance);
		float shore = foam * 0.48 + wash * (0.18 + 0.32 * shimmer);
		float wake = smoothstep(0.015, 0.75, wake_energy);
		float glow = crest * (0.20 + 0.42 * shimmer)
			+ shore * (0.55 + 0.45 * shimmer)
			+ wake * (0.48 + 0.55 * shimmer);
		glow += sparks * (crest * 0.19 + wash * 0.16 + wake * 0.35);
		glow = min(glow, 1.35) * night_glow;
		colour += vec3(0.008, 0.78, 0.67) * glow;
		colour += vec3(0.055, 0.16, 0.24) * glow * glow;
	}
	ALBEDO = colour;
}
"""

static func water_material(parent: Node3D) -> ShaderMaterial:
	if parent.has_meta(WATER_META):
		return parent.get_meta(WATER_META) as ShaderMaterial
	var shader := Shader.new()
	shader.code = WATER_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("wave_a", WAVE_A)
	mat.set_shader_parameter("wave_b", WAVE_B)
	mat.set_shader_parameter("rate_a", RATE_A)
	mat.set_shader_parameter("rate_b", RATE_B)
	mat.set_shader_parameter("chop", CHOP)
	mat.set_shader_parameter("half_water", HALF_WATER)
	parent.set_meta(WATER_META, mat)
	return mat

# Fade the waves and the raised central surface together. Under the
# bridge the surface is 14 mm high: above ground, below the 30 mm deck.
# The extra clearance includes a whole mesh cell and horizontal chop.
static func wave_weight(x: float, lateral: float) -> float:
	var weight := smoothstep(0.0, 2.0, HALF_WATER - absf(lateral))
	for bx: float in BRIDGES:
		var clearance := absf(x - bx) - BRIDGE_WIDTH * 0.5
		weight = minf(weight, smoothstep(1.15, 4.5, clearance))
	return weight

static func _wave(p: Vector2, w: Vector4, rate: float, clock: float, weight: float) -> Vector3:
	var direction := Vector2(w.x, w.y)
	var phase := p.dot(direction) * w.w - rate * clock
	var amplitude := w.z * weight
	var horizontal := direction * (CHOP * amplitude * cos(phase))
	return Vector3(horizontal.x, amplitude * sin(phase), horizontal.y)

# Exactly the same rest vertex, amplitude mask and Gerstner displacement
# as the indexed water mesh and its vertex shader.
static func _water_vertex(x: float, lateral: float, clock: float) -> Vector3:
	var p := Vector2(x, center(x) + lateral)
	var weight := wave_weight(x, lateral)
	var base := Vector3(x, lerpf(EDGE_LEVEL, WATER_LEVEL, weight), p.y)
	return base + _wave(p, WAVE_A, RATE_A, clock, weight) + _wave(p, WAVE_B, RATE_B, clock, weight)

# Sample the rendered triangles, not an unrelated continuous sine surface.
# The input is a rest-space location; the result includes horizontal chop.
static func surface_point(p: Vector2, clock: float, grid_left: float) -> Vector3:
	var column := floorf((p.x - grid_left) / GRID)
	var x0 := grid_left + column * GRID
	var x1 := x0 + GRID
	var u := clampf((p.x - x0) / GRID, 0.0, 1.0)
	var mid := lerpf(center(x0), center(x1), u)
	var row := clampf((p.y - mid + HALF_WATER) / GRID, 0.0, float(ROWS))
	var j := mini(floori(row), ROWS - 1)
	var v := row - float(j)
	var z0 := float(j) * GRID - HALF_WATER
	var z1 := z0 + GRID
	var a := _water_vertex(x0, z0, clock)
	var c := _water_vertex(x1, z1, clock)
	if u >= v:
		var b := _water_vertex(x1, z0, clock)
		return a * (1.0 - u) + b * (u - v) + c * v
	var d := _water_vertex(x0, z1, clock)
	return a * (1.0 - v) + c * u + d * (v - u)

# Nearly straight between the bridges (roads and lawns are close), winding freely outside them.
static func center(x: float) -> float:
	if x < BRIDGES[0]:
		var d: float = BRIDGES[0] - x
		return _to_sea(AT_BRIDGE[0] + 24.0 * sin(d / 30.0), x)
	if x > BRIDGES[2]:
		# bends south only here: the stadium is close on the north side
		var d: float = x - BRIDGES[2]
		return _to_sea(AT_BRIDGE[2] + 18.0 * pow(sin(d / 40.0), 2.0), x)
	var i := 0 if x < BRIDGES[1] else 1
	var t: float = (x - BRIDGES[i]) / (BRIDGES[i + 1] - BRIDGES[i])
	var bend := 0.0 if i == 0 else 2.0 * pow(sin(t * PI), 2.0)
	return lerpf(AT_BRIDGE[i], AT_BRIDGE[i + 1], smoothstep(0.0, 1.0, t)) + bend

# past the last maps both ends swing round the world and run into the south sea
static func _to_sea(z: float, x: float) -> float:
	return lerpf(z, 175.0, smoothstep(190.0, 400.0, absf(x)))

static func on_water(p: Vector2, margin := 0.0) -> bool:
	return absf(p.y - center(p.x)) < HALF_WATER + margin

static func on_bridge(p: Vector2, margin := 0.0) -> bool:
	for i in BRIDGES.size():
		if absf(p.x - BRIDGES[i]) < BRIDGE_WIDTH * 0.5 + margin and absf(p.y - AT_BRIDGE[i]) < BRIDGE_HALF + margin:
			return true
	return false

# Five tapered blades, each with a middle bend and a pointed tip.
# Fifteen triangles per clump; no transparency, textures or physics.
static func _reed_resources() -> void:
	if _reed_mesh != null:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var angle := float(i) * 2.399963
		var outward := Vector3(cos(angle), 0.0, sin(angle))
		var across := Vector3(-outward.z, 0.0, outward.x)
		var root := outward * (0.035 + float(i) * 0.027)
		var height := 1.0 - float(i) * 0.085
		var spread := 0.055 + float(i) * 0.055
		var width := 0.033 + float(i % 3) * 0.006
		var middle := root + Vector3.UP * height * 0.56 + outward * spread * 0.24
		var tip := root + Vector3.UP * height + outward * spread
		var vertices := PackedVector3Array([
			root - across * width,
			root + across * width,
			middle - across * width * 0.76,
			middle + across * width * 0.76,
			tip
		])
		var heights := PackedFloat32Array([0.0, 0.0, 0.56, 0.56, 1.0])
		var normal := (outward + Vector3.UP * 0.4).normalized()
		var tone := 0.25 * float(i)
		for j in 5:
			st.set_normal(normal)
			st.set_uv(Vector2(tone, heights[j]))
			st.add_vertex(vertices[j])
		var start := i * 5
		for index: int in [0, 2, 1, 1, 2, 3, 2, 4, 3]:
			st.add_index(start + index)
	_reed_mesh = st.commit()
	var shader := Shader.new()
	shader.code = REED_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("root_colour", Color("#49632a"))
	mat.set_shader_parameter("tip_colour", Color("#b2c75b"))
	Wind.bind_vegetation(mat)
	_reed_mesh.surface_set_material(0, mat)

# Deterministic patches on both sand strips. Each batch is local to its
# river section so distant banks can be culled without updating instances.
static func add_reeds(parent: Node3D, left: float, right: float, low: bool) -> void:
	if right <= left:
		return
	_reed_resources()
	var batch_left := left
	while batch_left < right:
		var batch_right := minf(batch_left + 48.0, right)
		var mid_x := (batch_left + batch_right) * 0.5
		var origin := Vector3(mid_x, 0.0, center(mid_x))
		var transforms: Array[Transform3D] = []
		for side: float in [-1.0, 1.0]:
			# Absolute metre slots keep placement independent of river
			# section boundaries and the order in which sections load.
			for slot in range(floori(batch_left), ceili(batch_right)):
				var rng := RandomNumberGenerator.new()
				rng.seed = hash(Vector2i(slot, int(side) * 6827))
				var x := float(slot) + rng.randf_range(0.08, 0.92)
				if x < batch_left or x >= batch_right:
					continue
				var patch := sin(x * 0.23 + side * 1.4) + 0.5 * sin(x * 0.61 - side)
				if patch < -0.65 or rng.randf() < 0.12:
					continue
				var count := 1 if low else rng.randi_range(1, 3)
				for j in count:
					var rx := x
					if j > 0:
						rx = clampf(x + rng.randf_range(-0.38, 0.38), float(slot) + 0.02, float(slot) + 0.98)
					var offset := rng.randf_range(0.20, 1.35)
					var p := Vector2(rx, center(rx) + side * (HALF_WATER + offset))
					# Includes rail posts, the width of the clump and its
					# maximum shader displacement during a gust.
					if on_bridge(p, 1.6):
						continue
					var height := rng.randf_range(0.72, 1.45)
					var width := rng.randf_range(0.78, 1.22)
					var yaw := rng.randf_range(0.0, TAU)
					var basis := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(width, height, width))
					var pos := Vector3(p.x, -0.025, p.y) - origin
					transforms.append(Transform3D(basis, pos))
		if not transforms.is_empty():
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = _reed_mesh
			mm.instance_count = transforms.size()
			for i in transforms.size():
				mm.set_instance_transform(i, transforms[i])
			var reeds := MultiMeshInstance3D.new()
			reeds.multimesh = mm
			reeds.position = origin
			reeds.extra_cull_margin = 0.8
			reeds.visibility_range_end = 80.0 if low else 120.0
			reeds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(reeds)
		batch_left = batch_right

# Shared indexed vertices keep the cost of a one-metre wave grid modest.
# Each section has one opaque water draw and one simple sand draw.
static func build(parent: Node3D, left: float, right: float) -> void:
	if right <= left:
		return
	var water := SurfaceTool.new()
	var sand := SurfaceTool.new()
	water.begin(Mesh.PRIMITIVE_TRIANGLES)
	sand.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := ceili((right - left) / GRID)
	var stride := ROWS + 1
	for i in range(columns + 1):
		var x := minf(left + float(i) * GRID, right)
		var mid := center(x)
		for j in range(stride):
			var lateral := float(j) * GRID - HALF_WATER
			var weight := wave_weight(x, lateral)
			var y := lerpf(EDGE_LEVEL, WATER_LEVEL, weight)
			water.set_uv(Vector2(1.0 - absf(lateral) / HALF_WATER, weight))
			water.set_normal(Vector3.UP)
			water.add_vertex(Vector3(x, y, mid + lateral))
			if i > 0 and j > 0:
				var a := (i - 1) * stride + j - 1
				var b := i * stride + j - 1
				water.add_index(a)
				water.add_index(b)
				water.add_index(b + 1)
				water.add_index(a)
				water.add_index(b + 1)
				water.add_index(a + 1)
		for side: float in [-1.0, 1.0]:
			sand.set_normal(Vector3.UP)
			sand.add_vertex(Vector3(x, 0.006, mid + side * (HALF_WATER + MAX_BANK)))
			sand.set_normal(Vector3.UP)
			sand.add_vertex(Vector3(x, 0.008, mid + side * (HALF_WATER - 0.12)))
		if i > 0:
			for offset: int in [0, 2]:
				var first := (i - 1) * 4 + offset
				sand.add_index(first)
				sand.add_index(first + 4)
				sand.add_index(first + 5)
				sand.add_index(first)
				sand.add_index(first + 5)
				sand.add_index(first + 1)

	var bank_mat := StandardMaterial3D.new()
	bank_mat.albedo_color = Color("#d9c58b")
	bank_mat.roughness = 1.0
	bank_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bank := MeshInstance3D.new()
	bank.mesh = sand.commit()
	bank.material_override = bank_mat
	bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(bank)

	var surface := MeshInstance3D.new()
	surface.mesh = water.commit()
	surface.material_override = water_material(parent)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.extra_cull_margin = 0.25
	parent.add_child(surface)

static func draw_map(canvas: CanvasItem, world_rect: Rect2, screen_rect: Rect2) -> void:
	var k := screen_rect.size / world_rect.size
	var points := PackedVector2Array()
	var x := world_rect.position.x
	while x <= world_rect.end.x:
		var z := center(x)
		if z >= world_rect.position.y and z <= world_rect.end.y:
			points.append(screen_rect.position + (Vector2(x, z) - world_rect.position) * k)
		x += 8.0
	if points.size() > 1:
		canvas.draw_polyline(points, Color("#3d9bd9"), maxf(2.0, HALF_WATER * 2.0 * k.y))
