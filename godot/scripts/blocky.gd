extends RefCounted
# Step 4.2 - the web game's default blocky character (buildBlockyAvatar), in web units:
# feet at y=0, about 5.25 tall, facing +Z. Arm / leg pivots are named for animation (4.3, 5.2).

const Hair := preload("res://scripts/hair.gd")
const Dress := preload("res://scripts/dress.gd")
const UNITS_TALL := 5.25
static var _cache := {}   # parsed limb data and built hair, so sliders can rebuild quickly

const HEAD_PROFILE := [Vector2(0.0, -0.62), Vector2(0.32, -0.61), Vector2(0.54, -0.52), Vector2(0.62, -0.32),
	Vector2(0.63, 0.0), Vector2(0.62, 0.34), Vector2(0.54, 0.52), Vector2(0.32, 0.61), Vector2(0.0, 0.62)]

static func build(look: Dictionary) -> Node3D:
	var female: bool = look.get("gender", "male") == "female"
	var skin := _mat(Hair.color(int(look.get("skin_color", 0xe0ac7c))))
	var outfit := Hair.color(int(look.get("outfit_color", 0x27242f)))
	var cloth := _mat(outfit)
	var pants := _mat(outfit.darkened(0.25))
	var dress := Dress.info(int(look.get("dress", 0)))
	if not dress.is_empty():
		pants = _mat(Hair.color(int(dress["pants"])))
	var shoe := _mat(Hair.color(0x0d0c10))
	var root := Node3D.new()
	var body: Dictionary = look.get("body", {})
	var torso_w := 1.9 * clampf(float(body.get("waist", 1.0)), 0.85, 1.1)
	var hips := clampf(float(body.get("hips", 1.0)), 0.9, 1.3)
	var arm_x := torso_w / 2.0 + 0.34
	var leg_x := clampf(0.48 * hips, 0.43, 0.62)

	var torso := _pivot(root, "Torso", Vector3(0, 2.82, 0))
	if dress.is_empty():
		_box(torso, Vector3(torso_w, 1.85, 0.95), Vector3.ZERO, cloth)
		if 1.9 * hips > torso_w + 0.08:
			_box(torso, Vector3(1.9 * hips, 0.75, 1.0), Vector3(0, -0.78, 0), cloth)
		var print_mesh := QuadMesh.new()
		print_mesh.size = Vector2(torso_w, 1.85)
		var print_mat := _mat(Color.WHITE)
		print_mat.albedo_texture = load("res://assets/avatar/torso_%s.png" % ("f" if female else "m"))
		print_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_add(torso, print_mesh, Vector3(0, 0, 0.48), print_mat)
	else:   # skin underneath, the shirt around it (its transparent parts show the skin)
		_box(torso, Vector3(torso_w, 1.85, 0.95), Vector3.ZERO, skin)
		_add(torso, Dress.torso_mesh(Vector3(torso_w + 0.012, 1.862, 0.962)), Vector3.ZERO, Dress.material(dress))
		if 1.9 * hips > torso_w + 0.08:   # hips below the shirt
			_box(torso, Vector3(1.9 * hips, 0.3, 1.0), Vector3(0, -1.08, 0), pants)

	# hip block and belt, closing the gap between the shirt and the rounded thighs
	_box(torso, Vector3(minf(torso_w, leg_x * 2.0 + 0.9) - 0.02, 0.5, 0.93), Vector3(0, -0.95, 0), pants)
	if dress.is_empty():   # belt
		_box(torso, Vector3(torso_w + 0.02, 0.12, 0.97), Vector3(0, -0.7, 0), shoe)

	if not _cache.has("limbs"):
		_cache["limbs"] = JSON.parse_string(FileAccess.get_file_as_string("res://assets/avatar/limbs.json"))
	var limbs: Dictionary = _cache["limbs"]
	var j: Dictionary = limbs["J"]
	for sx in [-1, 1]:
		var side := "L" if sx < 0 else "R"
		var arm := _pivot(root, "Arm" + side, Vector3(sx * arm_x, 3.65, 0))
		_limb(arm, limbs["aU"], sx, skin if female else cloth)
		var elbow := _pivot(arm, "Elbow", Vector3(0, j["elbow"], 0))
		_limb(elbow, limbs["aL"], sx, cloth)
		var wrist := _pivot(elbow, "Wrist", Vector3(0, j["wrist"], 0))
		_limb(wrist, limbs["aH"], sx, skin)
		if not dress.is_empty():
			_dress_arm(arm, elbow, wrist, dress, sx < 0)

		var leg := _pivot(root, "Leg" + side, Vector3(sx * leg_x, 1.9, 0))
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
	_face(head, look, female)
	var key := "%s|%d|%s" % [look.get("hair", ""), int(look.get("hair_color", 0)), female]
	if not _cache.has(key):
		var built := Hair.build(str(look.get("hair", "")), int(look.get("hair_color", 0)), female)
		_cache[key] = [built.mesh, built.material_override]
		built.free()
	_add(head, _cache[key][0], Vector3.ZERO, _cache[key][1])
	return root

