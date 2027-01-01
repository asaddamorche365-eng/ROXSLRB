extends RefCounted

const Hair := preload("res://scripts/hair.gd")
const Dress := preload("res://scripts/dress.gd")
const UNITS_TALL := 5.25
const HEAD_PROFILE := [
	Vector2(0, -0.62), Vector2(0.23, -0.595), Vector2(0.42, -0.53),
	Vector2(0.55, -0.42), Vector2(0.605, -0.28), Vector2(0.63, -0.08),
	Vector2(0.63, 0.18), Vector2(0.62, 0.34), Vector2(0.54, 0.52),
	Vector2(0.32, 0.61), Vector2(0, 0.62)
]
static var _cache := {}

# Secondary motion stays on visual nodes, not the gameplay or attachment pivots.
class ClassicRig extends Node3D:
	var eyes: MeshInstance3D
	var hair: MeshInstance3D
	var chest: Node3D
	var left: Node3D
	var right: Node3D
	var eye_center := 0.04
	var blink_in := randf_range(1.0, 4.0)
	var age := randf_range(0.0, TAU)
	var sway := 0.0
	var effort := 0.0
	var lift := 0.0
	var hair_spring := Vector3.ZERO
	var hair_velocity := Vector3.ZERO
	var hair_rest := Vector3.ZERO
	var hair_length := 0.0
	var hair_yaw := 0.0
	var hair_started := false
	var hair_last_y := 0.0
	var hair_vertical := 0.0
	var check_in := 0.0
	var nearby := true

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		check_in -= delta
		if check_in <= 0.0:
			check_in = 0.45
			var camera := get_viewport().get_camera_3d()
			nearby = camera == null or camera.global_position.distance_squared_to(global_position) < 625.0
		if not nearby:
			if eyes.scale.y != 1.0:
				eyes.scale.y = 1.0
				eyes.position.y = 0.0
			if hair_started:
				hair_started = false
				hair_spring = Vector3.ZERO
				hair_velocity = Vector3.ZERO
				hair.rotation = Vector3.ZERO
				hair.position = hair_rest
			return
		age += delta
		blink_in -= delta
		if blink_in <= -0.19:
			blink_in = 0.26 if randf() < 0.12 else randf_range(2.3, 5.6)
		var closed := 0.0
		if blink_in < 0.0:
			closed = smoothstep(0.0, 0.065, -blink_in) * (1.0 - smoothstep(0.095, 0.19, -blink_in))
		if eyes.visible:
			eyes.scale.y = 1.0 - closed * 0.93
			eyes.position.y = eye_center * (1.0 - eyes.scale.y)
			eyes.rotation.y = 0.014 * sin(age * 1.28) + 0.008 * sin(age * 2.14)
		var actor := get_parent()
		var free_pose := actor != null and actor.has_method("animate")
		if free_pose:
			free_pose = actor.get("sit_mode") == "" and actor.get("emote_id") == "" and actor.get("act_type") == ""
			free_pose = free_pose and not actor.get("skating") and not actor.get("seated") and not actor.get("flying")
		var stride := clampf((left.rotation.x - right.rotation.x) * 0.65, -1.0, 1.0) if free_pose else 0.0
		var blend := 1.0 - exp(-delta * 10.0)
		sway = lerpf(sway, stride, blend)
		effort = lerpf(effort, absf(stride), 1.0 - exp(-delta * 5.0))
		var air := false
		if free_pose:
			air = float(actor.get("_air_time")) > 0.0
		lift = lerpf(lift, 1.0 if air else 0.0, blend)
		var breath := sin(age * 2.15) * (1.0 - effort)
		chest.scale.y = 1.0 + 0.009 * breath
		chest.scale.z = 1.0 + 0.014 * breath
		chest.rotation.y = -0.025 * sway
		chest.rotation.z = 0.009 * sway
		_update_hair(delta, actor, free_pose)

	# One critically damped three-axis spring for an entire hairstyle.
	# No per-strand nodes, collision objects or per-frame mesh rebuilding.
	func _update_hair(delta: float, actor: Node, free_pose: bool) -> void:
		var dt := clampf(delta, 0.0001, 0.075)
		var yaw := global_rotation.y
		var height := global_position.y
		if not hair_started:
			hair_started = true
			hair_yaw = yaw
			hair_last_y = height
			hair_vertical = 0.0
		var spin := clampf(angle_difference(hair_yaw, yaw) / dt, -9.0, 9.0)
		var dy := height - hair_last_y
		hair_yaw = yaw
		hair_last_y = height
		if absf(dy) > 0.8:
			hair_spring = Vector3.ZERO
			hair_velocity = Vector3.ZERO
			dy = 0.0
		var vertical := clampf(dy / dt, -9.0, 9.0)
		var pace := effort
		var phase := age * 7.0
		var impact := 0.0
		var special := 1.0
		if actor != null and actor.has_method("animate"):
			if free_pose:
				pace = clampf(float(actor.get("gait_speed")), 0.0, 1.0)
				phase = float(actor.get("walk_phase"))
				spin = clampf(float(actor.get("turn_rate")), -9.0, 9.0)
				vertical = clampf(float(actor.get("vertical_speed")), -9.0, 9.0)
				impact = clampf(float(actor.get("landing_weight")), 0.0, 1.0)
			elif bool(actor.get("flying")):
				pace = 0.75
				special = 0.8
			elif bool(actor.get("skating")):
				pace = clampf(absf(float(actor.get("skate_speed"))) / 9.0, 0.0, 1.0)
				special = 0.8
			else:
				pace = 0.0
				special = 0.3
		hair_vertical = lerpf(hair_vertical, vertical, 1.0 - exp(-13.0 * dt))
		var wind := sin(age * 1.45 + 0.6) + 0.42 * sin(age * 3.1)
		var trailing := 0.015 + 0.051 * pace + 0.013 * sin(phase * 2.0) * pace
		trailing += 0.006 * absf(hair_vertical) + 0.045 * impact
		var target := Vector3(
			trailing + 0.007 * wind,
			-0.011 * spin + 0.012 * wind,
			-0.009 * spin + 0.026 * sin(phase) * pace + 0.009 * wind
		) * special
		# The analytic spring remains stable even on a slow render frame.
		var frequency := lerpf(17.0, 11.0, hair_length)
		var decay := exp(-frequency * dt)
		var difference := hair_spring - target
		var impulse := hair_velocity + difference * frequency
		hair_spring = target + (difference + impulse * dt) * decay
		hair_velocity = (hair_velocity - impulse * frequency * dt) * decay
		# Long hair has a larger lever arm, so limit its angular displacement.
		var limit := lerpf(1.0, 0.57, hair_length)
		var pitch := clampf(hair_spring.x, -0.008, 0.105) * limit
		var twist := clampf(hair_spring.y, -0.07, 0.07) * limit
		var roll := clampf(hair_spring.z, -0.06, 0.06) * limit
		hair.rotation = Vector3(pitch, twist, roll)
		# Rotate around the crown, not the ends. Small outward clearance keeps
		# bangs away from the face and the lower locks behind the shoulders.
		var anchor := Vector3(0.0, 0.34, -0.045)
		var pivot_move := anchor - hair.basis * anchor
		var bounce := clampf(-hair_vertical * 0.0025 + 0.012 * impact, -0.012, 0.024)
		hair.position = hair_rest + pivot_move + Vector3(0.0, bounce * special, -0.008 * pace)

