extends CharacterBody3D
# Step 5.1 - the local player: camera-relative walking and jumping.
# Numbers are the web game's (walk 16, jump 15.5, gravity 38 units) converted to metres.

const Character := preload("res://scripts/character.gd")
const UNIT := 1.8 / 5.25
const SPEED := 16.0 * UNIT
const JUMP_SPEED := 15.5 * UNIT
const GRAVITY := 38.0 * UNIT
const TURN_RATE := 14.0
const WALK_ACCEL := 32.0
const WALK_BRAKE := 40.0
const AIR_ACCEL := 15.0
const RISE_GRAVITY := GRAVITY * 1.21
const FALL_GRAVITY := GRAVITY * 1.85
const TAKEOFF_SPEED := JUMP_SPEED * 1.1
const COYOTE_TIME := 0.105
const JUMP_BUFFER := 0.13
const STEP_HEIGHT := 0.29
const WALK_SNAP := 0.32
# 12.2 - skateboard (m, s)
const SKATE_MAX := 9.0        # top speed from pushing (walking is 5.5)
const SKATE_LIMIT := 14.0     # top speed with a ramp's help
const SKATE_PUSH := 4.5       # speed gained per second while pushing
const SKATE_ROLL := 0.9       # speed lost per second rolling free
const SKATE_BRAKE := 9.0      # stick pulled back
const SKATE_SLOPE := 0.8      # how much of gravity a slope adds
const OLLIE_SPEED := JUMP_SPEED * 0.9
# 16.1 - flying (m, s)
const FLY_SPEED := Character.FLY_SPEED
const FLY_CLIMB := 8.0        # up / down speed (JUMP button = up, DOWN button = down)
const FLY_MAX_Y := 160.0      # ceiling

var character: Node3D
var move := Vector2.ZERO   # x = right, y = forward, length 0..1
var camera_yaw := 0.0
var jump_held := false:
	set(value):
		if value and not jump_held:
			_jump_buffer = JUMP_BUFFER
		jump_held = value
var _jump_buffer := 0.0
var _coyote := 0.0
var _walking := false
var _step_hit := KinematicCollision3D.new()
var _step_cooldown := 0.0
var locked := false   # 9.4 - partner act playing (social.gd): no walking / jumping
var sitting := false  # 9.5 - on a seat or a lap (sitting.gd places me): no physics at all
var in_car: Node3D       # car.gd: I am driving (car.gd moves me)
var on_bike: Node3D      # 21.1 bike.gd: I am riding (bike.gd moves me)
var on_dragon := false   # dragon.gd: UP / DOWN buttons
var flying := false      # 16.1 - FLY button / F key (toggle_fly); no gravity, stick = move, UP/DOWN = height
var down_held := false   # 16.1 - DOWN button / Shift while flying
var _fly_grace := 0.0
var skate_speed := 0.0   # 12.2 - along my facing; negative = rolling backwards (down a ramp)
var board_mode := 0      # 12.4 - skateboard for net_sync: 0 none, 1 carried, 2 riding (skateboard.gd sets it)
var board_color := 0     # 12.4 - index in Skateboard.COLORS
var _air := 0.0       # 10.2 - seconds off the floor
var _walked := 0.0    # 10.2 - metres since the last footstep
var _land: Node       # the world landscape (grass or not under my feet), looked up once

func _ready() -> void:
	floor_stop_on_slope = true
	floor_max_angle = deg_to_rad(46.0)
	safe_margin = 0.001
	max_slides = 6
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.7
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = shape.height / 2.0
	add_child(collider)

	var user: Dictionary = Save.get_value("user", {})
	character = Character.new()
	add_child(character)
	character.look = Character.saved_look(user.get("avatar"))
	character.set_skin(Character.saved_skin(str(Save.get_value("skin", ""))))

# 16.1 - FLY button / F key. Returns the new state; refuses while sitting, skating, on the dragon or in an act.
func toggle_fly() -> bool:
	if flying:
		_stop_fly()
		return false
	if sitting or locked or character.skating or character.seated:
		return false
	_clear_walk_state()
	flying = true
	character.flying = true
	velocity.y = JUMP_SPEED   # lift off
	_fly_grace = 0.5
	Fx.play("jump")
	Fx.buzz(20)
	return true

func _stop_fly() -> void:
	flying = false
	character.flying = false

func _physics_process(delta: float) -> void:
	if flying and (sitting or locked or character.skating or character.seated):
		_stop_fly()
	if sitting:
		_clear_walk_state()
		velocity = Vector3.ZERO
		character.animate(0.0, false, delta)
		return
	var forward := Vector3(sin(camera_yaw), 0, cos(camera_yaw))
	var right := forward.cross(Vector3.UP)
	var stick := Vector2.ZERO if locked else move
	var jumping := jump_held and not locked
	var direction := (forward * stick.y + right * stick.x).limit_length(1.0)
	if character.skating:
		_clear_walk_state()
		_skate(direction, jumping, delta)
		return
	if flying:
		_clear_walk_state()
		_fly(direction, jumping, delta)
		return
	if locked or character.seated or on_dragon or in_car != null or on_bike != null:
		_clear_walk_state()
		velocity.x = 0.0
		velocity.z = 0.0
		floor_snap_length = 0.1
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		move_and_slide()
		_feet(delta)
		character.animate(0.0, not is_on_floor() and not character.seated, delta)
		return
	_walk(direction, jumping, delta)

