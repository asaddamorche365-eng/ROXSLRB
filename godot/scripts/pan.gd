extends Node
# Car/Pan plan 1.1 - the frying pan in my right hand. A "Pan" button (left of Fly) takes it out / puts it away.
# 1.2-1.5 (swing, hit the partner, fall after 2-3 hits) build on this. No sound.
# The glb is flat (long axis = raw x, thin axis = raw y); the loader finds the handle end, so the model is
# turned to lie along the forearm: handle in the fist, pan head pointing forward.

const LENGTH := 0.5            # metres, handle end to far rim
const SCENE := "res://assets/models/frying_pan.glb"

var player: CharacterBody3D
var net_sync: Node
var social: Node
var hit_button: Button
var swinging := false
var hits := 0              # hits I took (2-3 and I fall)
var hits_need := 2
var last_hit := -99.0
const HIT_RANGE := 2.8
const RESET_AFTER := 5.0
var button: Button
var equipped := false
var pan_node: Node3D
var _scene: PackedScene
var _fit := {}     # cached: size, centre, handle sign
var _check := 0.0

func _ready() -> void:
	_scene = load(SCENE) as PackedScene

func make_button(ui: Node) -> void:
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
	hit_button = Button.new()
	hit_button.text = "Hit"
	hit_button.focus_mode = Control.FOCUS_NONE
	hit_button.visible = false
	hit_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hit_button.offset_left = -440
	hit_button.offset_right = -290
	hit_button.offset_top = -200
	hit_button.offset_bottom = -124
	hit_button.add_theme_font_size_override("font_size", 32)
	hit_button.pressed.connect(swing)
	ui.add_child(hit_button)

func toggle() -> void:
	equipped = not equipped
	if button:
		button.text = "Put away" if equipped else "Pan"
	if hit_button:
		hit_button.visible = equipped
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
	# raw x (long) -> forward (+Z), raw y (thin, the pan face) -> up (+Y), raw z -> left; turned 180 deg
	# round Y when the handle is at +x
	var b := Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0))
	if handle_sign > 0.0:
		b = b * Basis(Vector3.UP, PI)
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

# ---------- 1.2 / 1.3 swing and hit ----------

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H:
		swing()

func _nearest() -> String:
	if net_sync == null:
		return ""
	var best := ""
	var best_d := HIT_RANGE
	for id in net_sync.remotes:
		var r = net_sync.remotes[id]
		if r == null or not is_instance_valid(r):
			continue
		var d: float = (r.position - player.position).length()
		if d < best_d:
			best_d = d
			best = id
	return best

func swing() -> void:
	if not equipped or swinging or player.locked or player.character.act_type != "":
		return
	swinging = true
	player.character.start_act("pan")
	var target := _nearest()
	if target != "":   # turn to face the partner
		var r = net_sync.remotes[target]
		var d: Vector3 = r.position - player.position
		player.character.rotation.y = atan2(-d.x, -d.z)
	await get_tree().create_timer(0.36).timeout   # the smash lands
	if target != "" and Live.players.has(target):
		Live.send_event(target, {"type": "pan"})
		Fx.play("pan_hit")   # one clang when the pan lands (the other player hears their own when it hits them)
		Fx.buzz(40)
	await get_tree().create_timer(0.42).timeout
	if player.character.act_type == "pan":
		player.character.stop_act()
	swinging = false

# ---------- 1.4 / 1.5 somebody hit me ----------

func on_hit(from: String) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - last_hit > RESET_AFTER:
		hits = 0
		hits_need = 2 + randi() % 2   # 2 or 3 hits
	last_hit = now
	if not social.act.is_empty():
		return   # already down
	hits += 1
	Fx.play("pan_hit")
	Fx.buzz(60)
	if hits >= hits_need:
		hits = 0
		social._toast(social._name_of(from) + " knocked you down with a pan!")
		social.quiet_fall = true   # only the pan clang, not the extra thud
		social._start_pair("fall", from, social.KICK_GAP)
		social.quiet_fall = false
	else:
		social._toast(social._name_of(from) + " hit you with a pan!")
