extends Node3D
# Step 4.1 - loads a skin .glb, stands it on y=0 at HEIGHT metres, switches skins.
# Same ids as the web version (web/skins.js, state field "ch"). Add this node to the tree before set_skin().

const Blocky := preload("res://scripts/blocky.gd")
const Emotes := preload("res://scripts/emotes.gd")

# "default" is built in code (blocky.gd); it is the only one with changeable hair.
const SKINS := {
	"default": {"name": "Classic", "path": ""},
	"boy": {"name": "Fox Boy", "path": "res://assets/models/skin_boy.glb"},
	"girl": {"name": "Sweater Girl", "path": "res://assets/models/skin_girl.glb"},
	"furry": {"name": "Furry", "path": "res://assets/models/skin_furry.glb"},
}
const HEIGHT := 1.8

var skin_id := ""
var model: Node3D
var pose := {"arm_l": 0.0, "arm_r": 0.0, "leg_l": 0.0, "leg_r": 0.0}
var walk_phase := 0.0
var clock := 0.0
var emote_id := ""
var emote_time := 0.0
var music: AudioStreamPlayer
var rest := {}   # rest positions of the "Classic" parts
var look := {}   # gender, hair, hair_color, skin_color, outfit_color, body, makeup

# The chosen skin is kept on the phone (the server avatar has no skin field).
static func saved_skin(stored: String) -> String:
	return stored if SKINS.has(stored) else "default"

# Server avatar (web format) -> the look used by blocky.gd.
static func saved_look(avatar: Variant) -> Dictionary:
	var a: Dictionary = avatar if typeof(avatar) == TYPE_DICTIONARY else {}
	var body: Dictionary = a.get("body", {})
	var makeup: Dictionary = a.get("makeup", {})
	return {
		"gender": str(a.get("gender", "male")),
		"hair": str(a.get("hair", "")),
		"hair_color": int(a.get("hairColor", 0)),
		"skin_color": int(a.get("skinColor", 0xe0ac7c)),
		"outfit_color": int(a.get("outfitColor", 0x27242f)),
		"body": {"height": float(body.get("height", 1.0)), "waist": float(body.get("waist", 1.0)), "hips": float(body.get("hips", 1.0))},
		"makeup": {"lip": int(makeup.get("lip", 0)), "shadow": int(makeup.get("shadow", 0)), "blush": float(makeup.get("blush", 1.0))},
	}

# Body for PUT /api/me/avatar.
static func to_avatar(name: String, l: Dictionary) -> Dictionary:
	return {"name": name, "gender": l["gender"], "hair": l["hair"], "hairColor": l["hair_color"],
		"skinColor": l["skin_color"], "outfitColor": l["outfit_color"], "body": l["body"], "makeup": l["makeup"]}

func set_skin(id: String) -> void:
	if not SKINS.has(id) or id == skin_id:
		return
	skin_id = id
	_rebuild()

func set_look(new_look: Dictionary) -> void:
	look = new_look
	if skin_id == "default":
		_rebuild()

func _process(_delta: float) -> void:
	if skin_id == "default" and model:
		Blocky.bend(model)

# Step 5.2 - call every frame while the character is being played.
# speed: 0 = standing, 1 = full run. Same poses as the web game; "l" is the limb on -x.
func animate(speed: float, airborne: bool, delta: float) -> void:
	if model == null:
		return
	clock += delta
	if emote_id != "":
		_play_emote(delta)
		return
	var want := {"arm_l": 0.0, "arm_r": 0.0, "leg_l": 0.0, "leg_r": 0.0}
	var bob := 0.0
	if airborne:
		want = {"arm_l": -2.5, "arm_r": -2.5, "leg_l": 0.3, "leg_r": -0.3}
	elif speed > 0.05:   # a gentle stick push walks, a full push runs
		walk_phase += delta * lerpf(6.0, 13.0, speed)
		var swing := sin(walk_phase) * lerpf(0.4, 0.85, speed)
		want = {"arm_l": swing, "arm_r": -swing, "leg_l": -swing, "leg_r": swing}
		bob = absf(cos(walk_phase)) * 0.08 * speed
	else:
		var breathe := sin(clock * 2.0) * 0.035
		want["arm_l"] = breathe
		want["arm_r"] = -breathe
	var blend := 1.0 - exp(-delta * 18.0)
	for key in pose:
		pose[key] = lerpf(pose[key], want[key], blend)
	model.rotation.x = lerpf(model.rotation.x, 0.1 if speed > 0.7 and not airborne else 0.0, blend)
	if skin_id == "default":
		for pair in [["ArmL", "arm_l"], ["ArmR", "arm_r"], ["LegL", "leg_l"], ["LegR", "leg_r"]]:
			(model.get_node(pair[0]) as Node3D).rotation.x = pose[pair[1]]
		(model.get_node("Torso") as Node3D).position.y = 2.82 + bob
	else:
		_pose_bones()