static func build(look: Dictionary) -> Node3D:
	var female: bool = look.get("gender", "male") == "female"
	var skin := _mat(Hair.color(int(look.get("skin_color", 0xe0ac7c))))
	var outfit := Hair.color(int(look.get("outfit_color", 0x27242f)))
	var cloth := _mat(outfit)
	var dress := Dress.info(int(look.get("dress", 0)))
	var pants := _mat(outfit.darkened(0.25) if dress.is_empty() else Hair.color(int(dress["pants"])))
	var shoe := _mat(Hair.color(0x0d0c10))
	var root := ClassicRig.new()
	root.process_priority = 1
	var body: Dictionary = look.get("body", {})
	var waist := clampf(float(body.get("waist", 1.0)), 0.85, 1.1)
	var hips := clampf(float(body.get("hips", 1.0)), 0.9, 1.3)
	var shoulder := (0.86 if female else 0.96) + (waist - 1.0) * 0.26
	var arm_x := shoulder + 0.30
	var leg_x := clampf(0.48 * hips, 0.43, 0.62)
	var torso := _pivot(root, "Torso", Vector3(0, 2.82, 0))
	root.chest = _pivot(torso, "UpperBody", Vector3.ZERO)
	_body(root.chest, torso, female, waist, hips, shoulder, skin, cloth, pants, shoe, dress)

	if not _cache.has("limbs"):
		_cache["limbs"] = JSON.parse_string(FileAccess.get_file_as_string("res://assets/avatar/limbs.json"))
	var limbs: Dictionary = _cache["limbs"]
	var j: Dictionary = limbs["J"]
	for sx in [-1, 1]:
		var side := "L" if sx < 0 else "R"
		var arm := _pivot(root, "Arm" + side, Vector3(sx * arm_x, 3.65, 0))
		if sx < 0:
			root.left = arm
		else:
			root.right = arm
		_limb(arm, limbs, "aU", sx, skin if female else cloth)
		var elbow := _pivot(arm, "Elbow", Vector3(0, j["elbow"], 0))
		_limb(elbow, limbs, "aL", sx, cloth)
		var wrist := _pivot(elbow, "Wrist", Vector3(0, j["wrist"], 0))
		_add(wrist, _hand(sx), Vector3.ZERO, skin)
		if not dress.is_empty():
			_dress_arm(arm, elbow, wrist, dress, sx < 0)

		var leg := _pivot(root, "Leg" + side, Vector3(sx * leg_x, 1.9, 0))
		_limb(leg, limbs, "lU", sx, pants)
		var knee := _pivot(leg, "Knee", Vector3(0, j["knee"], 0))
		_limb(knee, limbs, "lL", sx, pants)
		var ankle := _pivot(knee, "Ankle", Vector3(0, j["ankle"], 0))
		_limb(ankle, limbs, "lF", sx, shoe)
		if female:
			var bell := CylinderMesh.new()
			bell.top_radius = 0.43
			bell.bottom_radius = 0.53
			bell.height = 0.88
			bell.radial_segments = 14
			bell.rings = 0
			var flare := _add(knee, bell, Vector3(0, -1.43 - float(j["knee"]), 0), pants)
			flare.scale.z = 1.09

	var head := _pivot(root, "Head", Vector3(0, 4.46, 0))
	head.scale = Vector3.ONE * 1.16
	if not _cache.has("skull"):
		_cache["skull"] = _lathe(HEAD_PROFILE, 0.0, TAU, 40, false)
	_add(head, _cache["skull"], Vector3.ZERO, skin)
	var nose := SphereMesh.new()
	nose.radius = 0.05
	nose.height = 0.13
	nose.radial_segments = 10
	nose.rings = 5
	var tip := _add(head, nose, Vector3(0, -0.096, 0.617), skin)
	tip.scale = Vector3(0.87, 1.0, 0.9)
	_face(root, head, look, female)
	var key := "%s|%d|%s" % [look.get("hair", ""), int(look.get("hair_color", 0)), female]
	if not _cache.has(key):
		var built := Hair.build(str(look.get("hair", "")), int(look.get("hair_color", 0)), female)
		var hair_mat := built.material_override as StandardMaterial3D
		hair_mat.roughness = clampf(hair_mat.roughness, 0.46, 0.69)
		hair_mat.metallic = 0.0
		hair_mat.metallic_specular = 0.32
		_cache[key] = [built.mesh, hair_mat]
		built.free()
	root.hair = _add(head, _cache[key][0], Vector3.ZERO, _cache[key][1])
	root.hair.name = "Hair"
	var hair_box := root.hair.mesh.get_aabb()
	root.hair_length = smoothstep(0.65, 2.25, -hair_box.position.y)
	root.hair_rest = Vector3(0.0, 0.008, -0.008 * root.hair_length)
	root.hair.position = root.hair_rest
	return root

