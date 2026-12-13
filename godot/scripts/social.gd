extends Node
# Step 9.4 - partner interactions in a live map (standing ones; lap / seated come with sitting, 9.5).
# Protocol (events go through Live.send_event, the server adds "from"; names as in the web game):
#   ask   I ask the nearest player for a kiss          -> they see Accept / Not now / I'm shy / Kick
#   yes   accepted -> both walk to the midpoint, face each other, "kiss" (hearts)
#   no    declined -> toast
#   shy   shy      -> the answerer plays "shy" (hands to face), the asker gets a toast
#   kick  kicks    -> the answerer plays "kick", the asker gets "fall" (tumble + dizzy stars)
# An answer only counts when I really asked that player in the last 11 s. While an act plays the
# player is locked (player.locked) and the pose is broadcast through the state field "ac" (net_sync.gd).

const Acts := preload("res://scripts/acts.gd")
const RANGE := 5.0         # metres: the nearest player closer than this gets the Kiss button
const KISS_GAP := 0.85     # metres between the two while kissing
const KICK_GAP := 2.4
const WALK_IN := 0.5       # seconds to walk to the act spot
const ASK_WAIT := 11.0
const ASK_SHOW := 10.0

var player: CharacterBody3D
var net_sync: Node
var bar: HBoxContainer
var toast: Label
var toast_tween: Tween
var near_id := ""
var asked_id := ""
var asked_until := 0.0
var ask_from := ""
var ask_until := 0.0
var act := {}
var _bar_key := "-"
var _scan := 0.0

func _ready() -> void:
	Live.event_received.connect(_on_event)
	Live.closed.connect(func(_c, _r): _reset())
	var ui := CanvasLayer.new()
	ui.layer = 3
	add_child(ui)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)
	bar = HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_top = -120
	bar.offset_bottom = -28
	bar.add_theme_constant_override("separation", 12)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(bar)
	toast = Label.new()
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast.offset_top = 96
	toast.add_theme_font_size_override("font_size", 28)
	toast.add_theme_stylebox_override("normal", _box(Color("#0a162eee"), 18, 16))
	toast.visible = false
	root.add_child(toast)

func _reset() -> void:
	near_id = ""
	asked_id = ""
	ask_from = ""
	if not act.is_empty():
		_end_act()

# ---------- who is around ----------

func _remote(id: String) -> Node3D:
	var r = net_sync.remotes.get(id) if net_sync else null
	return r if r and is_instance_valid(r) else null

func _name_of(id: String) -> String:
	return str(Live.players.get(id, "Player"))

func _nearest() -> String:
	if net_sync == null or player == null:
		return ""
	var best := ""
	var best_d := RANGE
	for id in net_sync.remotes:
		var r := _remote(id)
		if r == null:
			continue
		var d := Vector2(r.position.x - player.position.x, r.position.z - player.position.z).length()
		if d < best_d:
			best_d = d
			best = id
	return best

