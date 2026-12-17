extends CharacterBody3D
# Step 21.1 - a bicycle. Same idea as car.gd: arcade driving, no VehicleBody; the player is hidden from the
# physics (locked) and placed on the saddle every frame. Stick up = pedal, down = brake / slow reverse,
# left / right = steer, JUMP = brake. A "Ride" / "Get off" button (or E) shows within 2.6 m.
# Model: made from boxes and cylinders in code (make_model), front = +Z, ground contact at the origin.

const MAX_FWD := 8.5
const MAX_REV := 2.0
const ACCEL := 4.0
const BRAKE := 10.0
const DRAG := 1.0
const TURN := 2.4                  # rad/s at full lock
const GRAVITY := 26.0
const NEAR := 2.6
const SEAT := Vector3(0.0, 0.17, -0.1)   # where the character origin goes: its hips (0.65 m up) end on the saddle
const WHEEL_R := 0.34
const COLORS := ["#ef4444", "#3b82f6", "#22c55e", "#f59e0b"]

var player: CharacterBody3D
var camera: Node3D
var button: Button
var riding := false
var speed := 0.0            # signed, along the front
var heading := 0.0
var color_index := 0
var model: Node3D
var _player_shapes: Array = []
var _lean := 0.0

func _ready() -> void:
	model = make_model(Color(COLORS[color_index % COLORS.size()]))
	add_child(model)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.5, 0.9, 1.6)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 0.45
	add_child(cs)
	floor_snap_length = 0.3

# ---- model: front +Z, wheels rest on y = 0. Children: "Fork" (steers, holds the front wheel), "WheelF", "WheelR", "Crank"
static func make_model(color: Color) -> Node3D:
	var root := Node3D.new()
	var frame := _mat(color)
	var dark := _mat(Color("#1f2937"))
	var silver := _mat(Color("#cbd5e1"))
	var tire := _mat(Color("#111827"))
	var bb := Vector3(0, 0.30, 0.0)
	var st := Vector3(0, 0.78, -0.22)
	var ht := Vector3(0, 0.76, 0.42)
	var hb := Vector3(0, 0.60, 0.46)
	var ra := Vector3(0, WHEEL_R, -0.55)
	_bar(root, frame, bb, st, 0.04)
	_bar(root, frame, st, ht, 0.035)
	_bar(root, frame, bb, hb, 0.045)
	_bar(root, frame, bb, ra, 0.03)
	_bar(root, frame, st, ra, 0.03)
	_box(root, dark, Vector3(0.14, 0.05, 0.27), Vector3(0, 0.81, -0.25))   # saddle
	var rear := _wheel(tire, silver)
	rear.name = "WheelR"
	rear.position = ra
	root.add_child(rear)
	var fork := Node3D.new()
	fork.name = "Fork"
	fork.position = hb
	root.add_child(fork)
	var axle := Vector3(0, WHEEL_R, 0.55) - hb
	_bar(fork, frame, Vector3.ZERO, axle, 0.03)
	_bar(fork, dark, Vector3.ZERO, Vector3(0, 0.2, -0.06), 0.03)         # stem
	_box(fork, dark, Vector3(0.5, 0.03, 0.03), Vector3(0, 0.2, -0.06))   # handlebar
	var front := _wheel(tire, silver)
	front.name = "WheelF"
	front.position = axle
	fork.add_child(front)
	var crank := Node3D.new()
	crank.name = "Crank"
	crank.position = bb
	root.add_child(crank)
	_box(crank, dark, Vector3(0.03, 0.17, 0.03), Vector3(0.07, 0.085, 0))
	_box(crank, dark, Vector3(0.1, 0.02, 0.07), Vector3(0.1, 0.17, 0))
	_box(crank, dark, Vector3(0.03, 0.17, 0.03), Vector3(-0.07, -0.085, 0))
	_box(crank, dark, Vector3(0.1, 0.02, 0.07), Vector3(-0.1, -0.17, 0))
	return root

static func _wheel(tire: Material, rim: Material) -> Node3D:
	var w := Node3D.new()
	var t := CylinderMesh.new()
	t.top_radius = WHEEL_R
	t.bottom_radius = WHEEL_R
	t.height = 0.07
	t.radial_segments = 16
	t.rings = 1
	var tm := _mesh(w, tire, t, Vector3.ZERO)
	tm.rotation.z = PI / 2.0
	var r := CylinderMesh.new()
	r.top_radius = WHEEL_R * 0.8
	r.bottom_radius = WHEEL_R * 0.8
	r.height = 0.075
	r.radial_segments = 16
	r.rings = 1
	var rm := _mesh(w, rim, r, Vector3.ZERO)
	rm.rotation.z = PI / 2.0
	for a in [0.0, PI / 2.0]:   # two spokes, so the turning is visible
		var s := _box(w, tire, Vector3(0.02, WHEEL_R * 1.6, 0.02), Vector3.ZERO)
		s.rotation.x = a
	return w

static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.7
	return m

