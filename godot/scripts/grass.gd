extends Node3D
# Web "tall meadow grass" (worker/public/index.html, grass()), the 14.1 way: NOTHING follows the player.
# Big grass and small grass are tufts of 5 thin blades in fixed blocks over the lawn, all built once when
# the map is built (the same few random tuft sets are shared by every block, so it costs no memory). Only
# the blocks near the player are shown (switching a block on or off is free), and a tuft shrinks away over
# the last metres of its layer's range, so nothing pops. The range is FIXED (never grows with height: that
# made the screen stutter going up and down). From high up the whole-lawn far grass (grass_far.gd, up to 210 m)
# is what you see. A mask image made from allowed(x, z) (metres) keeps tufts off floors, paths and soil.
# Use: Grass.add(map, Rect2(x0, z0, w, d), func(x, z): return ...)

const Graphics := preload("res://scripts/graphics.gd")
const UNIT := 1.8 / 5.25
const MASK := 256
const Roads := preload("res://scripts/roads.gd")
const FarGrass := preload("res://scripts/grass_far.gd")
const SAME_FLOOR := 14.0   # near grass only on my own floor level (m), like the far grass hole

const SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec4 base_color : source_color = vec4(0.17, 0.29, 0.07, 1.0);
uniform vec4 tip_color : source_color = vec4(0.44, 0.59, 0.19, 1.0);
uniform sampler2D mask : filter_nearest, repeat_disable;
uniform vec4 area;       // the lawn (x, z, w, d) in map space
uniform vec2 origin;     // where the map sits in the world (x, z)
uniform vec2 center;     // the player (world x, z): only used to fade the tufts at the end of the range
uniform vec2 fade;       // metres: tufts start to shrink / are gone
uniform float height_mul = 1.0;   // 1.0 = big grass, ~0.45 = small grass
uniform float wind_amp = 1.0;
varying float up;
void vertex() {
	vec2 w = MODEL_MATRIX[3].xz + INSTANCE_CUSTOM.xy;   // world position of this tuft: the block + its own spot
	vec2 uv = (w - origin - area.xy) / area.zw;
	float keep = 0.0;
	if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
		keep = step(0.5, textureLod(mask, uv, 0.0).r);
	}
	float k = keep * (0.65 + INSTANCE_CUSTOM.z * 0.7) * (1.0 - smoothstep(fade.x, fade.y, distance(w, center)));
	up = clamp(VERTEX.y / 0.34, 0.0, 1.0);
	float h = VERTEX.y;
	vec3 p = VERTEX * k;
	float a = INSTANCE_CUSTOM.z * 6.283;
	p.xz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p.xz;
	float sway = sin(TIME * 2.0 + w.x * 0.72 + w.y * 0.58) * 0.28 + sin(TIME * 3.7 + w.x * 2.0) * 0.09;
	float gust = 0.6 + 0.4 * sin(TIME * 0.7 + w.x * 0.11 - w.y * 0.07);
	p.x += sway * gust * h * h * k * wind_amp / 0.22;
	p.y *= height_mul;
	p.xz += INSTANCE_CUSTOM.xy;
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


# one near layer: block size (m), tufts per m2, range (m), height, colours, wind
func _layers() -> Array:
	var low := Graphics.is_low()
	return [
		{"name": "big", "block": 8.0, "density": 11.0 if low else 15.0, "range": 11.0 if low else 15.0, "height": 1.0, "base": "#2c4a12", "tip": "#76a030", "wind": 1.0, "seed": 41},
		{"name": "small", "block": 6.0, "density": 18.0 if low else 27.0, "range": 7.0 if low else 9.0, "height": 0.45, "base": "#3a5f1a", "tip": "#93bd3e", "wind": 0.7, "seed": 77},
	]

var world: Node
var lawn := Rect2()
var materials: Array = []     # one per layer
var blocks: Array = []        # {node, x, z (map space, centre), layer, reach}
var _last := Vector2(1e9, 1e9)
var _tuft: ArrayMesh

func setup(area: Rect2, tex: Texture2D, img: Image) -> void:
	lawn = area
	_tuft = _tuft_mesh()
	var layers := _layers()
	for li in layers.size():
		var L: Dictionary = layers[li]
		var shader := Shader.new()
		shader.code = SHADER
		var mat := ShaderMaterial.new()
		mat.shader = shader
		# set from code: the phone renderer only converts sRGB colours that are passed in like this
		mat.set_shader_parameter("base_color", Color(str(L["base"])))
		mat.set_shader_parameter("tip_color", Color(str(L["tip"])))
		mat.set_shader_parameter("mask", tex)
		mat.set_shader_parameter("area", Vector4(area.position.x, area.position.y, area.size.x, area.size.y))
		mat.set_shader_parameter("height_mul", float(L["height"]))
		mat.set_shader_parameter("wind_amp", float(L["wind"]))
		mat.set_shader_parameter("fade", Vector2(float(L["range"]) * 0.72, float(L["range"])))
		materials.append(mat)
		_build_layer(li, L, img)

