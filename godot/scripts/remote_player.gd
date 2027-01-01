extends Node3D
# Step 8.2 - another player in the live map. Gets state snapshots from net_sync.gd and shows them
# smoothly: the player is drawn ~0.12 s in the past and blended between the two snapshots around that time.
# State fields (Godot client v2, metres): x y z, ry (character yaw), air (bool), sd (seated on the dragon),
#   em (emote id or ""), and now and then sk (skin id) + lk (look, see Character.saved_look).

const Character := preload("res://scripts/character.gd")
const SPEED := 16.0 * (1.8 / 5.25)
const DELAY := 0.12
const MAX_SNAPSHOTS := 10
const TELEPORT := 8.0          # a jump bigger than this (metres) is a teleport, no blending
const MUSIC_RANGE := 30.0
const Skateboard := preload("res://scripts/skateboard.gd")
const SkateSound := preload("res://scripts/skate_sound.gd")
const Car := preload("res://scripts/car.gd")
const Bike := preload("res://scripts/bike.gd")

var id := ""
var display_name := ""
var character: Node3D
var label: Label3D
var snaps: Array = []          # {t, p: Vector3, ry: float}
var air := false
var _visual_air := false
var _vertical_speed := 0.0
var _ground_offset := 0.0
var _last_target_y := 0.0
var _motion_ready := false
var seat := -1                 # 9.5 seat number, -1 = standing
var last_pos := Vector3.ZERO
var have_pos := false
var near := true               # 11.4: false = too far, not drawn or animated
var latest := Vector3.ZERO     # newest received position
var look_json := ""
var skin := ""
var viewer: Node3D             # the local player (for emote music volume)
var board: Node3D              # 12.4 skateboard (carried or ridden)
var vehicle: Node3D            # 21.2 the car / bicycle under a rider
var vehicle_kind := 0          # 0 none, 1 car, 2 bicycle
var vehicle_color := 0
var vehicle_model := Car.MODEL_ORIGINAL
var vehicle_speed := 0.0
var vehicle_steer := 0.0
var _shown_steer := 0.0
var board_mode := 0            # 0 none, 1 carried, 2 riding
var board_color := -1
var board_pitch := 0.0
var roll: Node                 # wheel sound

func setup(player_id: String, player_name: String) -> void:
	id = player_id
	display_name = player_name
	name = "Remote_" + player_id
	character = Character.new()
	add_child(character)
	label = Label3D.new()
	label.text = player_name
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.0055
	label.font_size = 56
	label.outline_size = 14
	label.position.y = 2.15
	label.no_depth_test = false
	add_child(label)

func apply_state(st: Dictionary) -> void:
	if st.has("lk") and st["lk"] is Dictionary:
		var j := JSON.stringify(st["lk"])
		if j != look_json:
			look_json = j
			character.set_look(Character.saved_look(st["lk"]))
	if st.has("sk"):
		var s := Character.saved_skin(str(st["sk"]))
		if s != skin:
			skin = s
			character.set_skin(s)
	elif skin == "":
		skin = "default"
		character.set_skin("default")
	var p := Vector3(float(st.get("x", 0.0)), float(st.get("y", 0.0)), float(st.get("z", 0.0)))
	var now := Time.get_ticks_msec() / 1000.0
	if not have_pos or (not snaps.is_empty() and (snaps.back()["p"] as Vector3).distance_to(p) > TELEPORT):
		snaps.clear()
		position = p
		last_pos = p
		have_pos = true
		_reset_motion(p)
	latest = p
	if bool(st.get("snap", false)):   # 17.3 test character glued to my dragon / seat: no smoothing
		snaps.clear()
		position = p
		last_pos = p
		character.rotation.y = float(st.get("ry", 0.0))
		_reset_motion(p)
	if not near:
		position = p   # no _process while far; social / sitting still read the position
		last_pos = p
	snaps.append({"t": now, "p": p, "ry": float(st.get("ry", 0.0)), "air": bool(st.get("air", false))})
	while snaps.size() > MAX_SNAPSHOTS:
		snaps.pop_front()
	air = bool(st.get("air", false))
	character.seated = bool(st.get("sd", false))
	seat = int(st.get("si", -1))   # 9.5
	character.sit_stool = bool(st.get("st", false))
	character.head_yaw = clampf(float(st.get("hy", 0.0)), -1.6, 1.6)
	var sm := str(st.get("sm", ""))
	character.set_sit(sm if sm in ["sit", "lap_top", "lap_bottom", "lie", "pillow", "bike"] else "")
	character.flying = bool(st.get("fl", false))   # 16.1
	var ac := str(st.get("ac", ""))   # 9.4 partner act
	if ac != character.act_type:
		if ac == "":
			character.stop_act()
		else:
			character.start_act(ac)
	_apply_board(st)
	_apply_vehicle(st)
	var em := str(st.get("em", ""))
	if ac == "" and em != character.emote_id:
		if em == "":
			character.stop_emote()
		else:
			character.start_emote(em)

