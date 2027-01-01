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

const MODEL_ORIGINAL := 0
const MODEL_GT := 1
const GT_WHEEL_RADIUS := 0.34
const GT_FRONT_AXLE := 1.34
const GT_REAR_AXLE := -1.32
const GT_TRACK_HALF := 0.887
const GT_STEER := 0.46
const CAR_GROUP := &"roxs_drivable_cars"

# Subdivision and mesh construction run once. All local and remote GTs
# share the resulting meshes, but have independent wheel transforms.
static var _gt_body_mesh: ArrayMesh
static var _gt_wheel_mesh: ArrayMesh

var model_index := MODEL_ORIGINAL
var steer_angle := 0.0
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
		var travel := speed_ms * delta / maxf(0.1, float(w["radius"]))
		if w.has("phase"):
			var phase := wrapf(float(w["phase"]) + travel, -PI, PI)
			w["phase"] = phase
			p.basis = Basis(Vector3.RIGHT, phase)
		else:
			p.rotation.x = wrapf(p.rotation.x + travel, -PI, PI)

static func steer_wheels(list: Array, angle: float) -> void:
	for w in list:
		if w.has("steering"):
			var steering: Node3D = w["steering"]
			steering.rotation.y = clampf(angle, -GT_STEER, GT_STEER)

# ---- GT: a stack of tapered box cages, smoothed using uniform cubic
# B-spline subdivision. Each Vector4 is a box section:
# (longitudinal position, half width, bottom height, top height).
# Extra corner vertices act as support loops for crisp shoulder lines.
static func _gt_section(section: Vector4, taper: float) -> PackedVector3Array:
	var z := section.x
	var width := section.y
	var low := section.z
	var high := section.w
	var height := high - low
	var top := width * taper
	return PackedVector3Array([
		Vector3(-width * 0.76, low, z),
		Vector3(width * 0.76, low, z),
		Vector3(width, low + height * 0.13, z),
		Vector3(width, low + height * 0.66, z),
		Vector3(top, high - height * 0.10, z),
		Vector3(top * 0.77, high, z),
		Vector3(-top * 0.77, high, z),
		Vector3(-top, high - height * 0.10, z),
		Vector3(-width, low + height * 0.66, z),
		Vector3(-width, low + height * 0.13, z)
	])

# Cubic subdivision mask: even vertices use 1:6:1, odd vertices
# bisect edges. Cross sections wrap, longitudinal curves retain ends.
static func _gt_subdivide(points: PackedVector3Array, closed: bool) -> PackedVector3Array:
	var refined := PackedVector3Array()
	var count := points.size()
	for i in count:
		var previous := (i + count - 1) % count
		var following := (i + 1) % count
		if not closed and (i == 0 or i == count - 1):
			refined.append(points[i])
		else:
			refined.append((points[previous] + points[i] * 6.0 + points[following]) * 0.125)
		if closed or i < count - 1:
			refined.append((points[i] + points[following]) * 0.5)
	return refined