func _clear_walk_state() -> void:
	_coyote = 0.0
	_jump_buffer = 0.0
	_step_cooldown = 0.0
	_walking = false
	floor_constant_speed = false
	if character:
		character.vertical_speed = 0.0
		character.ground_offset = 0.0

func _walk(direction: Vector3, jumping: bool, delta: float) -> void:
	var grounded := is_on_floor()
	if not _walking:
		_walking = true
		_air = 0.0
		_walked = 0.0
	floor_constant_speed = true
	floor_snap_length = WALK_SNAP
	_step_cooldown = maxf(0.0, _step_cooldown - delta)
	if grounded:
		_coyote = COYOTE_TIME
	else:
		_coyote = maxf(0.0, _coyote - delta)

	var flat := Vector2(velocity.x, velocity.z)
	var desired := Vector2(direction.x, direction.z) * SPEED
	var accel := WALK_ACCEL if desired.length_squared() > 0.001 else WALK_BRAKE
	if not grounded:
		accel = AIR_ACCEL if desired.length_squared() > 0.001 else AIR_ACCEL * 0.55
	flat = flat.move_toward(desired, accel * delta)
	if flat.length_squared() < 0.0001 and desired.is_zero_approx():
		flat = Vector2.ZERO
	velocity.x = flat.x
	velocity.z = flat.y

	# Follow the actual travel direction during acceleration and reversals.
	if flat.length_squared() > 0.035:
		var target := atan2(flat.x, flat.y)
		var yaw: float = character.rotation.y
		var difference := angle_difference(yaw, target)
		var turn := difference * (1.0 - exp(-TURN_RATE * delta))
		character.rotation.y = yaw + clampf(turn, -11.0 * delta, 11.0 * delta)

	var takeoff := _coyote > 0.0 and (_jump_buffer > 0.0 or (jumping and grounded))
	if takeoff:
		_coyote = 0.0
		_jump_buffer = 0.0
		floor_snap_length = 0.0
		velocity.y = TAKEOFF_SPEED
		character.stop_emote()
		Fx.play("jump")
		Fx.buzz(20)
	elif grounded:
		velocity.y = 0.0
	else:
		var gravity := RISE_GRAVITY if velocity.y > 0.0 else FALL_GRAVITY
		velocity.y = maxf(velocity.y - gravity * delta, -45.0)
	_jump_buffer = maxf(0.0, _jump_buffer - delta)

	var before := global_position
	if grounded and not takeoff and flat.length_squared() > 0.04:
		_try_step(Vector3(flat.x, 0.0, flat.y) * delta)
	move_and_slide()
	var displacement := global_position - before
	var distance := Vector2(displacement.x, displacement.z).length()
	var real_speed := distance / maxf(delta, 0.0001)
	if is_on_floor():
		velocity.y = 0.0
		# Smooth only discontinuities in floor height, never the collision body.
		if grounded and not takeoff and absf(displacement.y) > 0.075:
			var previous: float = character.ground_offset
			character.ground_offset = clampf(previous - displacement.y, -STEP_HEIGHT, STEP_HEIGHT)
		character.ground_offset = move_toward(float(character.ground_offset), 0.0, delta * 2.6)
	else:
		character.ground_offset = move_toward(float(character.ground_offset), 0.0, delta * 4.0)
	_feet(delta)
	if direction.length() > 0.1 or jumping or takeoff:
		character.stop_emote()
	character.vertical_speed = 0.0 if is_on_floor() else velocity.y
	character.animate(clampf(real_speed / SPEED, 0.0, 1.2), not is_on_floor(), delta)

# Sweep the actual capsule. A step needs overhead clearance, an unobstructed
# horizontal path at the raised height and a walkable landing surface.
func _try_step(motion: Vector3) -> void:
	if _step_cooldown > 0.0 or motion.length_squared() < 0.000001:
		return
	var start := global_transform
	if not test_move(start, motion, _step_hit, safe_margin):
		return
	var floor_dot := cos(floor_max_angle)
	var normal := _step_hit.get_normal()
	if normal.y >= floor_dot or normal.y < -0.01:
		return
	var up := Vector3.UP * STEP_HEIGHT
	if test_move(start, up, _step_hit, safe_margin):
		return
	var raised := start
	raised.origin += up
	if test_move(raised, motion, _step_hit, safe_margin):
		return
	raised.origin += motion
	if not test_move(raised, Vector3.DOWN * (STEP_HEIGHT + 0.025), _step_hit, safe_margin):
		return
	if _step_hit.get_normal().y < floor_dot:
		return
	var rise := STEP_HEIGHT + _step_hit.get_travel().y
	if rise <= 0.015 or rise > STEP_HEIGHT:
		return
	# Only lift here. move_and_slide owns the horizontal movement and floor state.
	var lift := Vector3.UP * minf(rise + 0.002, STEP_HEIGHT)
	if test_move(start, lift, _step_hit, safe_margin):
		return
	global_position += lift
	_step_cooldown = 0.035