# 21.2 - vh (0 none / 1 car / 2 bicycle), vc (bike colour), vs (speed m/s), vp (pedal angle)
# Optional vm (car model) and va (steering angle); absent on original cars.
func _apply_vehicle(st: Dictionary) -> void:
	var kind := int(st.get("vh", 0))
	var color := clampi(int(st.get("vc", 0)), 0, Bike.COLORS.size() - 1)
	var model := Car.MODEL_ORIGINAL
	if kind == 1 and int(st.get("vm", 0)) == Car.MODEL_GT:
		model = Car.MODEL_GT
	vehicle_speed = float(st.get("vs", 0.0))
	vehicle_steer = 0.0
	if model == Car.MODEL_GT:
		vehicle_steer = clampf(float(st.get("va", 0.0)), -Car.GT_STEER, Car.GT_STEER)
	if kind == 2:
		character.bike_phase = float(st.get("vp", 0.0))
		character.bike_speed = absf(vehicle_speed)
	if kind != vehicle_kind or (kind == 2 and color != vehicle_color) or model != vehicle_model:
		if vehicle:
			vehicle.queue_free()
			vehicle = null
		vehicle_kind = kind
		vehicle_color = color
		vehicle_model = model
		_shown_steer = vehicle_steer
		if kind == 1:
			vehicle = Car.make_visual(vehicle_model)
		elif kind == 2:
			vehicle = Bike.make_model(Color(Bike.COLORS[color]))
		if vehicle:
			add_child(vehicle)

# 12.4 - skateboard: bd (0/1/2), bc (colour), bs (speed m/s), bp (pushing), bt (deck pitch)
func _apply_board(st: Dictionary) -> void:
	var mode := int(st.get("bd", 0))
	var color := clampi(int(st.get("bc", 0)), 0, Skateboard.COLORS.size() - 1)
	if mode == 2 and (ac_blocks_board()):
		mode = 1
	if mode != board_mode or color != board_color:
		if board:
			board.queue_free()
			board = null
		character.skating = false
		character.position.y = 0.0
		board_mode = mode
		board_color = color
		if mode == 1:
			board = Skateboard.make_model(Color(Skateboard.COLORS[color]))
			add_child(board)
		elif mode == 2:
			board = Skateboard.make_model(Color(Skateboard.COLORS[color]))
			character.add_child(board)
			board.position = Vector3(0, -Skateboard.DECK_TOP, 0)
			character.position.y = Skateboard.DECK_TOP
			character.skating = true
			if roll == null:
				roll = SkateSound.new(true)
				add_child(roll)
		if mode != 2 and roll:
			roll.silence()
	if mode == 2:
		character.skate_speed = float(st.get("bs", 0.0))
		character.skate_push = bool(st.get("bp", false))
		board_pitch = float(st.get("bt", 0.0))

func ac_blocks_board() -> bool:
	return character.sit_mode != "" or character.seated

# 11.4 - far players cost nothing: hidden, no animation, emote music paused
func set_near(on: bool) -> void:
	near = on
	visible = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	snaps.clear()
	position = latest
	last_pos = latest
	_reset_motion(latest)

func _reset_motion(at: Vector3) -> void:
	_motion_ready = false
	_vertical_speed = 0.0
	_ground_offset = 0.0
	_last_target_y = at.y
	_visual_air = false
	if character:
		character.reset_motion()

# 9.4 - chat bubble over the head for 6 s
var bubble: Label3D

func say(text: String) -> void:
	if bubble == null:
		bubble = Label3D.new()
		bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bubble.no_depth_test = true
		bubble.pixel_size = 0.004
		bubble.font_size = 44
		bubble.outline_size = 14
		bubble.width = 700
		bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bubble.position = Vector3(0, 2.55, 0)   # above the name tag
		add_child(bubble)
	bubble.text = text
	bubble.visible = true
	bubble.set_meta("until", Time.get_ticks_msec() + 6000)
	get_tree().create_timer(6.05).timeout.connect(func():
		if bubble and Time.get_ticks_msec() >= int(bubble.get_meta("until", 0)):
			bubble.visible = false)

