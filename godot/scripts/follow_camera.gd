extends Camera3D
# Step 5.1 - third person camera orbiting a target (same distance and angles as the web game).

const UNIT := 1.8 / 5.25
const DISTANCE := 17.0 * UNIT
const LOOK_HEIGHT := 3.2 * UNIT
const MIN_PITCH := 0.08
const MAX_PITCH := 1.15

var target: CollisionObject3D
var yaw := PI
var pitch := 0.32
var dist_mul := 1.0   # 7.4 - pulled back while riding the dragon

func turn(drag: Vector2) -> void:
	yaw = wrapf(yaw - drag.x * 0.005, -PI, PI)
	pitch = clampf(pitch + drag.y * 0.004, MIN_PITCH, MAX_PITCH)

func snap() -> void:
	position = _wanted()
	look_at(_focus())

func _focus() -> Vector3:
	return target.global_position + Vector3(0, LOOK_HEIGHT, 0)

func _wanted() -> Vector3:
	var flat := cos(pitch) * DISTANCE * dist_mul
	return _focus() + Vector3(-sin(yaw) * flat, sin(pitch) * DISTANCE * dist_mul, -cos(yaw) * flat)

func _process(delta: float) -> void:
	position = position.lerp(_wanted(), 1.0 - pow(0.78, delta * 60.0))
	# do not let a wall or block come between the camera and the player
	var query := PhysicsRayQueryParameters3D.create(_focus(), position)
	query.exclude = [target.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		position = hit["position"].move_toward(_focus(), 0.25)
	if position.distance_to(_focus()) > 0.05:   # inside a wall (dragon next to the castle): keep the last look
		look_at(_focus())
