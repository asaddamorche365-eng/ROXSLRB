extends Node3D
# Boom Skate Park (PLAN.md Step 13). Model: boom_park.glb (made by tools/convert_boom_park.py).
# Collision is built from the model's own triangles. No other map or script is needed.

const Graphics := preload("res://scripts/graphics.gd")
const UNIT := 1.8 / 5.25                       # web units -> metres (same as player.gd)
const S := 0.25 * UNIT                         # model units -> metres
const OFFSET := Vector3(-300.0, 102.0, 0.0) * S   # park centre at 0,0 ; main low floor at y = 0
const SPAWN := Vector3(-11.14, 1.8, 26.57)     # model (170, -84, 310), a little above the floor
const AREA := Rect2(-61.0, -69.0, 130.0, 138.0)   # x, z of the model, around this chunk's origin

func _ready() -> void:
	var park := (load("res://maps/boom_park/boom_park.glb") as PackedScene).instantiate() as Node3D
	park.transform = Transform3D(Basis.from_scale(Vector3.ONE * S), OFFSET)
	add_child(park)
	_build_collision(park, park.transform)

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

# Ramps are steeper than Godot's default 45 degrees (solo.gd raises the floor angle while I am here).
# No boundary walls of its own: the open world already has them.
func is_steep(at: Vector3) -> bool:
	var p := to_local(at)
	return AREA.has_point(Vector2(p.x, p.z))
