extends Node3D
# Boom Skate Park (PLAN.md Step 11). Model: boom_park.glb (made by tools/convert_boom_park.py).
# Collision is built from the model's own triangles. No other map or script is needed.

const Graphics := preload("res://scripts/graphics.gd")
const UNIT := 1.8 / 5.25                       # web units -> metres (same as player.gd)
const S := 0.25 * UNIT                         # model units -> metres
const OFFSET := Vector3(-300.0, 102.0, 0.0) * S   # park centre at 0,0 ; main low floor at y = 0
const SPAWN := Vector3(-11.14, 1.8, 26.57)     # model (170, -84, 310), a little above the floor
const BOUNDS_MIN := Vector2(-480.0, -650.0) * S   # model x-300, z
const BOUNDS_MAX := Vector2(780.0, 650.0) * S

func _ready() -> void:
	var park := (load("res://maps/boom_park/boom_park.glb") as PackedScene).instantiate() as Node3D
	park.transform = Transform3D(Basis.from_scale(Vector3.ONE * S), OFFSET)
	add_child(park)
	_build_collision(park, park.transform)
	_build_bounds()
	_tune_player.call_deferred()

func _build_collision(node: Node, xform: Transform3D) -> void:
	if node is MeshInstance3D:
		_add_mesh(node as MeshInstance3D, xform)
	for child in node.get_children():
		var next := xform
		if child is Node3D:
			next = xform * (child as Node3D).transform
		_build_collision(child, next)

# Faces are moved into map space first, so no physics body is scaled.
func _add_mesh(instance: MeshInstance3D, xform: Transform3D) -> void:
	var material := instance.mesh.surface_get_material(0) as BaseMaterial3D
	if material != null:
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if Graphics.is_low() else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		# graffiti, arrows, grass cards and glass never block the player
		if material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return
	var faces := instance.mesh.get_faces()
	for i in faces.size():
		faces[i] = xform * faces[i]
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	var body := StaticBody3D.new()
	body.add_child(collider)
	add_child(body)

func _build_bounds() -> void:
	var size := BOUNDS_MAX - BOUNDS_MIN
	var mid := (BOUNDS_MIN + BOUNDS_MAX) / 2.0
	for wall in [[BOUNDS_MIN.x, mid.y, 1.0, size.y], [BOUNDS_MAX.x, mid.y, 1.0, size.y], [mid.x, BOUNDS_MIN.y, size.x, 1.0], [mid.x, BOUNDS_MAX.y, size.x, 1.0]]:
		var box := BoxShape3D.new()
		box.size = Vector3(wall[2], 40.0, wall[3])
		var collider := CollisionShape3D.new()
		collider.shape = box
		var body := StaticBody3D.new()
		body.position = Vector3(wall[0], 15.0, wall[1])
		body.add_child(collider)
		add_child(body)

# Ramps are steeper than Godot's default 45 degrees; snapping keeps the feet on them downhill.
func _tune_player() -> void:
	var player = get_parent().get("player")
	if player is CharacterBody3D:
		player.floor_max_angle = deg_to_rad(56.0)
		player.floor_snap_length = 0.35
