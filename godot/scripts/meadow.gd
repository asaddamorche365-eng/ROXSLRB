extends Node3D
# Step 6.2 - the Meadow map: grass disc, the stone fort with the big oak, flowers, grass tufts and
# butterflies. Web numbers (units) * UNIT = metres. Origin = middle of the courtyard. Add this node to a world; world.spawn = Meadow.SPAWN.

const PRELOAD := ["res://assets/models/fort_island.glb", "res://assets/models/oak_tree.glb"]   # 22.1 streamer.gd reads these in a thread before the map is built
const Graphics := preload("res://scripts/graphics.gd")
const UNIT := 1.8 / 5.25
const RADIUS := 36.0            # walkable grass disc (m)
const FORT_S := 2.4             # model units -> metres
const FORT_BASE := 0.15         # model height that sits on the ground
const FORT_R := 13.6            # keep flowers and grass tufts outside this (m)
const PLANTER := Vector3(-2.43, 2.2, -2.44)   # soil of the round planter (model units)
const OAK_MIDDLE := Vector3(-4.1, 0, -7.0)   # middle of the crown inside oak_tree.glb (it is NOT at the origin)
const OAK_SCALE := 0.85
const OAK_LIFT := 2.6           # crown bottom above the planter soil (m), so it clears heads on the rim
const SEAT_R := 2.5             # courtyard wall: radius and top (model units)
const SEAT_TOP := 1.57
const RIM_R := 3.85             # top of the planter: sitting radius from the trunk and rim height (m)
const RIM_TOP := 5.74
const Sitting := preload("res://scripts/sitting.gd")
const Grass := preload("res://scripts/grass.gd")
const Foliage := preload("res://scripts/foliage.gd")
const OakLeaves := preload("res://scripts/oak_leaves.gd")
const Roads := preload("res://scripts/roads.gd")
const SPAWN := Vector3(6.0, 0, 15.0)   # in front of the stairs

var flies: Array = []
var oak_mat: ShaderMaterial
var bark_mat: StandardMaterial3D
var clock := 0.0
var song: AudioStreamPlayer
var song_volume := 0.0

func _ready() -> void:
	_ground()
	_fort()
	_tree()
	_seats()
	_plants()
	_butterflies()
	song = AudioStreamPlayer.new()   # 10.2 - the big tree's song
	var stream := load("res://assets/sounds/tree_song.mp3") as AudioStreamMP3
	stream.loop = true
	song.stream = stream
	song.bus = "Music"
	add_child(song)

func _process(delta: float) -> void:
	clock += delta
	_tree_song(delta)
	_tree_light()
	for f in flies:
		var node: Node3D = f["node"]
		var a: float = f["phase"] + clock * f["speed"]
		var r: float = f["r"] + sin(clock * 0.7 + f["phase"]) * 1.0
		var at := Vector3(cos(a) * r, f["y"] + sin(clock * 2.3 + f["phase"]) * 0.25, sin(a) * r)
		at += global_position   # 11.1: the chunk has an offset
		node.look_at_from_position(at, at + Vector3(-sin(a) * signf(f["speed"]), 0, cos(a) * signf(f["speed"])))
		var flap := sin(clock * 16.0 + f["phase"]) * 1.0
		(node.get_node("WingL") as Node3D).rotation.z = flap
		(node.get_node("WingR") as Node3D).rotation.z = -flap

