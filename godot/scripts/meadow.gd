extends Node3D
# Step 6.2 - the Meadow map: grass disc, soil circle, the old tree (meadow_tree.glb), an octagon
# bench round the trunk, flowers, grass tufts and butterflies. Web numbers (units) * UNIT = metres.
# Origin = tree trunk. Add this node to a world; world.spawn = Meadow.SPAWN.

const Graphics := preload("res://scripts/graphics.gd")
const UNIT := 1.8 / 5.25
const RADIUS := 36.0            # walkable grass disc (m)
const TREE_HEIGHT := 14.0       # m
const SOIL_R := 10.5 * UNIT
const Sitting := preload("res://scripts/sitting.gd")
const Grass := preload("res://scripts/grass.gd")
const Foliage := preload("res://scripts/foliage.gd")
const BENCH_IN := 3.9 * UNIT
const BENCH_OUT := 5.5 * UNIT
const SEAT_Y := 1.75 * UNIT
const SPAWN := Vector3(0, 0, 4.6)   # south of the bench, looking at the tree

var flies: Array = []
var clock := 0.0
var song: AudioStreamPlayer
var song_volume := 0.0

func _ready() -> void:
	_ground()
	_soil()
	_tree()
	_bench()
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
	var d := Vector2(at.x - global_position.x, at.z - global_position.z).length()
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
	instance.material_override = _material(Color("#426b24"))
	body.add_child(instance)
	add_child(body)
	# invisible fence round the edge
	var count := 36
	for i in count:
		var a := TAU * i / count
		var wall := StaticBody3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(TAU * RADIUS / count + 0.6, 8, 1)
		var c := CollisionShape3D.new()
		c.shape = box
		wall.add_child(c)
		wall.position = Vector3(sin(a) * (RADIUS + 0.4), 4, cos(a) * (RADIUS + 0.4))
		wall.rotation.y = a
		add_child(wall)

func _soil() -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = SOIL_R
	mesh.bottom_radius = SOIL_R + 0.15
	mesh.height = 0.08
	mesh.radial_segments = 40
	mesh.rings = 1
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position.y = 0.03
	instance.material_override = _material(Color("#6e3a22"))
	add_child(instance)

# The glb is a Sketchfab export with odd units: measure it, scale to TREE_HEIGHT and stand the
# trunk on the origin.
func _tree() -> void:
	var scene := load("res://assets/models/meadow_tree.glb") as PackedScene
	var tree: Node3D = null
	if scene != null:
		tree = scene.instantiate() as Node3D
	if tree == null:
		_fallback_tree()
		return
	add_child(tree)
	var inverse := tree.global_transform.affine_inverse()
	var box := AABB()
	var trunk := AABB()
	var has_trunk := false
	var first := true
	for m in tree.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var a: AABB = inverse * mi.global_transform * mi.get_aabb()
		box = a if first else box.merge(a)
		if "trunk" in mi.name.to_lower():
			trunk = a
			has_trunk = true
		first = false
		for i in mi.get_surface_override_material_count():
			var base := mi.get_active_material(i) as BaseMaterial3D
			if base == null:
				continue
			var mat := base.duplicate() as BaseMaterial3D
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			if base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR   # no sorting cost on phones
				mat.alpha_scissor_threshold = 0.5
			mi.set_surface_override_material(i, mat)
			Foliage.sway(mi, i, mat, base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED)
	if box.size.y < 0.001:
		return
	var k := TREE_HEIGHT / box.size.y
	var mid := trunk.get_center() if has_trunk else box.get_center()
	tree.scale = Vector3.ONE * k
	var foot := _root_line(tree) if has_trunk else box.position.y   # a few thin roots hang far below
	tree.position = Vector3(-mid.x * k, -foot * k, -mid.z * k)
	Foliage.leaf_fall(self, Vector3.ZERO, TREE_HEIGHT * 0.45, 5.0, "green")   # 9.7
	var body := StaticBody3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 1.1
	shape.height = 10.0
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position.y = 5.0
	body.add_child(c)
	add_child(body)

# height (tree space) below which only the 4% lowest trunk vertices are: that is where the ground goes
func _root_line(tree: Node3D) -> float:
	var ys := PackedFloat32Array()
	var inverse := tree.global_transform.affine_inverse()
	for m in tree.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not "trunk" in mi.name.to_lower():
			continue
		var xf := inverse * mi.global_transform
		for i in mi.mesh.get_surface_count():
			for v in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				ys.append((xf * (v as Vector3)).y)
	ys.sort()
	return ys[ys.size() / 25] if not ys.is_empty() else 0.0

func _fallback_tree() -> void:
	var trunk := MeshInstance3D.new()
	var t := CylinderMesh.new()
	t.top_radius = 0.9
	t.bottom_radius = 1.2
	t.height = 8.0
	trunk.mesh = t
	trunk.position.y = 4.0
	trunk.material_override = _material(Color("#6b4428"))
	add_child(trunk)
	var crown := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 5.0
	s.height = 9.0
	crown.mesh = s
	crown.position.y = 10.0
	crown.material_override = _material(Color("#4f8f2e"))
	add_child(crown)

func _bench() -> void:
	var wood := _material(Color("#8a5a35"))
	var post := _material(Color("#5a3a20"))
	var centre := (BENCH_IN + BENCH_OUT) / 2.0
	var width := 2.0 * centre * tan(PI / 8.0)
	for k in 8:
		var ry := k * PI / 4.0
		var seat := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(width, 0.08, BENCH_OUT - BENCH_IN)
		seat.mesh = box
		seat.material_override = wood
		seat.position = Vector3(sin(ry) * centre, SEAT_Y - 0.04, cos(ry) * centre)
		seat.rotation.y = ry
		add_child(seat)
		Sitting.add_seat(self, Vector3(sin(ry) * centre, SEAT_Y + 0.25 * UNIT, cos(ry) * centre), ry, "bench")   # 9.5
		var va := ry + PI / 8.0
		var corner := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.12, SEAT_Y - 0.08, 0.12)
		corner.mesh = pb
		corner.material_override = post
		var rv := BENCH_OUT / cos(PI / 8.0) - 0.05
		corner.position = Vector3(sin(va) * rv, (SEAT_Y - 0.08) / 2.0, cos(va) * rv)
		add_child(corner)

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
		return r > SOIL_R + 0.2 and r < RADIUS - 0.3)
	# lush trees round the edge (like the web lawns)
	var tree_rng := RandomNumberGenerator.new()
	tree_rng.seed = 5
	for i in 12:
		var a := TAU * i / 12.0 + 0.2
		var r := RADIUS - 3.0 - tree_rng.randf() * 5.0
		var at := Vector3(sin(a) * r, 0, cos(a) * r)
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
		var p := _spot(rng, 3.4, RADIUS - 1.0)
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
		flies.append({"node": node, "r": 3.0 + rng.randf() * (RADIUS - 8.0), "phase": rng.randf() * TAU,
			"speed": (0.04 + rng.randf() * 0.07) * (1.0 if i % 2 == 0 else -1.0), "y": 0.5 + rng.randf() * 1.2})
