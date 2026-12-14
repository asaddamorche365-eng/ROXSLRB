extends Node
# Step 17.1 - TEST CHARACTER for Solo Play: a fake second player so kiss / kick / shy / chat / flying
# can be tried on one phone. Menu > "Test character" adds it; it goes through the real code
# (Live loopback -> net_sync -> RemotePlayer, social.gd, chat bubbles), only the network is missing.
#   - follows me (walks 5.5 m/s, flies when I fly), turns to face me when close
#   - I ask for a kiss -> it answers yes, shy, kick, yes, shy, kick... (like the bot of the web game)
#   - Menu > "Test character asks me" -> it asks me (Accept / Not now / I'm shy / Kick!)
#   - it answers my chat lines ("you said: ...")
#   - 17.3: rides behind me on the dragon; sits next to me when I sit (kiss / shy / lap kiss work seated)

const Acts := preload("res://scripts/acts.gd")
const Character := preload("res://scripts/character.gd")
const ID := "bot"
const UNIT := 1.8 / 5.25
const WALK := 5.5
const SIDE := 2.2          # metres to my right
const FOLLOW_AT := 1.8     # start walking when I am this far from my spot
const SEND_EVERY := 0.08

var player: CharacterBody3D
var sitting: Node          # sitting.gd (my seat)
var seat := -1             # the bot's seat, -1 = not sitting
var seat_mode := ""        # "sit" / "lap_top" / "lap_bottom" / "lie" / "pillow"
var stool := false
var riding := false
var _snap := false         # no network smoothing: glued to the dragon / seat
var pos := Vector3.ZERO
var ry := 0.0
var y_smooth := 0.0
var flying := false
var act := {}
var _send := 0.0
var _turn := 0
var _moving := false

func _ready() -> void:
	process_priority = 100   # after dragon.gd has moved me, so the bot does not trail behind
	Live.start_loopback()
	Live.bot_event.connect(_on_event)
	Live.bot_chat.connect(_on_chat)
	var r: float = player.character.rotation.y
	pos = player.position + Vector3(sin(r), 0, cos(r)) * 2.6
	pos.y = _ground()
	y_smooth = pos.y
	ry = atan2(player.position.x - pos.x, player.position.z - pos.z)
	Live.player_joined.emit(ID, "Test Bot")
	_emit_state()
	Live.chat_received.emit(ID, "Test Bot", "Hi! I am the test character")

func _exit_tree() -> void:
	Live.stop_loopback()

# height of the ground under the bot (the world has hills / stairs)
func _ground() -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, player.position.y + 6.0, pos.z), Vector3(pos.x, player.position.y - 30.0, pos.z))
	q.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	return float(hit["position"].y) if not hit.is_empty() else player.position.y

# on the dragon: glued behind me, every frame
func _process(delta: float) -> void:
	if player != null and player.in_car != null:   # passenger seat of my car
		riding = true
		seat = -1
		seat_mode = ""
		act = {}
		pos = player.in_car.seat_pos(true)
		ry = player.in_car.rotation.y
		y_smooth = pos.y
		_snap = true
		_emit_state()
		return
	if player == null or not player.on_dragon:
		return
	riding = true
	seat = -1
	seat_mode = ""
	act = {}
	var body: Basis = player.character.global_basis.orthonormalized()
	var hips := Vector3(0, 0.9, 0)
	pos = player.position + hips + body * Vector3(0, 0.05, -0.75) - hips
	ry = player.character.rotation.y
	y_smooth = pos.y
	_snap = true
	_emit_state()

func _physics_process(delta: float) -> void:
	if player == null or player.on_dragon or player.in_car != null:
		return
	if riding:
		riding = false
		y_smooth = pos.y
		_snap = false
	if sitting and sitting.sitting():
		_stay_seated(delta)
	else:
		if seat >= 0:   # I stood up: the bot gets up too
			seat = -1
			seat_mode = ""
			act = {}
			pos = player.position + Vector3(1.2, 0, 0)
			y_smooth = _ground()
		_follow(delta)
	_send += delta
	if _send >= SEND_EVERY:
		_send = 0.0
		_emit_state()
	_snap = false