# Like the web game: full volume near the trunk, fades out walking away, restarts when you come back.
func _tree_song(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var world := get_parent()
	var at: Vector3 = world.player.global_position if world and world.get("player") else (cam.global_position if cam else SPAWN)
	var d := at.distance_to(global_position)   # 3D: silent from the Sky Castle above
	var target := 0.7 * clampf((50.0 * UNIT - d) / (38.0 * UNIT), 0.0, 1.0)
	song_volume = lerpf(song_volume, target, minf(1.0, delta * 3.0))
	song.volume_db = linear_to_db(maxf(song_volume, 0.0001))
	if target > 0.01 and not song.playing:
		song.play()
	elif target <= 0.01 and song_volume < 0.01 and song.playing:
		song.stop()

func _material(color: Color, double_sided := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _ground() -> void:
	var body := StaticBody3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = RADIUS
	shape.height = 1.0
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = -0.5
	body.add_child(collider)
	var mesh := CylinderMesh.new()
	mesh.top_radius = RADIUS
	mesh.bottom_radius = RADIUS
	mesh.height = 1.0
	mesh.radial_segments = 48
	mesh.rings = 1
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position.y = -0.5
	instance.material_override = Grass.ground_material()
	body.add_child(instance)
	add_child(body)

# The stone fort (assets/models/fort_island.glb, model units) with the big turkey oak in its round
# planter. Model y 0.15 = the meadow ground; the stairs face south (+z), towards the spawn.
func _place(v: Vector3) -> Vector3:
	return (v - Vector3(0, FORT_BASE, 0)) * FORT_S

func _fort() -> void:
	var fort := (load("res://assets/models/fort_island.glb") as PackedScene).instantiate() as Node3D
	fort.scale = Vector3.ONE * FORT_S
	fort.position = _place(Vector3.ZERO)
	add_child(fort)
	var faces := PackedVector3Array()
	var inverse := global_transform.affine_inverse()
	for m in fort.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var mat := mi.get_active_material(0) as BaseMaterial3D
		if mat != null:
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		if "nord_grass" in str(mi.name):
			continue   # walk through the dry grass
		var xf := inverse * mi.global_transform
		for v in mi.mesh.get_faces():
			faces.append(xf * v)
	# an invisible ramp over the steps, so walking up the stairs just works
	var a := _place(Vector3(1.7, 0.15, 3.93))
	var b := _place(Vector3(3.05, 0.15, 3.93))
	var c := _place(Vector3(3.05, 1.21, 1.83))
	var d := _place(Vector3(1.7, 1.21, 1.83))
	faces.append_array(PackedVector3Array([a, b, c, a, c, d]))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	var body := StaticBody3D.new()
	body.add_child(collider)
	add_child(body)

func _tree() -> void:
	var tree := (load("res://assets/models/oak_tree.glb") as PackedScene).instantiate() as Node3D
	tree.scale = Vector3.ONE * OAK_SCALE
	tree.position = _place(PLANTER) - OAK_MIDDLE * OAK_SCALE + Vector3(0, OAK_LIFT, 0)
	add_child(tree)
	_trunk(_place(PLANTER))
	oak_mat = OakLeaves.material()   # 14.2: green / pink / yellow leaf patches, 14.3: only the leaves move in the wind
	var mat := oak_mat
	for m in tree.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_override = mat
	Foliage.leaf_fall(self, Vector3(PLANTER.x, 0, PLANTER.z) * FORT_S, 6.0, 8.0, "green")   # 9.7

# the scan has no usable trunk, so the lifted crown gets one that stands in the middle of the planter
func _trunk(foot: Vector3) -> void:
	bark_mat = _material(Color("#4a3525"))
	_limb(foot + Vector3(0, -0.2, 0), foot + Vector3(0, 6.0, 0), 0.75, 0.45)
	for i in 5:
		var a := TAU * i / 5.0 + 0.4
		var from := foot + Vector3(0, 3.2 + 0.45 * i, 0)
		_limb(from, from + Vector3(cos(a) * 3.2, 3.0, sin(a) * 3.2), 0.28, 0.08)
	var shape := CylinderShape3D.new()
	shape.radius = 0.75
	shape.height = 6.0
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = foot + Vector3(0, 3.0, 0)
	var body := StaticBody3D.new()
	body.add_child(collider)
	add_child(body)

func _limb(from: Vector3, to: Vector3, r0: float, r1: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = r0
	mesh.top_radius = r1
	mesh.height = from.distance_to(to)
	mesh.radial_segments = 8
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = bark_mat
	mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) / 2.0)
	add_child(mi)

# more trees all round the fort, in two rings; the way to the stairs, the car and the paths stay open
func _grove(low: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var entries := []
	var body := StaticBody3D.new()
	add_child(body)
	for ring in [[18.5, 12], [25.0, 18]]:
		var count: int = int(ring[1]) / (2 if low else 1)
		for i in count:
			var a := TAU * (i + 0.5) / count + rng.randf_range(-0.12, 0.12)
			var r: float = float(ring[0]) + rng.randf_range(-1.5, 1.5)
			var at := Vector3(sin(a) * r, 0, cos(a) * r)
			var height := rng.randf_range(5.0, 8.0)
			var yaw := rng.randf() * TAU
			var flat := Vector2(at.x, at.z)
			if Roads.on_road(flat, 2.0) or flat.distance_to(Vector2(SPAWN.x, SPAWN.z)) < 7.0 \
					or flat.distance_to(Vector2(11.5, 11.0)) < 5.0 or (at.z > 8.0 and absf(at.x - 4.0) < 5.0):
				continue
			entries.append([at, height, ["green", "green", "autumn", "green", "pink"][i % 5], yaw, i])
			var shape := CylinderShape3D.new()
			shape.radius = 0.4
			shape.height = 4.0
			var c := CollisionShape3D.new()
			c.shape = shape
			c.position = at + Vector3(0, 2.0, 0)
			body.add_child(c)
	Foliage.add_forest(self, global_position, entries.map(func(e): return [e[0] + global_position, e[1], e[2], e[3], e[4]]), 120.0)

# the oak is unshaded, so it follows the day / night sky by hand
func _tree_light() -> void:
	var world := get_parent()
	var sky = world.get("sky_cycle") if world else null
	if sky == null or oak_mat == null:
		return
	var day := smoothstep(-0.28, 0.38, float(sky.elevation))
	oak_mat.set_shader_parameter("day_tint", Color(0.2, 0.25, 0.4).lerp(Color.WHITE, day))

# stone seats: pairs on the low wall round the courtyard, facing the middle
func _seats() -> void:
	for deg in [90.0, 150.0, 270.0, 330.0]:
		for side in [-7.0, 7.0]:
			var a := deg_to_rad(deg + side)
			var at := _place(Vector3(sin(a) * SEAT_R, SEAT_TOP, cos(a) * SEAT_R))
			Sitting.add_seat(self, at + Vector3(0, 0.25 * UNIT, 0), a + PI, "bench")   # 9.5
	# on top: pairs on the planter rim, legs over the edge, facing out
	var middle := _place(PLANTER)
	for deg in [0.0, 90.0, 180.0, 270.0]:
		for side in [-7.5, 7.5]:
			var a := deg_to_rad(deg + side)
			var at := Vector3(middle.x + sin(a) * RIM_R, RIM_TOP + 0.25 * UNIT, middle.z + cos(a) * RIM_R)
			Sitting.add_seat(self, at, a, "bench")

func _head_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := i * 1.047
		for v in [Vector3.ZERO, Vector3(cos(a + 0.45), 0, sin(a + 0.45)) * 0.1, Vector3(cos(a - 0.45), 0, sin(a - 0.45)) * 0.1]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	return st.commit()

func _spot(rng: RandomNumberGenerator, inner: float, outer: float) -> Vector2:
	var t := rng.randf() * TAU
	var r := sqrt(inner * inner + rng.randf() * (outer * outer - inner * inner))
	return Vector2(cos(t) * r, sin(t) * r)

func _plants() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6162
	var low := Graphics.is_low()
	var flowers := 350 if low else 900
	Grass.add(self, Rect2(-RADIUS, -RADIUS, RADIUS * 2.0, RADIUS * 2.0), func(x: float, z: float) -> bool:
		var r := Vector2(x, z).length()
		return r > FORT_R and r < RADIUS - 0.3)
	# lush trees round the edge (like the web lawns)
	var tree_rng := RandomNumberGenerator.new()
	tree_rng.seed = 5
	for i in 12:
		var a := TAU * i / 12.0 + 0.2
		var r := RADIUS - 3.0 - tree_rng.randf() * 5.0
		var at := Vector3(sin(a) * r, 0, cos(a) * r)
		if Roads.on_road(Vector2(at.x, at.z), 1.5):   # 11.3: keep the paths clear
			tree_rng.randf()
			tree_rng.randf()
			continue
		Foliage.add_tree(self, at, 6.0 + tree_rng.randf() * 2.5, ["green", "pink", "green", "autumn"][i % 4], tree_rng.randf() * TAU, i)
		var body := StaticBody3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.4
		shape.height = 4.0
		var c := CollisionShape3D.new()
		c.shape = shape
		c.position = at + Vector3(0, 2.0, 0)
		body.add_child(c)
		add_child(body)
	_grove(low)
	# flower stems + heads
	var stems := MultiMesh.new()
	stems.transform_format = MultiMesh.TRANSFORM_3D
	var stem_mesh := BoxMesh.new()
	stem_mesh.size = Vector3(0.02, 1.0, 0.02)
	stems.mesh = stem_mesh
	stems.instance_count = flowers
	var heads := MultiMesh.new()
	heads.transform_format = MultiMesh.TRANSFORM_3D
	heads.use_colors = true
	heads.mesh = _head_mesh()
	heads.instance_count = flowers
	var tones := [Color("#ff5d8f"), Color("#ffd23f"), Color.WHITE, Color("#b06cff"), Color("#ff7a3d"), Color("#5ec8ff")]
	for i in flowers:
		var p := _spot(rng, FORT_R, RADIUS - 1.0)
		var h := (0.55 + rng.randf() * 0.7) * UNIT
		stems.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(1, h, 1)), Vector3(p.x, h / 2.0, p.y)))
		var tilt := Basis.from_euler(Vector3((rng.randf() - 0.5) * 0.6, rng.randf() * TAU, (rng.randf() - 0.5) * 0.6))
		heads.set_instance_transform(i, Transform3D(tilt.scaled(Vector3.ONE * (0.7 + rng.randf() * 0.6)), Vector3(p.x, h + 0.02, p.y)))
		heads.set_instance_color(i, tones[i % 6])
	var stem_node := MultiMeshInstance3D.new()
	stem_node.multimesh = stems
	stem_node.material_override = _material(Color("#3f7a22"))
	add_child(stem_node)
	var head_node := MultiMeshInstance3D.new()
	head_node.multimesh = heads
	var head_mat := _material(Color.WHITE, true)
	head_mat.vertex_color_use_as_albedo = true
	head_node.material_override = head_mat
	add_child(head_node)

func _butterflies() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var count := 10 if Graphics.is_low() else 22
	var wing := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
		Vector3.ZERO, Vector3(0.26, 0, 0.19), Vector3(0.19, 0, 0),
		Vector3.ZERO, Vector3(0.19, 0, 0), Vector3(0.15, 0, -0.15)])
	wing.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var tones := [Color("#ff5d8f"), Color("#ffd23f"), Color.WHITE, Color("#b06cff"), Color("#ff7a3d"), Color("#5ec8ff")]
	for i in count:
		var node := Node3D.new()
		var mat := _material(tones[i % 6], true)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for side in ["WingL", "WingR"]:
			var w := MeshInstance3D.new()
			w.name = side
			w.mesh = wing
			w.material_override = mat
			if side == "WingR":
				w.scale.x = -1.0
			node.add_child(w)
		add_child(node)
		flies.append({"node": node, "r": FORT_R + rng.randf() * (RADIUS - FORT_R - 3.0), "phase": rng.randf() * TAU,
			"speed": (0.04 + rng.randf() * 0.07) * (1.0 if i % 2 == 0 else -1.0), "y": 0.5 + rng.randf() * 1.2})
