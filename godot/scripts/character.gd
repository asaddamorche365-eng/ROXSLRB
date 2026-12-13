extends Node3D
# Step 4.1 - loads a skin .glb, stands it on y=0 at HEIGHT metres, switches skins.
# Same ids as the web version (web/skins.js, state field "ch"). Add this node to the tree before set_skin().

const Blocky := preload("res://scripts/blocky.gd")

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

# The .glb skins face the same way; their "L" bones are on +x (our "r" side).
func _pose_bones() -> void:
	var down := 1.45 if skin_id == "furry" else 0.0
	for s in model.find_children("*", "Skeleton3D", true, false):
		var skeleton := s as Skeleton3D
		for item in [["armL", "arm_r", -down], ["armR", "arm_l", down], ["legL", "leg_r", 0.0], ["legR", "leg_l", 0.0]]:
			var bone := skeleton.find_bone(item[0])
			if bone >= 0:
				var rest := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
				skeleton.set_bone_pose_rotation(bone, rest * Quaternion(Vector3.RIGHT, pose[item[1]]) * Quaternion(Vector3.BACK, item[2]))
		var tail := skeleton.find_bone("tail")
		if tail >= 0:
			var rest := skeleton.get_bone_rest(tail).basis.get_rotation_quaternion()
			skeleton.set_bone_pose_rotation(tail, rest * Quaternion(Vector3.UP, 0.22 * sin(clock * 2.6)))

func _rebuild() -> void:
	if model:
		remove_child(model)
		model.queue_free()
		model = null
	if skin_id == "default":
		model = Blocky.build(look)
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
				var rest := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
				skeleton.set_bone_pose_rotation(bone, rest * Quaternion(Vector3.BACK, pair[1]))