# a free seat next to mine (sofa / bench), else the nearest other one within reach
func _find_seat() -> Node3D:
	var mine: Node3D = sitting._seat(sitting.seat)
	if mine == null:
		return null
	var best: Node3D = null
	var best_d := 5.0
	for m in sitting._seats():
		if m == mine:
			continue
		var d: float = mine.global_position.distance_to(m.global_position)
		if sitting.neighbours(mine, m):
			d -= 10.0
		if d < best_d:
			best_d = d
			best = m
	return best

func _stay_seated(delta: float) -> void:
	var m: Node3D = sitting._seat(seat) if seat >= 0 else null
	if m == null:
		m = _find_seat()
		if m == null:
			_follow(delta)   # no free seat here: waits beside me
			return
		seat = m.get_meta("id")
		seat_mode = "sit"
		act = {}
		_snap = true
	flying = false
	stool = str(m.get_meta("kind")) == "stool"
	var yaw := m.global_rotation.y
	if seat_mode == "lap_top":
		var mine: Node3D = sitting._seat(sitting.seat)
		if mine:
			yaw = mine.global_rotation.y
			pos = mine.global_position + Vector3(sin(yaw), 0, cos(yaw)) * 1.36 * UNIT - Vector3(0, 1.35 * UNIT, 0)
			ry = yaw + PI / 2.0
	elif seat_mode == "lie" and sitting._seat(sitting.seat):
		var p: Array = sitting.lie_pose(m, sitting._seat(sitting.seat))
		pos = p[0]
		ry = p[1]
	else:
		pos = m.global_position - Vector3(0, 1.9 * UNIT, 0)
		ry = yaw
	y_smooth = pos.y
	if not act.is_empty():
		act["t"] += delta
		if act["t"] >= Acts.duration(act["type"]):
			act = {}

func _follow(delta: float) -> void:
	if act.is_empty():
		flying = player.flying
		var to_me := Vector3(player.position.x - pos.x, 0, player.position.z - pos.z)
		# stands beside me (to my right), not behind the camera
		var yaw: float = player.character.rotation.y
		var spot := player.position + Vector3(cos(yaw), 0, -sin(yaw)) * SIDE
		var to_spot := Vector3(spot.x - pos.x, 0, spot.z - pos.z)
		var d := to_spot.length()
		_moving = d > FOLLOW_AT or (_was_moving and d > 0.4)
		if _moving:
			var speed := Character.FLY_SPEED if flying else WALK
			pos += to_spot.normalized() * minf(speed * delta, d)
			ry = lerp_angle(ry, atan2(to_spot.x, to_spot.z), minf(1.0, delta * 10.0))
		elif to_me.length() > 0.3:
			ry = lerp_angle(ry, atan2(to_me.x, to_me.z), minf(1.0, delta * 6.0))
		_was_moving = _moving
		var want_y := (player.position.y + 0.2) if flying else _ground()
		y_smooth = lerpf(y_smooth, want_y, minf(1.0, delta * (5.0 if flying else 12.0)))
		pos.y = y_smooth
	else:
		_run_act(delta)

var _was_moving := false

func _emit_state() -> void:
	var st := {
		"v": 2, "x": pos.x, "y": pos.y, "z": pos.z, "ry": ry,
		"air": flying and not riding and seat < 0, "sd": riding, "sm": seat_mode, "si": seat, "st": stool, "hy": 0.0, "em": "",
		"fl": flying and act.is_empty() and not riding and seat < 0, "ac": str(act.get("type", "")), "sk": "girl", "snap": _snap,
	}
	Live.state_received.emit(ID, st)

# ---------- acts: both stand `gap` apart around the midpoint (same maths as social.gd, other side) ----------

var pan_hits := 0
var pan_need := 2
var pan_last := -99.0

