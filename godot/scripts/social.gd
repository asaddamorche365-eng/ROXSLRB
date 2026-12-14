extends Node
# Step 9.4 / 9.5 - partner interactions in a live map, and the Sit / Stand up buttons (sitting.gd).
# Seated (9.5): sitting next to someone on a sofa / bench gives "Lap kiss"; on "yes" the asker moves onto
# the other's lap and both kiss. Then "Kiss again" or "Get down" / "Let down" (event "lapoff").
# "Head on lap": the asker sends "lieask", on "lieyes" they lie down with their head on the other's lap
# ("lie" / "pillow" poses), "lapoff" gets them up again.
# No kick while seated. A standing player and a sitting one cannot ask each other.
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
var sitting: Node
var pan: Node   # car/pan 1.4: someone hit me with a pan
var free_seat := -1
var bar: HBoxContainer
var toast: Label
var toast_tween: Tween
var near_id := ""
var asked_id := ""
var asked_until := 0.0
var asked_kind := "kiss"   # "kiss" or "lie": what I asked for
var ask_kind := "kiss"     # what I am being asked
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
	if sitting:
		sitting.end_lap()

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
		if r == null or r.seat >= 0:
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
		near_id = ""
		if Live.connected and act.is_empty() and not player.character.seated and not player.flying:
			near_id = sitting.mate() if sitting.sitting() else _nearest()
		free_seat = sitting.nearest_free() if act.is_empty() else -1
	_face_mate(delta)
	_update_bar()

# while seated, turn my head toward the neighbour during a kiss
func _face_mate(delta: float) -> void:
	if not sitting.sitting():
		return
	var want := 0.0
	if not act.is_empty() and act["type"] == "kiss" and sitting.lap_with == "":
		var r := _remote(str(act["with"]))
		if r:
			var local: Vector3 = player.character.global_basis.orthonormalized().inverse() * (r.position - player.position)
			want = clampf(atan2(local.x, local.z), -1.2, 1.2)
	player.character.head_yaw = lerpf(player.character.head_yaw, want, 1.0 - exp(-delta * 10.0))

func _update_bar() -> void:
	var seated: bool = sitting.sitting()
	var online: bool = Live.connected and not player.character.seated
	var ask := ""
	if online:
		if ask_from != "":
			ask = "answer:" + ask_from
		elif asked_id != "":
			ask = "wait:" + asked_id
		elif near_id != "":
			ask = "ask:" + near_id
	var seat_key := "stand" if seated else ("sit" if free_seat >= 0 else "")
	var key := "-" if not act.is_empty() else "%s|%s|%s|%s|%s" % [seat_key, ask, sitting.lap_with, ask_kind, player.character.sit_mode]
	if key == _bar_key:
		return
	_bar_key = key
	for c in bar.get_children():
		c.queue_free()
	if key == "-":
		return
	var resting: bool = player.character.sit_mode in ["lie", "pillow"]
	if ask.begins_with("answer:") and ask_kind == "lie":
		bar.add_child(_label(_name_of(ask_from) + " wants to rest on your lap"))
		bar.add_child(_button("Accept", Color("#27ae60"), _answer.bind("lieyes")))
		bar.add_child(_button("Not now", Color("#3a4a6b"), _answer.bind("no")))
		return
	if ask.begins_with("answer:"):
		bar.add_child(_label(_name_of(ask_from) + " wants a kiss"))
		bar.add_child(_button("Accept", Color("#27ae60"), _answer.bind("yes")))
		bar.add_child(_button("Not now", Color("#3a4a6b"), _answer.bind("no")))
		bar.add_child(_button("I'm shy", Color("#d96aa0"), _answer.bind("shy")))
		if not seated:
			bar.add_child(_button("Kick!", Color("#b03a48"), _answer.bind("kick")))
		return
	if ask.begins_with("wait:"):
		bar.add_child(_label("Waiting for " + _name_of(asked_id) + "..."))
	elif ask.begins_with("ask:") and not resting:
		var text := "Kiss " + _name_of(near_id)
		if seated:
			text = "Kiss again" if sitting.lap_with != "" else "Lap kiss " + _name_of(near_id)
		bar.add_child(_button(text, Color("#e5527f"), _ask))
		if seated and sitting.lap_with == "":
			bar.add_child(_button("Head on lap", Color("#8e5bd0"), _ask_lie))
	if sitting.lap_with != "":
		var down := "Get down" if player.character.sit_mode == "lap_top" else "Let down"
		if resting:
			down = "Get up" if player.character.sit_mode == "lie" else "Let up"
		bar.add_child(_button(down, Color("#3a4a6b"), _leave_lap))
	if seat_key == "sit":
		bar.add_child(_button("Sit", Color("#2f7fd1"), _sit))
	elif seat_key == "stand":
		bar.add_child(_button("Stand up", Color("#2f7fd1"), _stand))

# ---------- sitting ----------

func _sit() -> void:
	if act.is_empty():
		sitting.sit(free_seat)
		ask_from = ""
		asked_id = ""
		_scan = 0.0