func _process(delta: float) -> void:
	if snaps.is_empty():
		return
	var rt := Time.get_ticks_msec() / 1000.0 - DELAY
	var a: Dictionary = snaps[0]
	var b: Dictionary = snaps[snaps.size() - 1]
	for i in range(snaps.size() - 1):
		if snaps[i]["t"] <= rt and snaps[i + 1]["t"] >= rt:
			a = snaps[i]
			b = snaps[i + 1]
			break
	var target: Vector3
	var ry: float
	var was_air := _visual_air
	if rt >= b["t"]:
		target = b["p"]
		ry = b["ry"]
		_visual_air = bool(b["air"])
	elif rt <= a["t"]:
		target = a["p"]
		ry = a["ry"]
		_visual_air = bool(a["air"])
	else:
		var k: float = (rt - float(a["t"])) / maxf(0.0001, float(b["t"]) - float(a["t"]))
		target = (a["p"] as Vector3).lerp(b["p"], k)
		ry = lerp_angle(float(a["ry"]), float(b["ry"]), k)
		# Air transitions follow the displayed snapshots, not the newest packet.
		_visual_air = bool(a["air"]) if k < 0.5 else bool(b["air"])
	var dt := maxf(delta, 0.0001)
	if not _motion_ready:
		_motion_ready = true
		_last_target_y = target.y
		was_air = _visual_air
	var dy := target.y - _last_target_y
	_last_target_y = target.y
	if _visual_air:
		var measured_y := clampf(dy / dt, -45.0, 12.0)
		if not was_air:
			_vertical_speed = measured_y
		elif absf(dy) > 0.00001:
			_vertical_speed = lerpf(_vertical_speed, measured_y, 1.0 - exp(-24.0 * dt))
		elif rt > float(b["t"]) + 0.15:
			_vertical_speed = move_toward(_vertical_speed, 0.0, dt * 12.0)
	else:
		_vertical_speed = 0.0
	var walking: bool = not character.flying and not character.skating and not character.seated
	if walking and character.sit_mode == "" and character.act_type == "" and not _visual_air and not was_air:
		if absf(dy) > 0.075 and absf(dy) <= 0.32:
			_ground_offset = clampf(_ground_offset - dy, -0.29, 0.29)
		_ground_offset = move_toward(_ground_offset, 0.0, dt * 2.6)
	else:
		_ground_offset = 0.0
	character.vertical_speed = _vertical_speed
	character.ground_offset = _ground_offset
	position = target
	character.rotation.y = ry
	if vehicle:   # 21.2 the rider sits where the local player sits: seat offset turned by the heading
		var seat_at: Vector3 = Car.DRIVER_SEAT if vehicle_kind == 1 else Bike.SEAT
		vehicle.position = -(Basis(Vector3.UP, ry) * seat_at)
		vehicle.rotation.y = ry
		if vehicle_kind == 1:
			var car_wheels: Array = vehicle.get_meta("wheels")
			Car.spin(car_wheels, vehicle_speed, delta)
			if vehicle_model == Car.MODEL_GT:
				_shown_steer = lerpf(_shown_steer, vehicle_steer, 1.0 - exp(-15.0 * delta))
				Car.steer_wheels(car_wheels, _shown_steer)
		if vehicle_kind == 2:
			var spin := vehicle_speed / Bike.WHEEL_R * delta
			(vehicle.get_node("WheelR") as Node3D).rotation.x += spin
			(vehicle.get_node("Fork/WheelF") as Node3D).rotation.x += spin
			(vehicle.get_node("Crank") as Node3D).rotation.x = character.bike_phase
	if board:
		if board_mode == 1:
			Skateboard.place_carried(board, ry)
			board.visible = character.sit_mode == "" and not character.seated
		else:
			board.rotation.x = lerp_angle(board.rotation.x, board_pitch, 0.3)
			character.skate_pitch = board.rotation.x
			if roll:
				roll.update(character.skate_speed, not _visual_air)
	var flat := Vector2(target.x - last_pos.x, target.z - last_pos.z).length() / maxf(delta, 0.0001)
	last_pos = target
	if character.flying:   # 16.1 - fly pose follows the flying speed
		character.animate(minf(flat / Character.FLY_SPEED, 1.0), true, delta)
	elif character.emote_id == "":
		character.animate(clampf(flat / SPEED, 0.0, 1.2), _visual_air, delta)
	else:
		character.animate(0.0, false, delta)
	if character.music and character.music.playing and viewer:
		var d := position.distance_to(viewer.position)
		character.music.volume_db = linear_to_db(maxf(0.0001, 0.5 * clampf(1.0 - d / MUSIC_RANGE, 0.0, 1.0)))
