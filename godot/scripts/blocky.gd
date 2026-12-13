extends RefCounted
# Step 4.2 - the web game's default blocky character (buildBlockyAvatar), in web units:
# feet at y=0, about 5.25 tall, facing +Z. Arm / leg pivots are named for animation (4.3, 5.2).

const Hair := preload("res://scripts/hair.gd")
const UNITS_TALL := 5.25
const HEAD_PROFILE := [Vector2(0.0, -0.62), Vector2(0.32, -0.61), Vector2(0.54, -0.52), Vector2(0.62, -0.32),
	Vector2(0.63, 0.0), Vector2(0.62, 0.34), Vector2(0.54, 0.52), Vector2(0.32, 0.61), Vector2(0.0, 0.62)]

static func build(look: Dictionary) -> Node3D:
	var female: bool = look.get("gender", "male") == "female"
	var skin := _mat(Hair.color(int(look.get("skin_color", 0xe0ac7c))))
	var outfit := Hair.color(int(look.get("outfit_color", 0x27242f)))
	var cloth := _mat(outfit)
	var pants := _mat(outfit.darkened(0.25))
	var shoe := _mat(Hair.color(0x0d0c10))
	var root := Node3D.new()

	var torso := _pivot(root, "Torso", Vector3(0, 2.82, 0))
	_box(torso, Vector3(1.9, 1.85, 0.95), Vector3.ZERO, cloth)
	var print_mesh := QuadMesh.new()
	print_mesh.size = Vector2(1.9, 1.85)
	var print_mat := _mat(Color.WHITE)
	print_mat.albedo_texture = load("res://assets/avatar/torso_%s.png" % ("f" if female else "m"))
	print_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_add(torso, print_mesh, Vector3(0, 0, 0.48), print_mat)

	# hip block and belt, closing the gap between the shirt and the rounded thighs
	_box(torso, Vector3(1.88, 0.5, 0.93), Vector3(0, -0.95, 0), pants)
	_box(torso, Vector3(1.92, 0.12, 0.97), Vector3(0, -0.7, 0), shoe)

	var limbs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/avatar/limbs.json"))
	var j: Dictionary = limbs["J"]
	for sx in [-1, 1]:
		var side := "L" if sx < 0 else "R"
		var arm := _pivot(root, "Arm" + side, Vector3(sx * 1.29, 3.65, 0))
		_limb(arm, limbs["aU"], sx, skin if female else cloth)
		var elbow := _pivot(arm, "Elbow", Vector3(0, j["elbow"], 0))
		_limb(elbow, limbs["aL"], sx, cloth)
		var wrist := _pivot(elbow, "Wrist", Vector3(0, j["wrist"], 0))
		_limb(wrist, limbs["aH"], sx, skin)

		var leg := _pivot(root, "Leg" + side, Vector3(sx * 0.48, 1.9, 0))
		_limb(leg, limbs["lU"], sx, pants)
		var knee := _pivot(leg, "Knee", Vector3(0, j["knee"], 0))
		_limb(knee, limbs["lL"], sx, pants)
		var ankle := _pivot(knee, "Ankle", Vector3(0, j["ankle"], 0))
		_limb(ankle, limbs["lF"], sx, shoe)
		if female:   # flared trousers hang from the knee
			var bell := CylinderMesh.new()
			bell.top_radius = 0.6
			bell.bottom_radius = 0.86
			bell.height = 0.9
			bell.radial_segments = 4
			bell.rings = 0
			var flare := _add(knee, bell, Vector3(0, -1.45 - float(j["knee"]), 0), pants)
			flare.rotation.y = PI / 4.0

	var head := _pivot(root, "Head", Vector3(0, 4.46, 0))
	head.scale = Vector3.ONE * 1.16
	var skull_mat := skin.duplicate() as StandardMaterial3D
	skull_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(head, _lathe(HEAD_PROFILE, 0.0, TAU, 26, false), Vector3.ZERO, skull_mat)
	var face_mat := StandardMaterial3D.new()
	face_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	face_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	face_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	face_mat.albedo_texture = load("res://assets/avatar/face_%s.png" % ("f" if female else "m"))
	_add(head, _lathe([Vector2(0.636, -0.5), Vector2(0.636, 0.5)], -0.8, 0.8, 24, true), Vector3.ZERO, face_mat)
	head.add_child(Hair.build(str(look.get("hair", "")), int(look.get("hair_color", 0)), female))
	return root

