extends CharacterBody3D
# Car/Pan plan 2.1-2.4 - a drivable car (assets/models/car_pantera.glb, De Tomaso Pantera, 8.7k tris).
# Arcade driving, no VehicleBody: stick up/down = gas / brake+reverse, left/right = steer, JUMP = handbrake.
# A "Drive" / "Get out" button shows within 3.5 m. The driver sits on the left, the test bot (partner)
# rides on the right while I drive. No sound.
# Wheels = two merged axle meshes (the bigger one is the rear).

const SCENE := "res://assets/models/car_pantera.glb"
const LENGTH := 4.3                 # metres
const RAW_LENGTH := 571.0
const MAX_FWD := 22.0
const MAX_REV := 7.0
const ACCEL := 9.0
const BRAKE := 16.0
const DRAG := 1.6
const TURN := 1.9                   # rad/s at full lock
const GRAVITY := 26.0
const NEAR := 3.5
const DRIVER_SEAT := Vector3(0.42, 0.12, -0.2)
const PASSENGER_SEAT := Vector3(-0.42, 0.12, -0.2)

var player: CharacterBody3D
var camera: Node3D
var button: Button
var driving := false
var speed := 0.0            # signed, along the car's front
var heading := 0.0
var wheels: Array = []      # [{pivot, radius}]
var _player_shapes: Array = []

# The imported scene (inst space) has: y up, length along z with the FRONT at +z, axles along x.
static func _body(parent: Node3D) -> Node3D:
	var inst := (load(SCENE) as PackedScene).instantiate() as Node3D
	var k := LENGTH / RAW_LENGTH
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.add_child(inst)
	holder.scale = Vector3.ONE * k
	holder.position = Vector3(0.0, 0.4, -3.6) * k   # wheels on the ground, centred
	return inst

# the two merged axle meshes, each put on a pivot at its own centre so it can roll about x
static func _wheels(inst: Node3D) -> Array:
	var found: Array = []
	var k := LENGTH / RAW_LENGTH
	var axles: Array = []
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if "#44" in mi.name:
			mi.visible = false   # the flat shadow plane of the export
		elif not mi.name.begins_with("pantera"):
			axles.append(mi)
	for mi: MeshInstance3D in axles:
		# transform of the mesh inside inst, without needing the scene tree
		var t := mi.transform
		var n := mi.get_parent() as Node3D
		while n != inst:
			t = n.transform * t
			n = n.get_parent() as Node3D
		var a: AABB = t * mi.get_aabb()
		var pivot := Node3D.new()
		inst.add_child(pivot)
		pivot.position = a.get_center()
		mi.get_parent().remove_child(mi)
		pivot.add_child(mi)
		mi.transform = Transform3D(Basis(), -a.get_center()) * t
		found.append({"pivot": pivot, "radius": a.size.y / 2.0 * k})
	return found

static func spin(list: Array, speed_ms: float, delta: float) -> void:
	for w in list:
		var p: Node3D = w["pivot"]
		p.rotation.x = wrapf(p.rotation.x + speed_ms / maxf(0.1, w["radius"]) * delta, -PI, PI)

func _ready() -> void:
	wheels = _wheels(_body(self))
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 0.85, 4.2)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 0.55
	add_child(cs)
	floor_snap_length = 0.3

# 21.2 - other players' cars (no physics); origin = ground contact, front = +Z. Meta "wheels" for spin().
static func make_visual() -> Node3D:
	var root := Node3D.new()
	root.set_meta("wheels", _wheels(_body(root)))
	return root

func make_button(ui: Node) -> void:
	button = Button.new()
	button.text = "Drive"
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
	if driving:
		_get_out()
	elif player.global_position.distance_to(global_position) < NEAR and not player.locked and not player.flying and not player.on_dragon and not player.character.seated:
		_get_in()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		toggle()

func _get_in() -> void:
	driving = true
	heading = rotation.y
	speed = 0.0
	player.in_car = self
	player.locked = true
	player.set_physics_process(false)
	_player_shapes.clear()
	for c in player.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).disabled = true
			_player_shapes.append(c)
	player.character.set_sit("sit")
	camera.target = self
	camera.dist_mul = 1.6
	if button:
		button.text = "Get out"

func _get_out() -> void:
	driving = false
	var side := global_transform.basis * Vector3(2.2, 0, 0)
	player.position = global_position + side + Vector3(0, 0.3, 0)
	player.velocity = Vector3.ZERO
	player.in_car = null
	player.locked = false
	player.set_physics_process(true)
	for c in _player_shapes:
		(c as CollisionShape3D).disabled = false
	player.character.set_sit("")
	player.character.rotation.y = heading
	camera.target = player
	camera.dist_mul = 1.0
	if button:
		button.text = "Drive"

func seat_pos(passenger: bool) -> Vector3:
	return global_transform * (PASSENGER_SEAT if passenger else DRIVER_SEAT)

func _physics_process(delta: float) -> void:
	if button and not driving:
		button.visible = player.global_position.distance_to(global_position) < NEAR and not player.locked
	var gas := 0.0
	var steer := 0.0
	var handbrake := false
	if driving:
		gas = player.move.y
		steer = player.move.x
		handbrake = player.jump_held
	# longitudinal
	if handbrake:
		speed = move_toward(speed, 0.0, BRAKE * 1.5 * delta)
	elif gas > 0.05:
		speed += (ACCEL if speed >= 0.0 else BRAKE) * gas * delta
	elif gas < -0.05:
		speed -= (ACCEL * 0.7 if speed <= 0.0 else BRAKE) * -gas * delta
	else:
		speed = move_toward(speed, 0.0, DRAG * delta * (1.0 + absf(speed) * 0.05))
	speed = clampf(speed, -MAX_REV, MAX_FWD)
	# steering: less lock at speed, none when standing still; right on the stick = clockwise
	var grip := clampf(absf(speed) / 4.0, 0.0, 1.0) / (1.0 + absf(speed) * 0.035)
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
	spin(wheels, speed, delta)
	if driving:
		player.position = seat_pos(false)
		player.character.rotation.y = heading
		player.character.animate(0.0, false, delta)
		camera.yaw = lerp_angle(camera.yaw, heading, minf(1.0, delta * 1.8)) if player.move.length() > 0.05 or absf(speed) > 1.0 else camera.yaw
