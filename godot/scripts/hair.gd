extends RefCounted
# Step 4.2 - hair styles exported from the web game (web/export_godot_hair.py).
# Geometry is in head-local units. "" = default: girl -> long waves, boy -> "m1".

const DIR := "res://assets/hair/"
const STYLES := ["", "m1", "f0", "f1", "f3", "f4", "f5", "f6", "f8", "rb"]
const NAMES := {"": "Default", "m1": "Sleek Cut", "f0": "Long Waves", "f1": "Curly Updo", "f3": "Extra Long",
	"f4": "Twin Tails", "f5": "Curly Bob", "f6": "Long Straight", "f8": "Bob", "rb": "Braids"}
# 0 = the style's own colour
const COLORS := [0, 0x141218, 0x35221b, 0x6b4423, 0xc9a24d, 0xb5382a, 0xe879a8, 0xd5d8de, 0x2c5fa8]

static func color(hex: int) -> Color:
	return Color(((hex & 0xffffff) << 8) | 0xff)

static func build(style: String, color_hex: int, female: bool) -> MeshInstance3D:
	var id := style if NAMES.has(style) else ""
	if id == "":
		id = "girl_default" if female else "m1"
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + id + ".json"))

	var p := Marshalls.base64_to_raw(d["p"])
	var verts := PackedVector3Array()
	verts.resize(p.size() / 6)
	for i in verts.size():
		verts[i] = Vector3(p.decode_s16(i * 6), p.decode_s16(i * 6 + 2), p.decode_s16(i * 6 + 4)) / 8000.0
	var raw := Marshalls.base64_to_raw(d["i"])
	var index := PackedInt32Array()
	index.resize(raw.size() / 2)
	for i in range(0, index.size(), 3):   # reversed: Godot front faces are clockwise
		index[i] = raw.decode_u16(i * 2)
		index[i + 1] = raw.decode_u16(i * 2 + 4)
		index[i + 2] = raw.decode_u16(i * 2 + 2)

	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = float(d.get("rough", 0.65))
	mat.metallic = float(d.get("met", 0.0))

	var colors := PackedColorArray()
	if d.has("c"):   # baked root-to-tip shade (multiplies the hair colour)
		var c := Marshalls.base64_to_raw(d["c"])
		colors.resize(verts.size())
		for i in verts.size():
			colors[i] = Color(c[i * 3] / 255.0, c[i * 3 + 1] / 255.0, c[i * 3 + 2] / 255.0)
		mat.albedo_color = color(color_hex if color_hex else (0x5a3a26 if female else int(d.get("col", 0x1b1a1f))))
		mat.vertex_color_use_as_albedo = true
	elif d.has("t"):   # girl default: white-to-pink, or one chosen colour
		var t := Marshalls.base64_to_raw(d["t"])
		var top := color(color_hex if color_hex else 0xf4f1f3).srgb_to_linear()
		var tip := color(color_hex if color_hex else 0xeeb4c4).srgb_to_linear()
		colors.resize(verts.size())
		for i in verts.size():
			colors[i] = top.lerp(tip, t[i] / 255.0)
		mat.vertex_color_use_as_albedo = true
	else:
		mat.albedo_color = color(color_hex if color_hex else (0x5a3a26 if female else int(d.get("col", 0x1b1a1f))))

	# Reshape once, before generating normals. Keep the original topology,
	# texture coordinates, authored colours and individual style silhouettes.
	var shaded := not colors.is_empty()
	mat.vertex_color_use_as_albedo = true
	mat.metallic = 0.0
	mat.metallic_specular = 0.32
	mat.roughness = clampf(mat.roughness, 0.46, 0.69)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var uv := Marshalls.base64_to_raw(d["u"]) if d.has("u") else PackedByteArray()
	for i in verts.size():
		var point := verts[i]
		var crown := smoothstep(0.05, 0.65, point.y)
		var lower := smoothstep(0.38, 1.05, -point.y)
		var back := 1.0 - smoothstep(-0.25, 0.32, point.z)
		var sides := smoothstep(0.32, 0.65, absf(point.x))
		# Add restrained volume at the crown and soften the transition
		# from the skull to the longer locks.
		point.x *= 1.0 + 0.022 * crown + 0.023 * lower * sides
		point.y += 0.025 * crown
		point.z *= 1.0 + 0.018 * crown
		point.z -= 0.075 * lower * back
		# Protect front-facing locks from sinking into the face.
		var fringe := smoothstep(0.3, 0.58, point.z)
		fringe *= 1.0 - smoothstep(0.48, 0.72, absf(point.x))
		fringe *= 1.0 - smoothstep(0.34, 0.65, absf(point.y))
		point.z += 0.018 * fringe
		verts[i] = point

		# Baked diffuse variation requires no extra material pass or shader.
		var base := colors[i] if shaded else Color.WHITE
		var root_shadow := 1.0 - smoothstep(-0.2, 0.55, point.y)
		var highlight := exp(-pow((point.y - 0.34) * 4.6, 2.0))
		var variation := 0.018 * sin(point.x * 21.0 + point.z * 9.0)
		var tone := clampf(0.965 - 0.105 * root_shadow + 0.065 * highlight + variation, 0.8, 1.0)
		st.set_color(Color(base.r * tone, base.g * tone, base.b * tone, base.a))
		if not uv.is_empty():   # web textures are flipped vertically
			st.set_uv(Vector2(uv.decode_u16(i * 4) / 65535.0, 1.0 - uv.decode_u16(i * 4 + 2) / 65535.0))
		st.add_vertex(verts[i])
	for i in index:
		st.add_index(i)
	st.generate_normals()
	if d.has("tex"):
		mat.albedo_texture = load(DIR + str(d["tex"]))

	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	mesh.material_override = mat
	return mesh
