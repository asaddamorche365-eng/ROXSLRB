extends Node

const MODELS := [
	"res://assets/models/skin_boy.glb",
	"res://assets/models/skin_girl.glb",
	"res://assets/models/skin_furry.glb"
]

func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(node: Node) -> void:
	if not node is Node3D or node.scene_file_path not in MODELS:
		return
	var actor := node.get_parent()
	if actor == null or not actor.has_method("_pose_bones"):
		return
	_attach.call_deferred(node.get_instance_id())

func _attach(instance_id: int) -> void:
	var model := instance_from_id(instance_id) as Node3D
	if model == null or not model.is_inside_tree():
		return
	var actor := model.get_parent() as Node3D
	if actor == null or actor.get("model") != model:
		return
	for child in model.find_children("*", "Skeleton3D", true, false):
		var skeleton := child as Skeleton3D
		if skeleton.has_node("AvatarGait") or skeleton.find_bone("hips") < 0:
			continue
		var gait := Gait.new()
		gait.name = "AvatarGait"
		gait.bind(actor, skeleton)
		skeleton.add_child(gait)

# Godot restores the input pose after applying skeleton modifiers.
# This keeps the gameplay poses and the imported rest transforms unchanged.
class Gait extends SkeletonModifier3D:
	var actor: Node3D
	var hips := -1
	var spine := -1
	var head := -1
	var arm_l := -1
	var arm_r := -1
	var tail := -1
	var last_clock := 0.0
	var last_phase := 0.0
	var pace := 0.0
	var air := 0.0
	var landing := 0.0
	var landing_strength := 0.0
	var offset := 0.0

	func bind(owner_actor: Node3D, skeleton: Skeleton3D) -> void:
		actor = owner_actor
		hips = skeleton.find_bone("hips")
		spine = skeleton.find_bone("spine")
		head = skeleton.find_bone("head")
		arm_l = skeleton.find_bone("armL")
		arm_r = skeleton.find_bone("armR")
		tail = skeleton.find_bone("tail")
		last_clock = float(actor.get("clock"))
		last_phase = float(actor.get("walk_phase"))
		offset = randf_range(0.0, TAU)

	func _process_modification() -> void:
		var skeleton := get_skeleton()
		if skeleton == null or not is_instance_valid(actor) or not actor.is_visible_in_tree():
			return
		var now := float(actor.get("clock"))
		var phase := float(actor.get("walk_phase"))
		var elapsed := now - last_clock
		var advance := phase - last_phase
		last_clock = now
		last_phase = phase
		if actor.get("sit_mode") != "" or actor.get("emote_id") != "" or actor.get("act_type") != "" \
				or actor.get("seated") or actor.get("skating") or actor.get("flying"):
			pace = 0.0
			air = 0.0
			landing = 0.0
			return

		var dt := clampf(elapsed, 0.0, 0.1)
		var airborne := float(actor.get("_air_time"))
		if elapsed > 0.00001:
			var target := 0.0
			if advance > 0.0 and airborne <= 0.0:
				target = clampf((advance / elapsed - 6.0) / 7.0, 0.12, 1.0)
			pace = lerpf(pace, target, 1.0 - exp(-12.0 * dt))
			if airborne > 0.0:
				landing = 0.0
			elif air > 0.12:
				landing = 0.28
				landing_strength = smoothstep(0.12, 0.65, air)
			else:
				landing = maxf(0.0, landing - dt)
			air = airborne

		var impact := sin(PI * landing / 0.28) * landing_strength
		var jump := smoothstep(0.0, 0.16, air)
		var run := smoothstep(0.45, 1.0, pace)
		var stride := sin(phase) * pace
		var shift := cos(phase) * pace
		var idle := (1.0 - pace) * (1.0 - jump)
		var breath := sin(now * 2.05 + offset) * idle
		var glance := sin(now * 0.83 + offset) * idle
		var nod := 0.018 * breath + 0.024 * cos(phase * 2.0) * pace
		var lean := 0.055 * run + 0.16 * impact - 0.04 * jump
		var roll := 0.035 * shift + 0.009 * glance

		_turn(skeleton, spine, Vector3(lean + nod, -0.045 * stride, roll))
		_turn(skeleton, head, Vector3(-0.66 * lean - nod, 0.07 * glance + 0.035 * stride, -0.75 * roll))
		_turn(skeleton, arm_l, Vector3(-0.09 * run + 0.13 * impact, 0.0, 0.045 * run + 0.012 * breath))
		_turn(skeleton, arm_r, Vector3(-0.09 * run + 0.13 * impact, 0.0, -0.045 * run - 0.012 * breath))
		_turn(skeleton, tail, Vector3(0.12 * jump - 0.08 * impact, 0.13 * shift, 0.0))

		# Convert metres to skeleton units, accounting for the fitted model scale.
		var scale_y := maxf(skeleton.global_basis.y.length(), 0.001)
		var rise := (0.5 + 0.5 * cos(phase * 2.0)) * (0.016 * pace + 0.024 * run)
		var move := Vector3(0.013 * shift, rise - 0.018 * impact, 0.0)
		skeleton.set_bone_pose_position(hips, skeleton.get_bone_pose_position(hips) + move / scale_y)

	func _turn(skeleton: Skeleton3D, bone: int, angles: Vector3) -> void:
		if bone < 0:
			return
		var base := skeleton.get_bone_pose_rotation(bone)
		skeleton.set_bone_pose_rotation(bone, (base * Quaternion.from_euler(angles)).normalized())