# Elbows, knees and ankles follow the shoulder / hip angle (same rules as web/limbs.js).
# Call every frame after posing ArmL/ArmR/LegL/LegR.
static func bend(root: Node3D) -> void:
	for side in ["L", "R"]:
		var arm := root.get_node("Arm" + side) as Node3D
		(arm.get_node("Elbow") as Node3D).rotation.x = -minf(0.5, absf(arm.rotation.x) * 0.2)
		var leg := root.get_node("Leg" + side) as Node3D
		var r := leg.rotation.x
		var knee := leg.get_node("Knee") as Node3D
		knee.rotation.x = minf(1.5, -r * 0.85) if r < 0.0 else minf(1.2, r * 0.6)
		(knee.get_node("Ankle") as Node3D).rotation.x = -knee.rotation.x * 0.45

# One baked limb mesh (int16 / 4000); the left side (sx < 0) is its mirror image.
static func _limb(parent: Node3D, d: Dictionary, sx: int, mat: StandardMaterial3D) -> void:
	var p := Marshalls.base64_to_raw(d["p"])
	var raw := Marshalls.base64_to_raw(d["i"])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in p.size() / 6:
		st.add_vertex(Vector3(p.decode_s16(i * 6) * sx, p.decode_s16(i * 6 + 2), p.decode_s16(i * 6 + 4)) / 4000.0)
	for i in range(0, raw.size() / 2, 3):
		var a := raw.decode_u16(i * 2)
		var b := raw.decode_u16(i * 2 + 2)
		var c := raw.decode_u16(i * 2 + 4)
		# Godot winding is the reverse of the web's; mirroring already reverses it once
		for v in ([a, b, c] if sx < 0 else [a, c, b]):
			st.add_index(v)
	st.generate_normals()
	var both := mat.duplicate() as StandardMaterial3D
	both.cull_mode = BaseMaterial3D.CULL_DISABLED   # thigh, hand and shoe meshes have small openings
	_add(parent, st.commit(), Vector3.ZERO, both)

# Surface of revolution around Y. profile = (radius, height) from bottom to top.
static func _lathe(profile: Array, from: float, to: float, segments: int, with_uv: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := profile.size()
	for s in segments + 1:
		var a := lerpf(from, to, float(s) / segments)
		for k in n:
			var tangent: Vector2 = profile[mini(k + 1, n - 1)] - profile[maxi(k - 1, 0)]
			var normal := Vector2(tangent.y, -tangent.x).normalized()
			st.set_normal(Vector3(normal.x * sin(a), normal.y, normal.x * cos(a)))
			if with_uv:
				st.set_uv(Vector2(float(s) / segments, 1.0 - float(k) / (n - 1)))
			st.add_vertex(Vector3(profile[k].x * sin(a), profile[k].y, profile[k].x * cos(a)))
	for s in segments:
		for k in n - 1:
			var i := s * n + k
			for v in [i, i + 1, i + n, i + 1, i + n + 1, i + n]:
				st.add_index(v)
	return st.commit()

static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	return m

static func _pivot(parent: Node3D, title: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = title
	n.position = pos
	parent.add_child(n)
	return n

static func _add(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = pos
	m.material_override = mat
	parent.add_child(m)
	return m

static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var b := BoxMesh.new()
	b.size = size
	_add(parent, b, pos, mat)
