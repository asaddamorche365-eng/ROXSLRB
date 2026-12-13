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
var locked := false   # 9.4 - partner act playing (social.gd): no walking / jumping
var sitting := false  # 9.5 - on a seat or a lap (sitting.gd places me): no physics at all
var _air := 0.0       # 10.2 - seconds off the floor
var _walked := 0.0    # 10.2 - metres since the last footstep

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

func _physics_process(delta: float) -> void:
	if sitting:
		velocity = Vector3.ZERO
		character.animate(0.0, false, delta)
		return
	var forward := Vector3(sin(camera_yaw), 0, cos(camera_yaw))
	var right := forward.cross(Vector3.UP)
	var stick := Vector2.ZERO if locked else move
	var jumping := jump_held and not locked
	var direction := (forward * stick.y + right * stick.x).limit_length(1.0)
	velocity.x = direction.x * SPEED
	velocity.z = direction.z * SPEED
	if direction.length() > 0.1 and not locked:
		var target := atan2(direction.x, direction.z)
		character.rotation.y = lerp_angle(character.rotation.y, target, minf(1.0, delta * TURN_RATE))
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif jumping:
		velocity.y = JUMP_SPEED
		Fx.play("jump")
		Fx.buzz(20)
	move_and_slide()
	_feet(delta)
	if stick.length() > 0.25 or jumping:
		character.stop_emote()
	var speed := Vector2(get_real_velocity().x, get_real_velocity().z).length() / SPEED
	character.animate(minf(speed, 1.0), not is_on_floor(), delta)

# 10.2 - footsteps and the landing thud (short hops off stair edges stay quiet)
func _feet(delta: float) -> void:
	if not is_on_floor():
		_air += delta
		return
	if _air > 0.25:
		Fx.play("land")
		Fx.buzz(35)
	_air = 0.0
	_walked += Vector2(get_real_velocity().x, get_real_velocity().z).length() * delta
	if _walked > 1.8 and not character.skating:
		_walked = 0.0
		Fx.play("step")