# 16.1 - free flight: the stick moves (camera-relative), JUMP/UP climbs, DOWN descends, no stick = hover.
# Touching the ground (when not climbing) lands.
func _fly(direction: Vector3, up: bool, delta: float) -> void:
	floor_snap_length = 0.0
	var target := direction * FLY_SPEED
	var blend := 1.0 - exp(-delta * 5.0)
	velocity.x = lerpf(velocity.x, target.x, blend)
	velocity.z = lerpf(velocity.z, target.z, blend)
	var climb := (FLY_CLIMB if up else 0.0) - (FLY_CLIMB if down_held else 0.0)
	velocity.y = lerpf(velocity.y, climb, 1.0 - exp(-delta * 6.0))
	if position.y >= FLY_MAX_Y and velocity.y > 0.0:
		velocity.y = 0.0
	if direction.length() > 0.1:
		character.rotation.y = lerp_angle(character.rotation.y, atan2(direction.x, direction.z), minf(1.0, delta * TURN_RATE))
	_fly_grace = maxf(0.0, _fly_grace - delta)
	move_and_slide()
	if is_on_floor() and _fly_grace <= 0.0 and not up:
		_stop_fly()   # touched down
		_air = 0.0
		return
	var real := get_real_velocity()
	character.animate(minf(Vector2(real.x, real.z).length() / FLY_SPEED, 1.0), true, delta)

# 12.2 - the stick steers and pushes, pulling it back brakes, slopes speed up / slow down, jump = ollie.
func _skate(direction: Vector3, jumping: bool, delta: float) -> void:
	var grounded := is_on_floor()
	var yaw: float = character.rotation.y
	var amount := direction.length()
	var pushing := false
	if amount > 0.25 and not locked:
		var back := skate_speed < -0.3   # rolling backwards: steer the way I travel
		var diff := angle_difference(yaw + (PI if back else 0.0), atan2(direction.x, direction.z))
		var pace := minf(absf(skate_speed) / SKATE_MAX, 1.0)
		if absf(diff) > 2.4 and absf(skate_speed) > 1.0:
			if grounded:
				skate_speed = move_toward(skate_speed, 0.0, SKATE_BRAKE * delta)
		else:
			var turn := lerpf(6.0, 2.4, pace) * (1.0 if grounded else 0.4) * delta
			yaw += clampf(diff, -turn, turn)
			if grounded and absf(skate_speed) < SKATE_MAX * amount:
				skate_speed += (-SKATE_PUSH if back else SKATE_PUSH) * delta
				pushing = true
		character.stop_emote()
	character.rotation.y = yaw
	var heading := Vector3(sin(yaw), 0, cos(yaw))
	if grounded:
		var slope := (Vector3.DOWN * GRAVITY).slide(get_floor_normal())
		skate_speed += slope.dot(heading) * SKATE_SLOPE * delta
		if not pushing:
			skate_speed = move_toward(skate_speed, 0.0, SKATE_ROLL * delta)
	skate_speed = clampf(skate_speed, -SKATE_LIMIT, SKATE_LIMIT)
	velocity.x = heading.x * skate_speed
	velocity.z = heading.z * skate_speed
	if not grounded:
		velocity.y -= GRAVITY * delta
	elif jumping:
		velocity.y = OLLIE_SPEED
		Fx.play("ollie")
		Fx.buzz(20)
	floor_snap_length = 0.4   # stay on the ramp at speed
	move_and_slide()
	if is_on_wall():   # bumped into something: keep only what is left
		var real := get_real_velocity()
		skate_speed = real.x * heading.x + real.z * heading.z
	_feet(delta)
	character.skate_speed = skate_speed   # 12.3 - the pose follows speed, pushing, turning
	if pushing and grounded and absf(skate_speed) < SKATE_MAX * 0.5 and not character.skate_push:
		Fx.play("push")   # a new push stroke at low speed
	character.skate_push = pushing and grounded
	character.animate(0.0, not is_on_floor(), delta)

func _on_grass() -> bool:
	if _land == null or not is_instance_valid(_land):
		_land = get_tree().get_first_node_in_group("landscape")
	return _land != null and _land.is_grass(Vector2(global_position.x, global_position.z))

# 10.2 - footsteps and the landing thud (short hops off stair edges stay quiet)
func _feet(delta: float) -> void:
	if not is_on_floor():
		_air += delta
		return
	if _air > 0.25:
		Fx.play("board_land" if character.skating else "land")
		Fx.buzz(35)
	_air = 0.0
	var ground_speed := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	if not character.skating and not locked and not character.seated:
		_walked += ground_speed * delta
		var pace := clampf(ground_speed / SPEED, 0.0, 1.0)
		var step_length := Character.step_length(pace, character.stride_scale())
		if _walked >= step_length:
			_walked = fmod(_walked, step_length)
			Fx.step(_on_grass())
	else:
		_walked = 0.0