func _process(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if ask_from != "" and (now > ask_until or _remote(ask_from) == null):
		ask_from = ""
	if asked_id != "" and now > asked_until:
		asked_id = ""
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.2
		near_id = _nearest() if Live.connected and act.is_empty() and not player.character.seated else ""
	_update_bar()

func _update_bar() -> void:
	var key := "-"
	if not act.is_empty() or not Live.connected or player.character.seated:
		key = "-"
	elif ask_from != "":
		key = "answer:" + ask_from
	elif asked_id != "":
		key = "wait:" + asked_id
	elif near_id != "":
		key = "ask:" + near_id
	if key == _bar_key:
		return
	_bar_key = key
	for c in bar.get_children():
		c.queue_free()
	if key.begins_with("answer:"):
		bar.add_child(_label(_name_of(ask_from) + " wants a kiss"))
		bar.add_child(_button("Accept", Color("#27ae60"), _answer.bind("yes")))
		bar.add_child(_button("Not now", Color("#3a4a6b"), _answer.bind("no")))
		bar.add_child(_button("I'm shy", Color("#d96aa0"), _answer.bind("shy")))
		bar.add_child(_button("Kick!", Color("#b03a48"), _answer.bind("kick")))
	elif key.begins_with("wait:"):
		bar.add_child(_label("Waiting for " + _name_of(asked_id) + "..."))
	elif key.begins_with("ask:"):
		bar.add_child(_button("Kiss " + _name_of(near_id), Color("#e5527f"), _ask))

# ---------- requests ----------

func _ask() -> void:
	if near_id == "" or not act.is_empty() or asked_id != "":
		return
	Live.send_event(near_id, {"type": "ask"})
	asked_id = near_id
	asked_until = Time.get_ticks_msec() / 1000.0 + ASK_WAIT
	_toast("Kiss request sent")

func _answer(type: String) -> void:
	var from := ask_from
	ask_from = ""
	if from == "" or not act.is_empty():
		return
	Live.send_event(from, {"type": type})
	match type:
		"yes":
			_start_pair("kiss", from, KISS_GAP)
		"shy":
			_start_act("shy", from, 0.0)
		"kick":
			_start_pair("kick", from, KICK_GAP)
		_:
			_toast("You said not now")

func _on_event(ev: Dictionary) -> void:
	var from := str(ev.get("from", ""))
	var type := str(ev.get("type", ""))
	if from == "" or from == Live.my_id or not Live.players.has(from):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if type == "ask":
		if not act.is_empty():
			Live.send_event(from, {"type": "no"})
			return
		ask_from = from
		ask_until = now + ASK_SHOW
		_toast(_name_of(from) + " wants a kiss")
		return
	# an answer only counts for a request I really sent
	if not ["yes", "no", "shy", "kick"].has(type) or asked_id != from or now > asked_until:
		return
	asked_id = ""
	match type:
		"yes":
			_start_pair("kiss", from, KISS_GAP)
		"no":
			_toast(_name_of(from) + " said not now")
		"shy":
			_toast(_name_of(from) + " is feeling shy")
		"kick":
			_toast(_name_of(from) + " kicked you!")
			_start_pair("fall", from, KICK_GAP)

# ---------- acts ----------

# both players stand `gap` apart around the midpoint, facing each other (both sides compute the same)
func _start_pair(type: String, id: String, gap: float) -> void:
	_start_act(type, id, gap)

func _start_act(type: String, id: String, gap: float) -> void:
	var r := _remote(id)
	if r == null or not act.is_empty():
		return
	var me := player.position
	var d := Vector3(me.x - r.position.x, 0, me.z - r.position.z)
	var dir := d.normalized() if d.length() > 0.01 else Vector3(0, 0, 1)
	var target := me
	if gap > 0.0:
		var mid := (me + r.position) / 2.0
		target = Vector3(mid.x + dir.x * gap / 2.0, me.y, mid.z + dir.z * gap / 2.0)
	var ry := atan2(-dir.x, -dir.z)   # facing the other player
	var ry0: float = player.character.rotation.y
	act = {"type": type, "t": 0.0, "p0": me, "p1": target, "ry0": ry0, "dry": wrapf(ry - ry0, -PI, PI), "ry": ry}
	player.locked = true
	player.velocity = Vector3.ZERO
	player.character.start_act(type)

func _physics_process(delta: float) -> void:
	if act.is_empty():
		return
	act["t"] += delta
	var t: float = act["t"]
	var u := smoothstep(0.0, WALK_IN, t)
	var pos: Vector3 = (act["p0"] as Vector3).lerp(act["p1"], u)
	var back := -Vector3(sin(act["ry"]), 0, cos(act["ry"])) * Acts.slide(act["type"], t * 1000.0)
	player.position = Vector3(pos.x + back.x, player.position.y, pos.z + back.z)
	player.velocity = Vector3.ZERO
	player.character.rotation.y = float(act["ry0"]) + float(act["dry"]) * u
	if t >= Acts.duration(act["type"]):
		_end_act()

func _end_act() -> void:
	act = {}
	player.locked = false
	player.character.stop_act()

func _exit_tree() -> void:
	if Live.event_received.is_connected(_on_event):
		Live.event_received.disconnect(_on_event)

# ---------- small UI helpers ----------

func _toast(msg: String) -> void:
	toast.text = msg
	toast.visible = true
	toast.modulate.a = 1.0
	if toast_tween:
		toast_tween.kill()
	toast_tween = create_tween()
	toast_tween.tween_interval(2.2)
	toast_tween.tween_property(toast, "modulate:a", 0.0, 0.4)
	toast_tween.tween_callback(toast.hide)

func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_stylebox_override("normal", _box(Color("#0a162eee"), 18, 14))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l

func _button(text: String, c: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(150, 72)
	b.add_theme_font_size_override("font_size", 26)
	for st in ["normal", "hover"]:
		b.add_theme_stylebox_override(st, _box(c, 22, 10))
	b.add_theme_stylebox_override("pressed", _box(c.darkened(0.25), 22, 10))
	b.pressed.connect(cb)
	return b

func _box(c: Color, radius: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s