func _stand() -> void:
	if act.is_empty():
		_tell_lap_off()
		sitting.stand()
		ask_from = ""
		asked_id = ""
		_scan = 0.0

func _leave_lap() -> void:
	if act.is_empty():
		_tell_lap_off()
		sitting.end_lap()
		asked_id = ""
		_scan = 0.0

func _tell_lap_off() -> void:
	if sitting.lap_with != "" and Live.connected:
		Live.send_event(sitting.lap_with, {"type": "lapoff"})

# ---------- requests ----------

func _ask() -> void:
	if near_id == "" or not act.is_empty() or asked_id != "":
		return
	Live.send_event(near_id, {"type": "ask"})
	asked_kind = "kiss"
	asked_id = near_id
	asked_until = Time.get_ticks_msec() / 1000.0 + ASK_WAIT
	_toast("Kiss request sent")

func _ask_lie() -> void:
	if near_id == "" or not act.is_empty() or asked_id != "":
		return
	Live.send_event(near_id, {"type": "lieask"})
	asked_kind = "lie"
	asked_id = near_id
	asked_until = Time.get_ticks_msec() / 1000.0 + ASK_WAIT
	_toast("Request sent")

func _answer(type: String) -> void:
	var from := ask_from
	ask_from = ""
	if from == "" or not act.is_empty():
		return
	Live.send_event(from, {"type": type})
	if sitting.sitting():
		match type:
			"lieyes":
				sitting.start_rest(from, false)
			"yes":
				_seated_kiss(from, false)
			"shy":
				_start_act("shy", from, 0.0)
			_:
				_toast("You said not now")
		return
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
	if type == "pan":
		if pan:
			pan.on_hit(from)
		return
	if type == "lapoff":
		if sitting.lap_with == from:
			sitting.end_lap()
		return
	if type == "ask":
		# seated requests only between neighbours, standing ones only between standing players
		var r := _remote(from)
		var wrong: bool = sitting.mate() != from if sitting.sitting() else (r != null and r.seat >= 0)
		if not act.is_empty() or wrong:
			Live.send_event(from, {"type": "no"})
			return
		ask_from = from
		ask_kind = "kiss"
		ask_until = now + ASK_SHOW
		_toast(_name_of(from) + " wants a kiss")
		Fx.play("pop")
		Fx.buzz(60)
		return
	if type == "lieask":
		if not act.is_empty() or not sitting.sitting() or sitting.lap_with != "" or sitting.mate() != from:
			Live.send_event(from, {"type": "no"})
			return
		ask_from = from
		ask_kind = "lie"
		ask_until = now + ASK_SHOW
		_toast(_name_of(from) + " wants to rest on your lap")
		Fx.play("pop")
		Fx.buzz(60)
		return
	# an answer only counts for a request I really sent, of the same kind
	if not ["yes", "lieyes", "no", "shy", "kick"].has(type) or asked_id != from or now > asked_until:
		return
	if type != "no" and (type == "lieyes") != (asked_kind == "lie"):
		return
	asked_id = ""
	match type:
		"lieyes":
			if sitting.sitting() and sitting.lap_with == "":
				sitting.start_rest(from, true)
		"yes":
			if sitting.sitting():
				_seated_kiss(from, true)
			else:
				_start_pair("kiss", from, KISS_GAP)
		"no":
			_toast(_name_of(from) + " said not now")
		"shy":
			_toast(_name_of(from) + " is feeling shy")
		"kick":
			if sitting.sitting():
				return
			_toast(_name_of(from) + " kicked you!")
			_start_pair("fall", from, KICK_GAP)

# ---------- acts ----------

# the asker sits on the other's lap (once), then both kiss without walking anywhere
func _seated_kiss(id: String, i_asked: bool) -> void:
	if sitting.lap_with == "" and not sitting.start_lap(id, i_asked):
		return
	_start_act("kiss", id, 0.0)

# both players stand `gap` apart around the midpoint, facing each other (both sides compute the same)
func _start_pair(type: String, id: String, gap: float) -> void:
	_start_act(type, id, gap)

var quiet_fall := false   # pan knock-down: pan.gd already played the clang, skip the thud

func _start_act(type: String, id: String, gap: float) -> void:
	var r := _remote(id)
	if r == null or not act.is_empty():
		return
	if type == "kiss":
		Fx.play("pop")
		Fx.buzz(60)
	elif type == "fall" or type == "kick":
		if not (quiet_fall and type == "fall"):
			Fx.play("hit")
		Fx.buzz(250 if type == "fall" else 60)
	if sitting.sitting():
		act = {"type": type, "t": 0.0, "with": id, "seated": true}
		player.character.start_act(type)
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
	act = {"type": type, "t": 0.0, "with": id, "seated": false, "p0": me, "p1": target, "ry0": ry0, "dry": wrapf(ry - ry0, -PI, PI), "ry": ry}
	player.locked = true
	player.velocity = Vector3.ZERO
	player.character.start_act(type)

func _physics_process(delta: float) -> void:
	if act.is_empty():
		return
	act["t"] += delta
	var t: float = act["t"]
	if act["seated"]:
		if t >= Acts.duration(act["type"]):
			_end_act()
		return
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
