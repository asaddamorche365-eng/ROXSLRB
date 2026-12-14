extends RefCounted
# 14.2 + 14.3 - the big oak's look (assets/models/oak_tree.glb: one scanned mesh with baked vertex colours).
# Port of the web "big meadow tree" commit (3f1d413): the leaves are painted in green / pink / yellow patches
# (the web formula on the model position, soft edges here), brighter at the top and darker inside the crown,
# like the small trees. The scan's own light and shade (vertex colour brightness) is kept, so the leaves keep
# their depth. Bark and branches (the not-green vertices) keep their own colour.
# Wind (14.3): only the leaves flutter, each part of the crown a little differently; the trunk, the branches
# and the tree as a whole stand still. The tree is unshaded, so meadow.gd sets `day_tint` for day / night.

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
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
	// wind: leaves flutter in place (a ripple that moves through the crown), nothing else moves
	vec3 push = vec3(
		sin(TIME * 2.3 + VERTEX.x * 1.7 + VERTEX.y * 1.1),
		sin(TIME * 1.9 + VERTEX.y * 2.1 + VERTEX.z * 1.5) * 0.6,
		cos(TIME * 2.6 + VERTEX.z * 1.9 + VERTEX.x * 0.9));
	float gust = 0.7 + 0.3 * sin(TIME * 0.8 + VERTEX.x * 0.2 - VERTEX.z * 0.15);
	VERTEX += push * 0.14 * wind_amp * gust * leaf * (0.35 + 0.65 * hh);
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
	return mat