static func _gt_shell(st: SurfaceTool, sections: Array[Vector4], taper: float, colour: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	for section in sections:
		rings.append(_gt_subdivide(_gt_section(section, taper), true))
	var sides := rings[0].size()
	var rows := rings.size() * 2 - 1
	var surface: Array[PackedVector3Array] = []
	for row in rows:
		var ring := PackedVector3Array()
		ring.resize(sides)
		surface.append(ring)
	for column in sides:
		var curve := PackedVector3Array()
		for ring in rings:
			curve.append(ring[column])
		var refined := _gt_subdivide(curve, false)
		for row in rows:
			surface[row][column] = refined[row]

	# Derivatives of the refined surface give smooth normals across
	# both the box corners and the longitudinal section boundaries.
	var normals: Array[PackedVector3Array] = []
	for row in rows:
		var normal_ring := PackedVector3Array()
		for column in sides:
			var across := surface[row][(column + 1) % sides] - surface[row][(column + sides - 1) % sides]
			var along := surface[mini(row + 1, rows - 1)][column] - surface[maxi(row - 1, 0)][column]
			normal_ring.append(across.cross(along).normalized())
		normals.append(normal_ring)
	for row in range(rows - 1):
		for column in sides:
			var next := (column + 1) % sides
			for corner: Vector2i in [
				Vector2i(row, column), Vector2i(row + 1, column), Vector2i(row + 1, next),
				Vector2i(row, column), Vector2i(row + 1, next), Vector2i(row, next)
			]:
				st.set_color(colour)
				st.set_normal(normals[corner.x][corner.y])
				st.add_vertex(surface[corner.x][corner.y])

	# Close the nose and tail with flat end faces.
	for end_row: int in [0, rows - 1]:
		var centre := Vector3.ZERO
		for point in surface[end_row]:
			centre += point
		centre /= float(sides)
		var normal := Vector3.FORWARD if end_row == 0 else Vector3.BACK
		for column in sides:
			var next := (column + 1) % sides
			var a := surface[end_row][column]
			var b := surface[end_row][next]
			for point: Vector3 in [centre, a if end_row == 0 else b, b if end_row == 0 else a]:
				st.set_color(colour)
				st.set_normal(normal)
				st.add_vertex(point)

# Merge small mechanical details into the same indexed mesh rather
# than giving every trim strip, spoke and lamp its own draw call.
static func _gt_primitive(st: SurfaceTool, primitive: PrimitiveMesh, at: Vector3, orientation: Basis, colour: Color) -> void:
	var arrays := primitive.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for index: int in indices:
		st.set_color(colour)
		st.set_normal(orientation * normals[index])
		st.add_vertex(at + orientation * vertices[index])

static func _gt_box(st: SurfaceTool, at: Vector3, dimensions: Vector3, colour: Color, orientation: Basis = Basis.IDENTITY) -> void:
	var box := BoxMesh.new()
	box.size = dimensions
	_gt_primitive(st, box, at, orientation, colour)

static func _gt_disc(st: SurfaceTool, radius: float, thickness: float, at: Vector3, colour: Color) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = thickness
	cylinder.radial_segments = 20
	cylinder.rings = 0
	_gt_primitive(st, cylinder, at, Basis(Vector3.BACK, PI * 0.5), colour)

static func _gt_material(roughness: float, metallic: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = roughness
	mat.metallic = metallic
	return mat

static func _gt_finish_surface(st: SurfaceTool, mesh: ArrayMesh, mat: StandardMaterial3D) -> void:
	st.index()
	st.set_material(mat)
	st.commit(mesh)

static func _gt_build_body() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var paint := Color("#ff501b")
	var carbon := Color("#141921")
	var intake := Color("#080e16")
	var alloy := Color("#a5b4c4")
	var glass := Color("#102538")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Low central tub. Narrow sections behind the wheels leave space
	# for their moving outer faces, with a wider waist between axles.
	var tub: Array[Vector4] = [
		Vector4(-2.12, 0.72, 0.24, 0.65),
		Vector4(-2.01, 0.87, 0.17, 0.75),
		Vector4(-1.77, 0.82, 0.14, 0.77),
		Vector4(-1.65, 0.71, 0.14, 0.76),
		Vector4(-1.02, 0.71, 0.14, 0.72),
		Vector4(-0.85, 0.90, 0.14, 0.76),
		Vector4(-0.45, 0.91, 0.14, 0.77),
		Vector4(0.66, 0.90, 0.14, 0.71),
		Vector4(0.89, 0.86, 0.14, 0.68),
		Vector4(1.02, 0.69, 0.14, 0.65),
		Vector4(1.66, 0.69, 0.14, 0.58),
		Vector4(1.83, 0.85, 0.14, 0.55),
		Vector4(2.06, 0.82, 0.16, 0.51),
		Vector4(2.15, 0.70, 0.21, 0.46)
	]
	_gt_shell(st, tub, 0.98, paint)

	# A second box cage forms the continuous upper body. Raised
	# sections over the axles form the front and rear wheel arches.
	var shoulders: Array[Vector4] = [
		Vector4(-2.13, 0.79, 0.48, 0.78),
		Vector4(-2.02, 0.92, 0.44, 0.85),
		Vector4(-1.81, 0.98, 0.42, 0.88),
		Vector4(-1.70, 1.00, 0.59, 0.90),
		Vector4(-1.54, 1.01, 0.72, 0.92),
		Vector4(-1.32, 1.01, 0.75, 0.93),
		Vector4(-1.10, 1.00, 0.72, 0.90),
		Vector4(-0.94, 0.98, 0.57, 0.86),
		Vector4(-0.80, 0.96, 0.42, 0.83),
		Vector4(-0.38, 0.93, 0.38, 0.81),
		Vector4(0.58, 0.92, 0.37, 0.77),
		Vector4(0.85, 0.95, 0.42, 0.76),
		Vector4(0.99, 0.98, 0.58, 0.79),
		Vector4(1.15, 0.99, 0.71, 0.82),
		Vector4(1.34, 0.99, 0.74, 0.84),
		Vector4(1.54, 0.98, 0.71, 0.80),
		Vector4(1.70, 0.97, 0.56, 0.72),
		Vector4(1.82, 0.94, 0.35, 0.65),
		Vector4(2.04, 0.86, 0.29, 0.54),
		Vector4(2.15, 0.70, 0.27, 0.46)
	]
	_gt_shell(st, shoulders, 0.91, paint)

	# Painted roof floating above the wraparound dark greenhouse.
	var roof: Array[Vector4] = [
		Vector4(-0.88, 0.53, 1.13, 1.17),
		Vector4(-0.65, 0.61, 1.22, 1.28),
		Vector4(-0.42, 0.65, 1.28, 1.34),
		Vector4(-0.08, 0.65, 1.29, 1.35),
		Vector4(0.16, 0.61, 1.26, 1.32),
		Vector4(0.32, 0.55, 1.21, 1.26)
	]
	_gt_shell(st, roof, 0.94, paint)
	for side: float in [-1.0, 1.0]:
		# Rear flying buttresses, mirror housings and sculpted sills.
		var buttress := Basis(Vector3.RIGHT, -0.39)
		_gt_box(st, Vector3(side * 0.655, 1.024, -1.02), Vector3(0.105, 0.10, 0.94), paint, buttress)
		_gt_box(st, Vector3(side * 0.914, 0.196, 0.02), Vector3(0.09, 0.12, 1.69), paint)
		_gt_box(st, Vector3(side * 0.949, 0.876, 0.53), Vector3(0.20, 0.081, 0.185), paint, Basis(Vector3.UP, -side * 0.19))
	var paint_mat := _gt_material(0.20, 0.38)
	paint_mat.clearcoat_enabled = true
	paint_mat.clearcoat = 0.82
	paint_mat.clearcoat_roughness = 0.12
	_gt_finish_surface(st, mesh, paint_mat)

	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var canopy: Array[Vector4] = [
		Vector4(-1.44, 0.57, 0.81, 0.87),
		Vector4(-1.28, 0.67, 0.79, 0.97),
		Vector4(-0.93, 0.74, 0.77, 1.15),
		Vector4(-0.60, 0.78, 0.75, 1.28),
		Vector4(-0.34, 0.785, 0.75, 1.32),
		Vector4(0.06, 0.78, 0.73, 1.32),
		Vector4(0.31, 0.77, 0.72, 1.26),
		Vector4(0.66, 0.75, 0.71, 1.055),
		Vector4(0.97, 0.70, 0.70, 0.81),
		Vector4(1.05, 0.63, 0.70, 0.755)
	]
	_gt_shell(st, canopy, 0.77, glass)
	_gt_finish_surface(st, mesh, _gt_material(0.14, 0.44))

	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Black splitter, central radiator mouth, diffuser and rear lip.
	_gt_box(st, Vector3(0, 0.145, 1.986), Vector3(1.69, 0.059, 0.35), carbon)
	_gt_box(st, Vector3(0, 0.302, 2.146), Vector3(0.92, 0.157, 0.037), intake)
	_gt_box(st, Vector3(0, 0.237, -2.049), Vector3(1.62, 0.16, 0.18), carbon)
	_gt_box(st, Vector3(0, 0.592, -2.137), Vector3(1.55, 0.179, 0.041), intake)
	_gt_box(st, Vector3(0, 0.851, -1.981), Vector3(1.78, 0.048, 0.183), carbon)
	for i in range(-3, 4):
		_gt_box(st, Vector3(float(i) * 0.18, 0.177, -2.069), Vector3(0.023, 0.139, 0.219), carbon)
	for side: float in [-1.0, 1.0]:
		var sweep := Basis(Vector3.UP, side * 0.29)
		_gt_box(st, Vector3(side * 0.635, 0.449, 2.062), Vector3(0.417, 0.101, 0.112), intake, sweep)
		_gt_box(st, Vector3(side * 0.651, 0.299, 2.068), Vector3(0.261, 0.134, 0.09), intake, sweep)
		_gt_box(st, Vector3(side * 0.917, 0.132, 0.02), Vector3(0.107, 0.053, 1.78), carbon)
		_gt_box(st, Vector3(side * 0.926, 0.486, -0.576), Vector3(0.043, 0.278, 0.406), intake, Basis(Vector3.RIGHT, 0.32))
		_gt_box(st, Vector3(side * 0.936, 0.564, -0.57), Vector3(0.04, 0.025, 0.348), carbon, Basis(Vector3.RIGHT, 0.32))
		_gt_box(st, Vector3(side * 0.836, 0.832, 0.53), Vector3(0.204, 0.04, 0.072), carbon)
		_gt_box(st, Vector3(side * 0.61, 0.30, -2.154), Vector3(0.209, 0.103, 0.082), alloy)
		_gt_box(st, Vector3(side * 0.61, 0.30, -2.199), Vector3(0.167, 0.065, 0.012), intake)
		_gt_box(st, Vector3(side * 0.46, 0.845, -1.906), Vector3(0.054, 0.11, 0.085), carbon)
	_gt_finish_surface(st, mesh, _gt_material(0.51, 0.18))

	# One unshaded surface for all LED strips, visible through the
	# day/night cycle without expensive dynamic lights on each car.
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color("#d8f5ff")
	var red := Color("#ff183c")
	for side: float in [-1.0, 1.0]:
		var sweep := Basis(Vector3.UP, side * 0.29)
		_gt_box(st, Vector3(side * 0.635, 0.465, 2.123), Vector3(0.369, 0.038, 0.028), white, sweep)
		_gt_box(st, Vector3(side * 0.783, 0.429, 2.077), Vector3(0.043, 0.083, 0.032), white, sweep)
		_gt_box(st, Vector3(side * 0.549, 0.628, -2.166), Vector3(0.461, 0.043, 0.024), red)
		_gt_box(st, Vector3(side * 0.745, 0.587, -2.166), Vector3(0.07, 0.086, 0.024), red)
	_gt_box(st, Vector3(0, 0.628, -2.165), Vector3(0.65, 0.019, 0.021), Color("#c5092b"))
	var lamp_mat := _gt_material(0.25, 0.0)
	lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_gt_finish_surface(st, mesh, lamp_mat)
	return mesh

static func _gt_build_wheel() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rubber := Color("#151820")
	var rim := Color("#677687")
	var spoke := Color("#d3dae0")
	var recess := Color("#222d38")
	_gt_disc(st, GT_WHEEL_RADIUS, 0.224, Vector3.ZERO, rubber)
	_gt_disc(st, 0.258, 0.231, Vector3.ZERO, rim)
	_gt_disc(st, 0.229, 0.235, Vector3.ZERO, recess)
	for side: float in [-1.0, 1.0]:
		for i in 5:
			var angle := TAU * float(i) / 5.0
			var orientation := Basis(Vector3.RIGHT, angle)
			var centre := orientation * Vector3(side * 0.123, 0.137, 0.0)
			_gt_box(st, centre, Vector3(0.017, 0.205, 0.037), spoke, orientation * Basis(Vector3.RIGHT, 0.17))
	_gt_disc(st, 0.064, 0.268, Vector3.ZERO, rim)
	_gt_disc(st, 0.037, 0.273, Vector3.ZERO, Color("#ff501b"))
	_gt_finish_surface(st, mesh, _gt_material(0.43, 0.26))
	return mesh

static func _gt_model(parent: Node3D) -> Array:
	if _gt_body_mesh == null:
		_gt_body_mesh = _gt_build_body()
	if _gt_wheel_mesh == null:
		_gt_wheel_mesh = _gt_build_wheel()
	var body := MeshInstance3D.new()
	body.name = "GTBody"
	body.mesh = _gt_body_mesh
	parent.add_child(body)
	var result: Array = []
	for front: bool in [false, true]:
		for side: float in [-1.0, 1.0]:
			var mount := Node3D.new()
			mount.position = Vector3(side * GT_TRACK_HALF, GT_WHEEL_RADIUS, GT_FRONT_AXLE if front else GT_REAR_AXLE)
			parent.add_child(mount)
			var wheel := MeshInstance3D.new()
			wheel.mesh = _gt_wheel_mesh
			mount.add_child(wheel)
			var entry := {"pivot": wheel, "radius": GT_WHEEL_RADIUS, "phase": 0.0}
			if front:
				entry["steering"] = mount
			result.append(entry)
	return result

func _ready() -> void:
	add_to_group(CAR_GROUP)
	if model_index == MODEL_GT:
		wheels = _gt_model(self)
	else:
		wheels = _wheels(_body(self))
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 0.85, 4.2)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 0.55
	add_child(cs)
	floor_snap_length = 0.3

# 21.2 - other players' cars (no physics); origin = ground contact, front = +Z. Meta "wheels" for spin().
static func make_visual(model: int = MODEL_ORIGINAL) -> Node3D:
	var root := Node3D.new()
	if model == MODEL_GT:
		root.set_meta("wheels", _gt_model(root))
	else:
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
	# world.gd registers the standard Drive button when it enters the
	# tree. Distinguish the GT afterwards if both cars are within reach.
	if model_index == MODEL_GT:
		button.text = "Drive GT"

func _can_drive() -> bool:
	return not player.locked and not player.flying and not player.on_dragon \
		and not player.character.seated and player.in_car == null and player.on_bike == null \
		and player.global_position.distance_squared_to(global_position) < NEAR * NEAR

func toggle() -> void:
	if driving:
		_get_out()
	elif _can_drive():
		_get_in()

# Overlapping interaction radii must not cause one E press to exit
# one car and immediately enter its neighbour.
func _nearest_car() -> bool:
	var distance := player.global_position.distance_squared_to(global_position)
	for node in get_tree().get_nodes_in_group(CAR_GROUP):
		if node == self or node.get("player") != player:
			continue
		var other := node as Node3D
		if other == null:
			continue
		var other_distance := player.global_position.distance_squared_to(other.global_position)
		if other_distance < distance or (is_equal_approx(other_distance, distance) and other.get_instance_id() < get_instance_id()):
			return false
	return true

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		if driving or (_can_drive() and _nearest_car()):
			toggle()
			get_viewport().set_input_as_handled()

func _get_in() -> void:
	driving = true
	heading = rotation.y
	speed = 0.0
	steer_angle = 0.0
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
	var exit_x := -2.2 if model_index == MODEL_GT else 2.2
	var side := global_transform.basis * Vector3(exit_x, 0, 0)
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
		button.text = "Drive GT" if model_index == MODEL_GT else "Drive"

func seat_pos(passenger: bool) -> Vector3:
	return global_transform * (PASSENGER_SEAT if passenger else DRIVER_SEAT)

func _physics_process(delta: float) -> void:
	if button and not driving:
		button.visible = _can_drive()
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
	if model_index == MODEL_GT:
		var target_angle := -steer * GT_STEER / (1.0 + absf(speed) * 0.035)
		steer_angle = lerpf(steer_angle, target_angle, 1.0 - exp(-13.0 * delta))
		steer_wheels(wheels, steer_angle)
	if driving:
		player.position = seat_pos(false)
		player.character.rotation.y = heading
		player.character.animate(0.0, false, delta)
		camera.yaw = lerp_angle(camera.yaw, heading, minf(1.0, delta * 1.8)) if player.move.length() > 0.05 or absf(speed) > 1.0 else camera.yaw