# Each ring stores height, half-width, front depth and back depth.
static func _body(chest: Node3D, torso: Node3D, female: bool, waist: float, hips: float,
		shoulder: float, skin: StandardMaterial3D, cloth: StandardMaterial3D,
		pants: StandardMaterial3D, shoe: StandardMaterial3D, dress: Dictionary) -> void:
	var mid := (0.705 if female else 0.82) * waist
	var hip := (0.965 if female else 0.92) * hips
	var hem := lerpf(mid, hip, 0.88)
	var bust := 0.565 if female else 0.495
	var rows := [
		Vector4(-0.925, hem, 0.456, 0.48),
		Vector4(-0.72, lerpf(mid, hip, 0.62), 0.445, 0.455),
		Vector4(-0.48, lerpf(mid, hip, 0.22), 0.407, 0.42),
		Vector4(-0.27, mid, 0.39, 0.398),
		Vector4(-0.07, lerpf(mid, shoulder, 0.17), 0.41, 0.418),
		Vector4(0.12, lerpf(mid, shoulder, 0.51), 0.46, 0.44),
		Vector4(0.31, shoulder * 0.96, bust, 0.46),
		Vector4(0.45, shoulder, bust, 0.47),
		Vector4(0.62, shoulder * 1.015, 0.485, 0.45),
		Vector4(0.755, shoulder, 0.44, 0.425),
		Vector4(0.855, shoulder * 0.90, 0.392, 0.385),
		Vector4(0.925, shoulder * 0.63, 0.34, 0.34)
	]
	_add(chest, _shell(rows, false), Vector3.ZERO, cloth if dress.is_empty() else skin)
	if dress.is_empty():
		var print_mat := _mat(Color.WHITE)
		print_mat.albedo_texture = load("res://assets/avatar/torso_%s.png" % ("f" if female else "m"))
		print_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_add(chest, _shell(rows, false, true), Vector3.ZERO, print_mat)
	else:
		_add(chest, _shell(rows, true), Vector3.ZERO, Dress.material(dress))

	var rear := 0.56 if female else 0.5
	var pelvis := [
		Vector4(-1.215, hip * 0.76, 0.37, 0.39),
		Vector4(-1.14, hip * 0.94, 0.45, rear * 0.94),
		Vector4(-1.01, hip, 0.48, rear),
		Vector4(-0.89, hip * 0.975, 0.478, rear * 0.97),
		Vector4(-0.77, lerpf(mid, hip, 0.78), 0.46, 0.48)
	]
	_add(torso, _shell(pelvis, false), Vector3.ZERO, pants)
	if dress.is_empty():
		var belt := [
			Vector4(-0.815, lerpf(mid, hip, 0.86), 0.483, 0.51),
			Vector4(-0.765, lerpf(mid, hip, 0.82), 0.478, 0.50),
			Vector4(-0.695, lerpf(mid, hip, 0.69), 0.46, 0.475)
		]
		_add(torso, _shell(belt, false), Vector3.ZERO, shoe)

