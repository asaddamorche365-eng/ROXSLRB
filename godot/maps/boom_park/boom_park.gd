extends Node3D
# Boom Skate Park (PLAN.md Step 13). Model: boom_park.glb (made by tools/convert_boom_park.py).
# Collision is built from the model's own triangles. No other map or script is needed.

const PRELOAD := ["res://maps/boom_park/boom_park.glb"]   # 22.1 streamer.gd reads it in a thread before the map is built
const Graphics := preload("res://scripts/graphics.gd")
const Skateboard := preload("res://scripts/skateboard.gd")
const UNIT := 1.8 / 5.25                       # web units -> metres (same as player.gd)
const S := 0.25 * UNIT                         # model units -> metres
const OFFSET := Vector3(-300.0, 102.0, 0.0) * S   # park centre at 0,0 ; main low floor at y = 0
const SPAWN := Vector3(-11.14, 1.8, 26.57)     # model (170, -84, 310), a little above the floor
const RACK := Vector3(-10.0, 1.11, 29.5)      # board rack on the flat floor, south of the spawn
const BOARD_RANGE := 80.0                     # a taken board returns to the rack beyond this
# 13.3 / 10.3 - raised parts of the model are hollow underneath: walls under their outer edges [from, to, height]
const SKIRTS := [
	[Vector2(8.5, -26.0), Vector2(8.5, -51.3), 3.45], [Vector2(8.5, -51.3), Vector2(42.8, -51.3), 3.45],
	[Vector2(42.8, -51.3), Vector2(42.8, -8.0), 3.45], [Vector2(42.8, -8.0), Vector2(58.3, 12.8), 3.45],
	[Vector2(58.3, 12.8), Vector2(49.7, 15.5), 3.4], [Vector2(49.7, 15.5), Vector2(43.0, 17.7), 2.6],
	[Vector2(43.0, 17.7), Vector2(34.7, 20.3), 1.95],
	# north side of the middle hill (the ground behind it rises to 5 m and was open underneath)
	[Vector2(-18.4, -25.3), Vector2(-12.6, -25.3), 2.75], [Vector2(-12.6, -25.3), Vector2(-6.6, -25.3), 3.1],
	[Vector2(-6.6, -25.3), Vector2(-3.6, -25.3), 3.55], [Vector2(-3.6, -25.3), Vector2(-1.1, -25.3), 3.25],
	[Vector2(-1.1, -25.3), Vector2(3.4, -25.3), 4.65], [Vector2(3.4, -25.3), Vector2(8.6, -25.3), 5.05],
	# block under a west building ledge [.., width]
	[Vector2(-46.2, -9.6), Vector2(-39.6, -9.6), 3.0, 5.0],
]
const AREA := Rect2(-61.0, -69.0, 130.0, 138.0)   # x, z of the model, around this chunk's origin

func _ready() -> void:
	var park := (load("res://maps/boom_park/boom_park.glb") as PackedScene).instantiate() as Node3D
	park.transform = Transform3D(Basis.from_scale(Vector3.ONE * S), OFFSET)
	add_child(park)
	_build_collision(park, park.transform)
	_build_rack()
	_build_skirts()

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

# 13.3 - same rack and boards as the Skate Plaza (scripts/skateboard.gd)
func _build_rack() -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#1f2937")
	# size, centre (from RACK)
	for part in [[Vector3(3.1, 0.12, 0.48), Vector3(0, 0.06, 0)], [Vector3(3.1, 0.12, 0.09), Vector3(0, 0.51, 0.27)],
			[Vector3(0.1, 0.62, 0.1), Vector3(-1.44, 0.31, 0.27)], [Vector3(0.1, 0.62, 0.1), Vector3(1.44, 0.31, 0.27)]]:
		var mesh := BoxMesh.new()
		mesh.size = part[0]
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = dark
		mi.position = RACK + part[1]
		add_child(mi)
	var box := BoxShape3D.new()
	box.size = Vector3(3.1, 0.62, 0.55)
	var collider := CollisionShape3D.new()
	collider.shape = box
	var body := StaticBody3D.new()
	body.position = RACK + Vector3(0, 0.31, 0.04)
	body.add_child(collider)
	add_child(body)
	var boards := Skateboard.new()
	boards.radius = BOARD_RANGE
	boards.position = RACK + Vector3(0, 0.12, 0)
	add_child(boards)

func _build_skirts() -> void:
	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color("#9aa1ab")
	concrete.roughness = 1.0
	for part in SKIRTS:
		var a: Vector2 = part[0]
		var b: Vector2 = part[1]
		var size := Vector3(part[3] if part.size() > 3 else 0.4, part[2], a.distance_to(b))
		var mesh := BoxMesh.new()
		mesh.size = size
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = concrete
		var shape := BoxShape3D.new()
		shape.size = size
		var collider := CollisionShape3D.new()
		collider.shape = shape
		var body := StaticBody3D.new()
		body.position = Vector3((a.x + b.x) / 2.0, part[2] / 2.0, (a.y + b.y) / 2.0)
		body.rotation.y = atan2(b.x - a.x, b.y - a.y)
		body.add_child(collider)
		body.add_child(mi)
		add_child(body)

# Ramps are steeper than Godot's default 45 degrees (solo.gd raises the floor angle while I am here).
# No boundary walls of its own: the open world already has them.
func is_steep(at: Vector3) -> bool:
	var p := to_local(at)
	return AREA.has_point(Vector2(p.x, p.z))