func _start_act(type: String, gap: float) -> void:
	if not act.is_empty() or riding:
		return
	if seat >= 0:   # seated: the body stays on the seat, only the pose plays
		act = {"type": type, "t": 0.0}
		return
	var me := player.position
	var d := Vector3(pos.x - me.x, 0, pos.z - me.z)   # from me to the bot
	var dir := d.normalized() if d.length() > 0.01 else Vector3(0, 0, -1)
	var target := pos
	if gap > 0.0:
		var mid := (me + pos) / 2.0
		target = Vector3(mid.x + dir.x * gap / 2.0, pos.y, mid.z + dir.z * gap / 2.0)
	var ry1 := atan2(-dir.x, -dir.z)
	act = {"type": type, "t": 0.0, "p0": pos, "p1": target, "ry0": ry, "dry": wrapf(ry1 - ry, -PI, PI), "ry1": ry1}

func _run_act(delta: float) -> void:
	act["t"] += delta
	var t: float = act["t"]
	var u := smoothstep(0.0, 0.5, t)
	var p: Vector3 = (act["p0"] as Vector3).lerp(act["p1"], u)
	var back := -Vector3(sin(act["ry1"]), 0, cos(act["ry1"])) * Acts.slide(act["type"], t * 1000.0)
	pos = Vector3(p.x + back.x, p.y, p.z + back.z)
	ry = float(act["ry0"]) + float(act["dry"]) * u
	if t >= Acts.duration(act["type"]):
		act = {}
		y_smooth = pos.y

# ---------- what I send to the bot (Live.send_event / send_chat in loopback) ----------

func _on_event(to_id: String, ev: Dictionary) -> void:
	if to_id != ID:
		return
	match str(ev.get("type", "")):
		"ask":
			await get_tree().create_timer(0.7).timeout
			if not is_inside_tree():
				return
			var replies := ["yes", "shy"] if seat >= 0 else ["yes", "shy", "kick"]
			var reply: String = replies[_turn % replies.size()]
			_turn += 1
			Live.event_received.emit({"type": reply, "from": ID})
			match reply:
				"yes":
					if seat >= 0 and seat_mode == "sit":
						seat_mode = "lap_bottom"   # I asked, so I am the one on the lap
					_start_act("kiss", 0.85)
				"shy":
					_start_act("shy", 0.0)
				"kick":
					_start_act("kick", 2.4)
		"lieask":   # I want to rest my head on its lap: it says yes
			await get_tree().create_timer(0.7).timeout
			if not is_inside_tree() or seat < 0:
				return
			seat_mode = "pillow"
			act = {}
			Live.event_received.emit({"type": "lieyes", "from": ID})
		"lieyes":   # I let the bot rest its head on my lap
			if seat >= 0:
				seat_mode = "lie"
				_snap = true
		"yes":   # I accepted the bot's request
			if seat >= 0 and seat_mode == "sit":
				seat_mode = "lap_top"
				_snap = true
			_start_act("kiss", 0.85)
		"lapoff":
			if seat >= 0:
				seat_mode = "sit"
				_snap = true
		"kick":  # I kicked the bot
			_start_act("fall", 2.4)
		"pan":   # car/pan 1.4: hit with a pan; 2-3 hits and the bot falls
			var now := Time.get_ticks_msec() / 1000.0
			if now - pan_last > 5.0:
				pan_hits = 0
				pan_need = 2 + randi() % 2
			pan_last = now
			pan_hits += 1
			if pan_hits >= pan_need and act.is_empty():
				pan_hits = 0
				_start_act("fall", 2.4)

var _asks := 0

func ask_me() -> void:
	if act.is_empty():
		_asks += 1   # seated next to me it takes turns: head on my lap, then a kiss
		var type := "lieask" if seat >= 0 and seat_mode == "sit" and _asks % 2 == 1 else "ask"
		Live.event_received.emit({"type": type, "from": ID})

func _on_chat(text: String) -> void:
	await get_tree().create_timer(0.9).timeout
	if is_inside_tree():
		Live.chat_received.emit(ID, "Test Bot", "you said: " + text.substr(0, 60))