# ---- Skateboard stance (7.3). Sideways on the board, legs splayed along the deck, hips lowered so
# both feet stay on it. The push is ONE gentle, eased stroke of the rear leg (swung back, not
# stamped down) and only while the board is still slow - no constant leg pumping.
var skate_kick := 0.0
var skate_phase := 0.0
var skating := false

func animate_skate(v: float, air: bool, pushing: bool, delta: float) -> void:
	if model == null:
		return
	clock += delta
	if skin_id != "default":
		animate(0.0, air, delta)   # glb skins just stand on the board
		return
	skating = true
	var want_push := pushing and not air and v < 0.55
	if want_push:
		skate_phase += delta * 2.0
	var stroke := pow(maxf(0.0, sin(skate_phase)), 2.0) if want_push else 0.0
	skate_kick = lerpf(skate_kick, stroke, 1.0 - exp(-delta * 8.0))
	var a := clampf(0.3 + 0.1 * v + (0.08 if air else 0.0), 0.2, 0.6)
	var drop := 1.9 * (1.0 - cos(a))   # keeps both feet on the deck
	var sway := sin(clock * 2.3) * 0.05 * (1.0 - v)
	var arms := 1.35 if air else 0.55 + 0.2 * v
	var blend := 1.0 - exp(-delta * 14.0)
	var legs := {"LegL": a, "LegR": -a - 0.45 * skate_kick}
	for n in legs:
		var node := model.get_node(n) as Node3D
		node.rotation.z = lerpf(node.rotation.z, legs[n], blend)
		node.rotation.x = lerpf(node.rotation.x, 0.0, blend)
	var al := model.get_node("ArmL") as Node3D
	var ar := model.get_node("ArmR") as Node3D
	al.rotation.z = lerpf(al.rotation.z, arms + sway, blend)
	ar.rotation.z = lerpf(ar.rotation.z, -arms + sway, blend)
	al.rotation.x = lerpf(al.rotation.x, 0.0, blend)
	ar.rotation.x = lerpf(ar.rotation.x, 0.0, blend)
	var torso := model.get_node("Torso") as Node3D
	torso.position.y = lerpf(torso.position.y, 2.82 - drop, blend)

func end_skate() -> void:
	if not skating or model == null:
		return
	skating = false
	skate_kick = 0.0
	if skin_id == "default":
		for n in ["LegL", "LegR", "ArmL", "ArmR"]:
			(model.get_node(n) as Node3D).rotation.z = 0.0

# Step 5.3 - emotes. animate() plays them; moving or jumping stops them (player.gd).
func start_emote(id: String) -> void:
	if not Emotes.has(id):
		return
	stop_emote()
	emote_id = id
	emote_time = 0.0
	if Emotes.SONGS.has(id):
		if music == null:
			music = AudioStreamPlayer.new()
			add_child(music)
		var stream := load("res://assets/sounds/" + Emotes.SONGS[id][0]) as AudioStreamMP3
		stream.loop = true
		music.stream = stream
		music.volume_db = linear_to_db(Emotes.SONGS[id][1])
		music.play()

func stop_emote() -> void:
	if emote_id == "":
		return
	emote_id = ""
	if music:
		music.stop()
	pose = {"arm_l": 0.0, "arm_r": 0.0, "leg_l": 0.0, "leg_r": 0.0}
	if skin_id == "default" and model:
		for part in Emotes.PARTS:
			var node := model.get_node(part) as Node3D
			node.position = rest[part]
			node.quaternion = Quaternion.IDENTITY
	elif model:
		_pose_bones()   # back to the rest pose (hips/head/limbs)

func _play_emote(delta: float) -> void:
	emote_time += delta
	var e := Emotes.info(emote_id)
	if not e["loop"] and emote_time >= e["d"]:
		stop_emote()
		return
	var frame := Emotes.sample(emote_id, emote_time, minf(1.0, emote_time / 0.22))
	model.rotation.x = 0.0
	if skin_id != "default":
		_pose_bones(frame)
		return
	# every part turns with the torso, the head around the neck (same maths as the web game)
	var torso_turn: Quaternion = frame[0][0]
	var torso_move: Vector3 = frame[0][1]
	var origin: Vector3 = rest["Torso"]
	var torso := model.get_node("Torso") as Node3D
	torso.position = origin + torso_move
	torso.quaternion = torso_turn
	for n in range(1, Emotes.PARTS.size()):
		var turn: Quaternion = frame[n][0]
		var at: Vector3 = rest[Emotes.PARTS[n]]
		var joint := Vector3(0, 3.72, 0) if Emotes.PARTS[n] == "Head" else at
		var node := model.get_node(Emotes.PARTS[n]) as Node3D
		node.position = torso_turn * (turn * (at - joint) + joint + frame[n][1] - origin) + origin + torso_move
		node.quaternion = torso_turn * turn

