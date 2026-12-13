extends Node3D
# Step 4.1 - loads a skin .glb, stands it on y=0 at HEIGHT metres, switches skins.
# Same ids as the web version (web/skins.js, state field "ch"). Add this node to the tree before set_skin().

const SKINS := {
	"boy": {"name": "Fox Boy", "path": "res://assets/models/skin_boy.glb"},
	"girl": {"name": "Sweater Girl", "path": "res://assets/models/skin_girl.glb"},
	"furry": {"name": "Furry", "path": "res://assets/models/skin_furry.glb"},
}
const HEIGHT := 1.8

var skin_id := ""
var model: Node3D

# The chosen skin is kept on the phone (the server avatar has no skin field).
static func saved_skin(avatar: Variant, stored: String) -> String:
	if SKINS.has(stored):
		return stored
	if typeof(avatar) == TYPE_DICTIONARY and avatar.get("gender", "") == "female":
		return "girl"
	return "boy"

func set_skin(id: String) -> void:
	if not SKINS.has(id) or id == skin_id:
		return
	var scene := load(SKINS[id]["path"]) as PackedScene
	if scene == null:
		return
	if model:
		model.queue_free()
	skin_id = id
	model = scene.instantiate() as Node3D
	add_child(model)
	_fit()
	if id == "furry":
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