# 4 shared random tuft sets (positions inside one block); every block of the layer reuses one of them
func _variants(L: Dictionary) -> Array:
	var block := float(L["block"])
	var n := int(round(float(L["density"]) * block * block))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(L["seed"])
	var out := []
	for v in 4:
		var buf := PackedFloat32Array()
		buf.resize(n * 16)
		for i in n:
			var o := i * 16
			buf[o] = 1.0
			buf[o + 5] = 1.0
			buf[o + 10] = 1.0   # identity transform (12 floats), then the custom data:
			buf[o + 12] = rng.randf() * block
			buf[o + 13] = rng.randf() * block
			buf[o + 14] = rng.randf()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _tuft
		mm.instance_count = n
		mm.buffer = buf
		mm.custom_aabb = AABB(Vector3(-1.0, -0.5, -1.0), Vector3(block + 2.0, 3.0, block + 2.0))   # blades move in the shader
		out.append(mm)
	return out

func _build_layer(li: int, L: Dictionary, img: Image) -> void:
	var block := float(L["block"])
	var variants := _variants(L)
	var w := img.get_width()
	var h := img.get_height()
	var nx := ceili(lawn.size.x / block)
	var nz := ceili(lawn.size.y / block)
	for bz in nz:
		for bx in nx:
			var x0 := lawn.position.x + bx * block
			var z0 := lawn.position.y + bz * block
			if not _has_grass(img, w, h, x0, z0, block):
				continue
			var inst := MultiMeshInstance3D.new()
			inst.multimesh = variants[(bx * 7 + bz * 13) & 3]
			inst.material_override = materials[li]
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			inst.position = Vector3(x0, 0.0, z0)
			inst.visible = false
			add_child(inst)
			blocks.append({"node": inst, "x": x0 + block * 0.5, "z": z0 + block * 0.5, "reach": float(L["range"]) + block * 0.71})

# is any mask pixel of this block white?
func _has_grass(img: Image, w: int, h: int, x0: float, z0: float, block: float) -> bool:
	var px0 := clampi(int((x0 - lawn.position.x) / lawn.size.x * w), 0, w - 1)
	var px1 := clampi(int((x0 + block - lawn.position.x) / lawn.size.x * w), 0, w - 1)
	var py0 := clampi(int((z0 - lawn.position.y) / lawn.size.y * h), 0, h - 1)
	var py1 := clampi(int((z0 + block - lawn.position.y) / lawn.size.y * h), 0, h - 1)
	for py in range(py0, py1 + 1):
		for px in range(px0, px1 + 1):
			if img.get_pixel(px, py).r > 0.5:
				return true
	return false

static func add(map: Node3D, area: Rect2, allowed: Callable) -> void:
	var img := Image.create_empty(MASK, MASK, false, Image.FORMAT_L8)
	for j in MASK:
		for i in MASK:
			var x := area.position.x + (i + 0.5) / MASK * area.size.x
			var z := area.position.y + (j + 0.5) / MASK * area.size.y
			if allowed.call(x, z) and not Roads.on_road(Vector2(map.position.x + x, map.position.z + z)):
				img.set_pixel(i, j, Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	var g: Node3D = load("res://scripts/grass.gd").new()
	map.add_child(g)
	g.call("setup", area, tex, img)
	FarGrass.build(map, area, img, int(area.position.x * 31.0 + area.position.y * 17.0 + area.size.x))   # whole-lawn grass, built once

# 5 blades (web numbers, in web units)
func _tuft_mesh() -> ArrayMesh:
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
	if materials.is_empty():
		return
	if world == null:
		world = get_parent().get_parent()   # map -> world (holds the player)
	var player := world.get("player") as Node3D
	if player == null:
		return
	var at := player.global_position
	var map_pos := global_position
	var center := Vector2(at.x, at.z)
	for m in materials:
		m.set_shader_parameter("origin", Vector2(map_pos.x, map_pos.z))
		m.set_shader_parameter("center", center)
	# switch blocks on / off only when I have moved a few metres (no rebuild, nothing is created here)
	if center.distance_to(_last) < 2.0:
		return
	_last = center
	var local := to_local(at)
	var same_floor := absf(local.y) < SAME_FLOOR
	for b in blocks:
		var dx: float = b["x"] - local.x
		var dz: float = b["z"] - local.z
		var reach: float = b["reach"]
		var on: bool = same_floor and dx * dx + dz * dz < reach * reach
		if (b["node"] as Node3D).visible != on:
			(b["node"] as Node3D).visible = on