# A rounded rectangle with a continuous perimeter. Front is +Z.
static func _point(row: Vector4, angle: float) -> Vector3:
	var x := sin(angle)
	var z := cos(angle)
	var radius := pow(x * x * x * x + z * z * z * z, -0.25)
	return Vector3(row.y * x * radius, row.x, (row.z if z > 0.0 else row.w) * z * radius)

# Duplicate only atlas seams. All layers use the same ring samples and normals.
static func _shell(rows: Array, atlas: bool, print_only := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := rows.size()
	var bottom: float = rows[0].x
	var top: float = rows[count - 1].x
	var faces := ["f", "l", "b", "r"]
	var segments := 8
	var offset := 0
	var overlay := atlas or print_only
	for face in (1 if print_only else 4):
		var rect := Rect2(0, 0, 1, 1)
		if atlas:
			rect = (Dress.TORSO[faces[face]] as Rect2).grow(-2.0)
		for s in segments + 1:
			var u := float(s) / segments
			var angle := (float(face) + u - 0.5) * PI / 2.0
			for k in count:
				var row: Vector4 = rows[k]
				var p := _point(row, angle)
				var tangent := _point(row, angle + 0.01) - _point(row, angle - 0.01)
				var vertical := _point(rows[mini(k + 1, count - 1)], angle) - _point(rows[maxi(k - 1, 0)], angle)
				var normal := tangent.cross(vertical).normalized()
				var uv := Vector2(u, (top - row.x) / (top - bottom))
				if atlas:
					uv = (rect.position + uv * rect.size) / Dress.SIZE
				st.set_uv(uv)
				st.set_normal(normal)
				st.add_vertex(p + normal * 0.009 if overlay else p)
		for s in segments:
			for k in count - 1:
				var i := offset + s * count + k
				for v in [i, i + 1, i + count, i + 1, i + count + 1, i + count]:
					st.add_index(v)
		offset += (segments + 1) * count

	if not print_only:
		for upper in [false, true]:
			var row: Vector4 = rows[count - 1 if upper else 0]
			var normal := Vector3.UP if upper else Vector3.DOWN
			var rect := (Dress.TORSO["u" if upper else "d"] as Rect2).grow(-2.0)
			for s in range(-1, segments * 4):
				var p := Vector3(0, row.x, 0) if s < 0 else _point(row, TAU * s / (segments * 4))
				var uv := Vector2(0.5 + 0.5 * p.x / row.y, (p.z + row.w) / (row.z + row.w))
				if not upper:
					uv.y = 1.0 - uv.y
				if atlas:
					uv = (rect.position + uv * rect.size) / Dress.SIZE
					p.x *= 1.018
					p.z *= 1.03
					p += normal * 0.003
				st.set_uv(uv)
				st.set_normal(normal)
				st.add_vertex(p)
			for s in segments * 4:
				var a := offset + 1 + s
				var b := offset + 1 + (s + 1) % (segments * 4)
				st.add_index(offset)
				st.add_index(b if upper else a)
				st.add_index(a if upper else b)
			offset += 1 + segments * 4
	return st.commit()

# One indexed mesh per hand, including the thumb and four tapered fingers.
static func _hand(sx: int) -> ArrayMesh:
	var key := "hand%d" % sx
	if _cache.has(key):
		return _cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pieces := [
		[Vector3(0, -0.135, 0.015), Vector3(0.175, 0.255, 0.238), 0.0],
		[Vector3(-0.105 * sx, -0.216, 0.212), Vector3(0.082, 0.172, 0.086), -0.48]
	]
	for i in 4:
		var length := float([0.135, 0.163, 0.18, 0.157][i])
		pieces.append([Vector3(-0.025 * sx, -0.25 - length * 0.58, -0.147 + i * 0.103),
			Vector3(0.087, length, 0.055), 0.0])
	var offset := 0
	for piece in pieces:
		var center: Vector3 = piece[0]
		var radii: Vector3 = piece[1]
		var turn := Basis(Vector3.RIGHT, piece[2]) * Basis(Vector3.BACK, -0.13 * sx)
		for i in 9:
			var a := TAU * i / 8.0
			for k in 7:
				var b := PI * (float(k) / 6.0 - 0.5)
				var dir := Vector3(sin(a) * cos(b), sin(b), cos(a) * cos(b))
				st.set_normal(turn * (dir / radii).normalized())
				st.add_vertex(center + turn * (dir * radii))
		for i in 8:
			for k in 6:
				var v := offset + i * 7 + k
				for index in [v, v + 1, v + 7, v + 1, v + 8, v + 7]:
					st.add_index(index)
		offset += 63
	_cache[key] = st.commit()
	return _cache[key]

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
		var key := "sleeve:%s:%d" % [right, i]
		if not _cache.has(key):
			_cache[key] = Dress.wrap_arm(m.mesh as ArrayMesh, parts[i][1], box, right)
		m.mesh = _cache[key]
		m.material_override = Dress.material(dress)

static func _face(root: ClassicRig, head: Node3D, look: Dictionary, female: bool) -> void:
	var makeup: Dictionary = look.get("makeup", {})
	var lip := int(makeup.get("lip", 0))
	var shadow := int(makeup.get("shadow", 0))
	var layers := [["blush", Color(1, 1, 1, clampf(0.5 * float(makeup.get("blush", 1.0)), 0.0, 1.0))]]
	if shadow:
		layers.append(["shadow", Hair.color(shadow)])
	layers.append(["eyes_f" if female else "eyes_m", Color.WHITE])
	layers.append(["lips", Hair.color(lip)] if lip else ["mouth", Color.WHITE])
	for i in layers.size() + 1:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.render_priority = i
		var key := "face%d" % i
		if not _cache.has(key):
			var profile := []
			for k in 21:
				var y := -0.5 + float(k) * 0.05
				var radius := 0.63
				for j in HEAD_PROFILE.size() - 1:
					var a: Vector2 = HEAD_PROFILE[j]
					var b: Vector2 = HEAD_PROFILE[j + 1]
					if y >= a.y and y <= b.y:
						radius = lerpf(a.x, b.x, inverse_lerp(a.y, b.y, y))
						break
				profile.append(Vector2(radius + 0.008 + 0.001 * i, y))
			_cache[key] = _lathe(profile, -0.8, 0.8, 24, true)
		var layer := _add(head, _cache[key], Vector3.ZERO, mat)
		if i == layers.size():
			layer.name = "FaceExpr"
			layer.visible = false
			continue
		layer.name = "FaceBase%d" % i
		var id := str(layers[i][0])
		mat.albedo_color = layers[i][1]
		mat.albedo_texture = load("res://assets/avatar/%s.png" % id)
		if id.begins_with("eyes"):
			root.eyes = layer
			var center_key := "center_" + id
			if not _cache.has(center_key):
				var center := 0.04
				if mat.albedo_texture != null:
					var image := mat.albedo_texture.get_image()
					if image != null and not image.is_empty():
						if image.is_compressed():
							image.decompress()
						if not image.is_compressed():
							var bounds := image.get_used_rect()
							if bounds.size.y > 0:
								center = 0.5 - (bounds.position.y + bounds.size.y * 0.5) / image.get_height()
				_cache[center_key] = center
			root.eye_center = _cache[center_key]

static func bend(root: Node3D) -> void:
	var rig := root as ClassicRig
	var run := clampf(rig.effort * 1.8, 0.0, 1.0) if rig else 0.0
	for side in ["L", "R"]:
		var arm := root.get_node("Arm" + side) as Node3D
		var elbow := arm.get_node("Elbow") as Node3D
		var swing := _swing(arm)
		elbow.rotation.x = -minf(0.9, absf(swing) * 0.2 + run * 0.48)
		var wrist := elbow.get_node("Wrist") as Node3D
		wrist.rotation.x = 0.09 * run * sin(swing)
		var leg := root.get_node("Leg" + side) as Node3D
		var r := _swing(leg)
		var knee := leg.get_node("Knee") as Node3D
		var bend_angle := minf(1.5, -r * 0.85) if r < 0.0 else minf(1.2, r * 0.6)
		knee.rotation.x = bend_angle + run * maxf(0.0, sin(r)) * 0.42
		(knee.get_node("Ankle") as Node3D).rotation.x = -knee.rotation.x * 0.45

static func _swing(joint: Node3D) -> float:
	return joint.basis.get_euler(EULER_ORDER_XYZ).x

static func _limb(parent: Node3D, limbs: Dictionary, id: String, sx: int, mat: StandardMaterial3D) -> void:
	var key := "limb:%s:%d" % [id, sx]
	if not _cache.has(key):
		var d: Dictionary = limbs[id]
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
			for v in ([a, b, c] if sx < 0 else [a, c, b]):
				st.add_index(v)
		st.generate_normals()
		_cache[key] = st.commit()
	var both := mat.duplicate() as StandardMaterial3D
	both.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(parent, _cache[key], Vector3.ZERO, both)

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