# Swap the arm materials for the shirt sleeve. -x is the character's right arm.
static func _dress_arm(arm: Node3D, elbow: Node3D, wrist: Node3D, dress: Dictionary, right: bool) -> void:
	var parts := [[arm.get_child(0), Vector3.ZERO], [elbow.get_child(0), elbow.position],
		[wrist.get_child(0), elbow.position + wrist.position]]
	var box := AABB()
	for i in parts.size():
		var a: AABB = (parts[i][0] as MeshInstance3D).mesh.get_aabb()
		a.position += parts[i][1]
		box = a if i == 0 else box.merge(a)
	for i in (3 if dress["gloves"] else 2):
		var m := parts[i][0] as MeshInstance3D
		m.mesh = Dress.wrap_arm(m.mesh as ArrayMesh, parts[i][1], box, right)
		m.material_override = Dress.material(dress)

# Face = stacked transparent layers on a curved patch in front of the head.
static func _face(head: Node3D, look: Dictionary, female: bool) -> void:
	var makeup: Dictionary = look.get("makeup", {})
	var lip := int(makeup.get("lip", 0))
	var shadow := int(makeup.get("shadow", 0))
	var layers := [["blush", Color(1, 1, 1, clampf(0.5 * float(makeup.get("blush", 1.0)), 0.0, 1.0))]]
	if shadow:
		layers.append(["shadow", Hair.color(shadow)])
	layers.append(["eyes_f" if female else "eyes_m", Color.WHITE])
	layers.append(["lips", Hair.color(lip)] if lip else ["mouth", Color.WHITE])
	for i in layers.size():
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.render_priority = i
		mat.albedo_color = layers[i][1]
		mat.albedo_texture = load("res://assets/avatar/%s.png" % layers[i][0])
		var r := 0.636 + 0.0006 * i
		var layer := _add(head, _lathe([Vector2(r, -0.5), Vector2(r, 0.5)], -0.8, 0.8, 24, true), Vector3.ZERO, mat)
		layer.name = "FaceBase%d" % i
	# Full-face expression decal (face.gd swaps its texture per mood and hides the base layers while it shows).
	var xmat := StandardMaterial3D.new()
	xmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	xmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	xmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	xmat.render_priority = layers.size()
	var xr := 0.636 + 0.0006 * layers.size()
	var expr := _add(head, _lathe([Vector2(xr, -0.5), Vector2(xr, 0.5)], -0.8, 0.8, 24, true), Vector3.ZERO, xmat)
	expr.name = "FaceExpr"
	expr.visible = false

# Elbows, knees and ankles follow the shoulder / hip angle (same rules as web/limbs.js).
# Call every frame after posing ArmL/ArmR/LegL/LegR.
static func bend(root: Node3D) -> void:
	for side in ["L", "R"]:
		var arm := root.get_node("Arm" + side) as Node3D
		(arm.get_node("Elbow") as Node3D).rotation.x = -minf(0.5, absf(_swing(arm)) * 0.2)
		var leg := root.get_node("Leg" + side) as Node3D
		var r := _swing(leg)
		var knee := leg.get_node("Knee") as Node3D
		knee.rotation.x = minf(1.5, -r * 0.85) if r < 0.0 else minf(1.2, r * 0.6)
		(knee.get_node("Ankle") as Node3D).rotation.x = -knee.rotation.x * 0.45

# Forward / back angle of a joint, read the same way as the web game (XYZ order).
static func _swing(joint: Node3D) -> float:
	return joint.basis.get_euler(EULER_ORDER_XYZ).x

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