static func _mesh(parent: Node3D, mat: Material, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi

static func _box(parent: Node3D, mat: Material, size: Vector3, at: Vector3) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _mesh(parent, mat, m, at)

# a thin box from a to b
static func _bar(parent: Node3D, mat: Material, a: Vector3, b: Vector3, thick: float) -> void:
	var len := a.distance_to(b)
	var mi := _box(parent, mat, Vector3(thick, thick, len), (a + b) / 2.0)
	mi.basis = Basis.looking_at((b - a).normalized(), Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)

# ---- UI + riding
func make_button(ui: Node) -> void:
	button = Button.new()
	button.text = "Ride"
	button.focus_mode = Control.FOCUS_NONE
	button.visible = false
	button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	button.offset_left = -440
	button.offset_right = -290
	button.offset_top = -290
	button.offset_bottom = -214
	button.add_theme_font_size_override("font_size", 30)
	button.pressed.connect(toggle)
	ui.add_child(button)

func toggle() -> void:
	if riding:
		_get_off()
	elif player.global_position.distance_to(global_position) < NEAR and _can_ride():
		_get_on()

func _can_ride() -> bool:
	return not player.locked and not player.flying and not player.on_dragon and not player.character.seated \
		and not player.character.skating and player.in_car == null and player.is_on_floor()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		if riding or (button != null and button.visible):
			toggle()

func _get_on() -> void:
	riding = true
	heading = rotation.y
	speed = 0.0
	player.locked = true
	player.on_bike = self
	player.set_physics_process(false)
	_player_shapes.clear()
	for c in player.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).disabled = true
			_player_shapes.append(c)
	player.character.stop_emote()
	player.character.bike_phase = 0.0
	player.character.set_sit("bike")
	camera.target = self
	camera.dist_mul = 1.4
	if button:
		button.text = "Get off"
	Fx.play("step")

func _get_off() -> void:
	riding = false
	var side := global_transform.basis * Vector3(1.1, 0, 0)
	player.position = global_position + side + Vector3(0, 0.3, 0)
	player.velocity = Vector3.ZERO
	player.on_bike = null
	player.locked = false
	player.set_physics_process(true)
	for c in _player_shapes:
		(c as CollisionShape3D).disabled = false
	player.character.set_sit("")
	player.character.rotation.y = heading
	camera.target = player
	camera.dist_mul = 1.0
	if button:
		button.text = "Ride"
	Fx.play("step")

func seat_pos() -> Vector3:
	return global_transform * SEAT

func _physics_process(delta: float) -> void:
	if button and not riding:
		button.visible = player.global_position.distance_to(global_position) < NEAR and _can_ride()
	var gas := 0.0
	var steer := 0.0
	var brake := false
	if riding:
		gas = player.move.y
		steer = player.move.x
		brake = player.jump_held
	if brake:
		speed = move_toward(speed, 0.0, BRAKE * delta)
	elif gas > 0.05:
		speed += (ACCEL if speed >= 0.0 else BRAKE) * gas * delta
	elif gas < -0.05:
		speed -= (ACCEL * 0.5 if speed <= 0.0 else BRAKE) * -gas * delta
	else:
		speed = move_toward(speed, 0.0, DRAG * delta)
	speed = clampf(speed, -MAX_REV, MAX_FWD)
	var grip := clampf(absf(speed) / 1.5, 0.0, 1.0)   # no turning on the spot
	heading -= steer * TURN * grip * signf(speed) * delta
	rotation.y = heading
	var fwd := Vector3(sin(heading), 0, cos(heading))
	velocity.x = fwd.x * speed
	velocity.z = fwd.z * speed
	if is_on_floor():
		velocity.y = -1.0
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	speed = velocity.dot(fwd)   # a wall takes the speed away
	# wheels, crank, steering and lean
	var spin := speed / WHEEL_R * delta
	(model.get_node("WheelR") as Node3D).rotation.x += spin
	(model.get_node("Fork/WheelF") as Node3D).rotation.x += spin
	(model.get_node("Fork") as Node3D).rotation.y = lerp_angle((model.get_node("Fork") as Node3D).rotation.y, -steer * 0.45, minf(1.0, delta * 10.0))
	var crank := model.get_node("Crank") as Node3D
	var cadence := absf(speed) * 1.4
	crank.rotation.x += cadence * delta * signf(speed)
	_lean = lerpf(_lean, steer * minf(absf(speed), MAX_FWD) * 0.045, minf(1.0, delta * 6.0))
	model.rotation.z = _lean
	if riding:
		player.position = seat_pos()
		player.character.rotation.y = heading
		player.character.position.y = 0.0
		player.character.bike_phase = crank.rotation.x
		player.character.bike_speed = absf(speed)
		player.character.animate(0.0, false, delta)
		camera.yaw = lerp_angle(camera.yaw, heading, minf(1.0, delta * 1.8)) if player.move.length() > 0.05 or absf(speed) > 1.0 else camera.yaw
