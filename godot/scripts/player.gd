extends CharacterBody3D
# Step 5.1 - the local player: camera-relative walking and jumping.
# Numbers are the web game's (walk 16, jump 15.5, gravity 38 units) converted to metres.

const Character := preload("res://scripts/character.gd")
const UNIT := 1.8 / 5.25
const SPEED := 16.0 * UNIT
const JUMP_SPEED := 15.5 * UNIT
const GRAVITY := 38.0 * UNIT
const TURN_RATE := 14.0

var character: Node3D
var move := Vector2.ZERO   # x = right, y = forward, length 0..1
var camera_yaw := 0.0
var jump_held := false
var skating := false
var board: Node3D
var heading := 0.0
var skate_v := Vector3.ZERO
const BOARD_SPEED := SPEED * 1.5

func _ready() -> void:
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

func set_skating(on: bool) -> void:
	skating = on
	skate_v = Vector3.ZERO
	if on and board == null:
		board = Node3D.new()
		var deck := MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(0.24, 0.035, 0.85)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#e8453c")
		deck.mesh = dm
		deck.material_override = mat
		deck.position.y = 0.1
		board.add_child(deck)
		var wm := CylinderMesh.new()
		wm.top_radius = 0.045
		wm.bottom_radius = 0.045
		wm.height = 0.04
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color("#f2f2f2")
		for sx in [-0.09, 0.09]:
			for sz in [-0.28, 0.28]:
				var w := MeshInstance3D.new()
				w.mesh = wm
				w.material_override = wmat
				w.rotation.z = PI / 2.0
				w.position = Vector3(sx, 0.05, sz)
				board.add_child(w)
		add_child(board)
	if board:
		board.visible = on
	character.position.y = 0.12 if on else 0.0
	if not on:
		character.rotation.x = 0.0
		character.end_skate()

func _skate_step(delta: float, direction: Vector3) -> void:
	var target := direction * BOARD_SPEED
	var accel := 6.0 if direction.length() > 0.1 else 2.2   # slow to build up, rolls on when you let go
	skate_v = skate_v.move_toward(target, accel * delta)
	velocity.x = skate_v.x
	velocity.z = skate_v.z
	if skate_v.length() > 0.4:
		heading = lerp_angle(heading, atan2(skate_v.x, skate_v.z), minf(1.0, delta * 5.0))
	board.rotation.y = heading
	character.rotation.y = heading + PI / 2.0
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif jump_held:
		velocity.y = JUMP_SPEED
	move_and_slide()
	skate_v = Vector3(velocity.x, 0.0, velocity.z)   # a wall stops the board
	character.stop_emote()
	character.animate_skate(minf(skate_v.length() / BOARD_SPEED, 1.0), not is_on_floor(), direction.length() > 0.1, delta)

func _physics_process(delta: float) -> void:
	var forward := Vector3(sin(camera_yaw), 0, cos(camera_yaw))
	var right := forward.cross(Vector3.UP)
	var direction := (forward * move.y + right * move.x).limit_length(1.0)
	if skating:
		_skate_step(delta, direction)
		return
	velocity.x = direction.x * SPEED
	velocity.z = direction.z * SPEED
	if direction.length() > 0.1:
		var target := atan2(direction.x, direction.z)
		character.rotation.y = lerp_angle(character.rotation.y, target, minf(1.0, delta * TURN_RATE))
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif jump_held:
		velocity.y = JUMP_SPEED
	move_and_slide()
	if move.length() > 0.25 or jump_held:
		character.stop_emote()
	var speed := Vector2(get_real_velocity().x, get_real_velocity().z).length() / SPEED
	character.animate(minf(speed, 1.0), not is_on_floor(), delta)
