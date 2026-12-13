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

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var uv := Marshalls.base64_to_raw(d["u"]) if d.has("u") else PackedByteArray()
	for i in verts.size():
		if not colors.is_empty():
			st.set_color(colors[i])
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
