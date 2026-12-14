extends Node
# Car/Pan plan 1.1 - the frying pan in my right hand. A "Pan" button (left of Fly) takes it out / puts it away.
# 1.2-1.5 (swing, hit the partner, fall after 2-3 hits) build on this. No sound.
# The glb is flat (long axis = raw x, thin axis = raw z); the loader finds the handle end, so the model is
# turned to lie along the forearm: handle in the fist, pan head pointing forward.

const LENGTH := 0.5            # metres, handle end to far rim
const SCENE := "res://assets/models/frying_pan.glb"

var player: CharacterBody3D
var button: Button
var equipped := false
var pan_node: Node3D
var _scene: PackedScene
var _fit := {}     # cached: size, centre, handle sign
var _check := 0.0

func _ready() -> void:
	_scene = load(SCENE) as PackedScene

func make_button(ui: Control) -> void:
	button = Button.new()
	button.text = "Pan"
	button.focus_mode = Control.FOCUS_NONE
	button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	button.offset_left = -494
	button.offset_right = -344
	button.offset_top = 24
	button.offset_bottom = 92
	button.add_theme_font_size_override("font_size", 28)
	button.pressed.connect(toggle)
	ui.add_child(button)

func toggle() -> void:
	equipped = not equipped
	if button:
		button.text = "Put away" if equipped else "Pan"
	_attach()

func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.4
	# the model is rebuilt when the skin changes: hang the pan on again
	if equipped and (pan_node == null or not is_instance_valid(pan_node) or not pan_node.is_inside_tree()):
		_attach()

# Hand node: Classic = ArmR/Elbow/Wrist; glb skins = a bone attachment on armR.
func _hand() -> Node3D:
	var model: Node3D = player.character.model
	if model == null:
		return null
	if player.character.skin_id == "default":
		return model.get_node_or_null("ArmR/Elbow/Wrist") as Node3D
	for s in model.find_children("*", "Skeleton3D", true, false):
		var sk := s as Skeleton3D
		var bone := sk.find_bone("armR")
		if bone < 0:
			continue
		var att := BoneAttachment3D.new()
		att.bone_name = "armR"
		sk.add_child(att)
		return att
	return null

func _attach() -> void:
	if pan_node and is_instance_valid(pan_node):
		var holder := pan_node.get_parent()
		pan_node.queue_free()
		if holder is BoneAttachment3D:
			holder.queue_free()
	pan_node = null
	if not equipped or _scene == null or player == null or player.character == null:
		return
	var hand := _hand()
	if hand == null:
		return
	var inst := _scene.instantiate() as Node3D
	if _fit.is_empty():
		_measure(inst)
	# pan_node (at the fist) -> inst (turned and scaled so the handle end sits in the fist)
	pan_node = Node3D.new()
	hand.add_child(pan_node)
	var s: Vector3 = hand.global_transform.basis.get_scale()
	var k := LENGTH / float(_fit["length"]) / maxf(0.0001, s.x)
	var handle_sign: float = _fit["sign"]
	# raw x -> forward (+Z), raw y -> right (+X), raw z -> up (+Y); flipped when the handle is at +x
	var b := Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
	if handle_sign > 0.0:
		b = b * Basis(Vector3.BACK, PI)
	pan_node.add_child(inst)
	inst.transform = Transform3D(b.scaled(Vector3.ONE * k), Vector3.ZERO)
	var centre: Vector3 = _fit["handle"]   # raw position of the handle end
	inst.position = -(b * centre) * k
	if player.character.skin_id == "default":
		pan_node.position = Vector3(0, -0.25, 0)
	else:
		pan_node.position = Vector3(0, 0.0, 0)

# Raw size, the handle end (the x end whose cross section is thinner) and its position.
func _measure(inst: Node3D) -> void:
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := Vector3(-1e9, -1e9, -1e9)
	var verts := PackedVector3Array()
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var to_root := _chain(mi, inst)
		var arr := mi.mesh.surface_get_arrays(0)
		for v in (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			verts.append(to_root * v)
	for v in verts:
		lo = lo.min(v)
		hi = hi.max(v)
	var size := hi - lo
	var long_axis := 0
	var end_a := {"lo": Vector2(1e9, -1e9), "n": 0}
	var end_b := {"lo": Vector2(1e9, -1e9), "n": 0}
	# thickness of both x ends (y range of the outer 15 %)
	var ya := Vector2(1e9, -1e9)
	var yb := Vector2(1e9, -1e9)
	for v in verts:
		if v.x < lo.x + size.x * 0.15:
			ya = Vector2(minf(ya.x, v.y), maxf(ya.y, v.y))
		elif v.x > hi.x - size.x * 0.15:
			yb = Vector2(minf(yb.x, v.y), maxf(yb.y, v.y))
	var handle_at_hi := (yb.y - yb.x) < (ya.y - ya.x)
	var handle := Vector3(hi.x if handle_at_hi else lo.x, (lo.y + hi.y) / 2.0, (lo.z + hi.z) / 2.0)
	_fit = {"length": size.x, "sign": 1.0 if handle_at_hi else -1.0, "handle": handle, "long": long_axis, "size": size}

func _chain(node: Node3D, up_to: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != up_to:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t
