extends RefCounted
# 14.2 + 14.3 - the big oak's look (assets/models/oak_tree.glb: one scanned mesh with baked vertex colours).
# Port of the web "big meadow tree" commit (3f1d413): the leaves are painted in green / pink / yellow patches
# (the web formula on the model position, soft edges here), brighter at the top and darker inside the crown,
# like the small trees. The scan's own light and shade (vertex colour brightness) is kept, so the leaves keep
# their depth. Bark and branches (the not-green vertices) keep their own colour.
# The crown follows the same travelling wind and gusts as the other trees.
# The lower trunk stays planted. Meadow sets `day_tint` for day / night.

const Wind := preload("res://scripts/wind.gd")
const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
""" + Wind.VEGETATION_WIND + """
uniform vec3 day_tint : source_color = vec3(1.0);
uniform vec3 green_tone : source_color = vec3(0.50, 0.76, 0.24);
uniform vec3 pink_tone : source_color = vec3(0.98, 0.62, 0.78);
uniform vec3 yellow_tone : source_color = vec3(0.97, 0.83, 0.30);
uniform float crown_low = -0.4;     // model y of the lowest / highest leaf (height shading)
uniform float crown_high = 13.2;
uniform float wind_amp = 1.0;
varying vec3 tone;
void vertex() {
	vec3 c = COLOR.rgb;                                   // the scan's colour (sRGB)
	float leaf = smoothstep(-0.01, 0.025, c.g - max(c.r * 0.98, c.b));   // 1 = green leaf vertex, 0 = bark / dark
	float lum = clamp(dot(c, vec3(0.3, 0.6, 0.1)) * 3.2, 0.15, 1.25);
	// patches (web: nz < -0.9 pink, nz > 1.0 yellow, else green), soft edges
	float nz = sin(VERTEX.x * 0.9 + 1.3) + sin(VERTEX.z * 0.8) + sin(VERTEX.y * 0.5 + 2.1) * 0.8;
	float pink = 1.0 - smoothstep(-1.1, -0.7, nz);
	float yellow = smoothstep(0.8, 1.2, nz);
	vec3 patch = mix(mix(green_tone, pink_tone, pink), yellow_tone, yellow);
	float hh = clamp((VERTEX.y - crown_low) / (crown_high - crown_low), 0.0, 1.0);
	float shade = 0.45 + 0.55 * pow(hh, 0.7);
	vec3 leaf_col = patch * lum * shade + vec3(0.02, 0.016, 0.008);
	tone = mix(pow(c, vec3(2.2)), leaf_col, leaf);
	// Bend upper branches with the crown; give foliage a little more travel.
	// Use the undeformed model position for all colour and height masks.
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float bend = smoothstep(0.18, 1.0, hh);
	vec3 push = vegetation_wind(wp, MODEL_MATRIX[3].xz, TIME);
	push *= wind_amp * bend * (0.27 + 0.15 * leaf);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * push;
}
void fragment() {
	ALBEDO = tone * day_tint;
}
"""

static func material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	# colours are set from code: the phone renderer only converts sRGB colours that are passed in like this
	mat.set_shader_parameter("green_tone", Color("#7fc23d"))
	mat.set_shader_parameter("pink_tone", Color("#f99fc7"))
	mat.set_shader_parameter("yellow_tone", Color("#f7d44c"))
	mat.set_shader_parameter("day_tint", Color.WHITE)
	Wind.bind_vegetation(mat)
	return mat