# The .glb skins face the same way; their "L" bones are on +x (our "r" side).
# Bones: hips > spine > head/armL/armR, hips > legL/legR. Emotes drive the hips (Torso) and head too.
func _pose_bones(frame: Array = []) -> void:
	var down := 1.45 if skin_id == "furry" else 0.0
	# emote offsets are in blocky units; bone positions are in model units (before model.scale)
	var unit := (HEIGHT / Blocky.UNITS_TALL) / maxf(model.scale.x, 0.0001)
	var twist: float = (float(pose["arm_r"]) - float(pose["arm_l"])) * 0.14   # walking: shoulders swing against the hips
	for s in model.find_children("*", "Skeleton3D", true, false):
		var skeleton := s as Skeleton3D
		var hips := skeleton.find_bone("hips")
		if hips >= 0:
			var rest_pose := skeleton.get_bone_rest(hips)
			var turn := Quaternion.IDENTITY
			var move := Vector3.ZERO
			if not frame.is_empty():
				turn = frame[0][0]
				move = frame[0][1] * unit
			skeleton.set_bone_pose_rotation(hips, rest_pose.basis.get_rotation_quaternion() * turn)
			skeleton.set_bone_pose_position(hips, rest_pose.origin + move)
		var spine := skeleton.find_bone("spine")
		if spine >= 0:
			var base := skeleton.get_bone_rest(spine).basis.get_rotation_quaternion()
			skeleton.set_bone_pose_rotation(spine, base * Quaternion(Vector3.UP, twist if frame.is_empty() else 0.0))
		var head := skeleton.find_bone("head")
		if head >= 0:
			var rest_pose := skeleton.get_bone_rest(head)
			var turn := Quaternion(Vector3.UP, -twist * 0.8)
			var move := Vector3.ZERO
			if not frame.is_empty():
				turn = frame[1][0]
				move = frame[1][1] * unit
			skeleton.set_bone_pose_rotation(head, rest_pose.basis.get_rotation_quaternion() * turn)
			skeleton.set_bone_pose_position(head, rest_pose.origin + move)
		# bone, walk pose, emote part, T-pose correction
		for item in [["armL", "arm_r", 3, -down], ["armR", "arm_l", 2, down], ["legL", "leg_r", 5, 0.0], ["legR", "leg_l", 4, 0.0]]:
			var bone := skeleton.find_bone(item[0])
			if bone >= 0:
				var rest_pose := skeleton.get_bone_rest(bone)
				var base := rest_pose.basis.get_rotation_quaternion()
				var turn: Quaternion = Quaternion(Vector3.RIGHT, pose[item[1]]) if frame.is_empty() else frame[item[2]][0]
				skeleton.set_bone_pose_rotation(bone, base * turn * Quaternion(Vector3.BACK, item[3]))
				var move := Vector3.ZERO if frame.is_empty() else (frame[item[2]][1] as Vector3) * unit
				skeleton.set_bone_pose_position(bone, rest_pose.origin + move)
		var tail := skeleton.find_bone("tail")
		if tail >= 0:
			var base := skeleton.get_bone_rest(tail).basis.get_rotation_quaternion()
			skeleton.set_bone_pose_rotation(tail, base * Quaternion(Vector3.UP, 0.22 * sin(clock * 2.6)))

func _rebuild() -> void:
	stop_emote()
	if model:
		remove_child(model)
		model.queue_free()
		model = null
	if skin_id == "default":
		model = Blocky.build(look)
		rest.clear()
		for part in Emotes.PARTS:
			rest[part] = (model.get_node(part) as Node3D).position
		var tall := clampf(float(look.get("body", {}).get("height", 1.0)), 0.9, 1.1)
		model.scale = Vector3.ONE * (tall * HEIGHT / Blocky.UNITS_TALL)
		add_child(model)
		return
	var scene := load(SKINS[skin_id]["path"]) as PackedScene
	if scene == null:
		return
	model = scene.instantiate() as Node3D
	add_child(model)
	_fit()
	if skin_id == "furry":
		_lower_arms(1.45)

func _fit() -> void:
	var box := AABB()
	var first := true
	var to_local := global_transform.affine_inverse()
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = to_local * m.global_transform * m.get_aabb()
		box = a if first else box.merge(a)
		first = false
	if box.size.y > 0.001:
		var k := HEIGHT / box.size.y
		model.scale = Vector3.ONE * k
		model.position.y = -box.position.y * k

# The furry model is made in a T-pose; bring its arms down like the web version does.
func _lower_arms(angle: float) -> void:
	for s in model.find_children("*", "Skeleton3D", true, false):
		var skeleton := s as Skeleton3D
		for pair in [["armL", -angle], ["armR", angle]]:
			var bone := skeleton.find_bone(pair[0])
			if bone >= 0:
				var base := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
				skeleton.set_bone_pose_rotation(bone, base * Quaternion(Vector3.BACK, pair[1]))
