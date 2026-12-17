extends Node3D
# Step 19.3 - the Snow USMC base (a Roblox place, converted by tools/snow_base/convert.py).
# Chunk of the open world (maps.gd entry "snow_base"). Local origin = the middle of the base, y 0 = snow.
# The base is 86 cells of 80 m in assets/snow_base/cell_X_Z.bin (format: top of convert.py). This script
# keeps only the cells near me: one MultiMesh per shape (1 draw call each), a box/wedge/cylinder
# collider list (built a few per frame), and real trees (Foliage.add_forest). Cells far away are freed.
const SPAWN := Vector3(0.0, 1.0, 262.0)   # on the snow just south of the base
const DIR := "res://assets/snow_base/"
const Graphics := preload("res://scripts/graphics.gd")
const Foliage := preload("res://scripts/foliage.gd")
const Vehicles := preload("res://scripts/vehicles.gd")
const SNOW := Color("#d9e2ec")
const SLAB := Rect2(-500.0, -340.0, 1000.0, 640.0)   # x, z of the snow ground slab
const PER_FRAME := 40                    # colliders created per frame
const EVERY := 0.3

var cell_m := 80.0
var cells := {}                          # "cx_cz" -> counts (from index.json)
var live := {}                           # "cx_cz" -> Node3D
var load_r := 110.0 if Graphics.is_low() else 170.0
var free_r := load_r + 50.0
var _meshes: Array = []
var _mat: StandardMaterial3D
var _jobs: Array = []                    # [StaticBody3D, PackedFloat32Array, next collider, count]
var _wait := 0.0

func busy() -> bool:
	return true                          # streamer never frees this chunk, it streams its own cells

func _ready() -> void:
	var idx: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "index.json"))
	cell_m = float(idx["cell_m"])
	cells = idx["cells"]
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = true
	_mat.roughness = 0.9
	_meshes = [_box(), _wedge(), _cylinder(), _ball()]
	_ground()
	# 21.3: two cars and three bicycles at the entrance, facing north into the base (heading PI)
	Vehicles.spawn(get_parent(), self, [
		[0, Vector3(-12.0, 0.6, 246.0), PI, 0], [0, Vector3(-5.0, 0.6, 246.0), PI, 0],
		[1, Vector3(5.0, 0.4, 246.0), PI, 0], [1, Vector3(8.0, 0.4, 246.0), PI, 1], [1, Vector3(11.0, 0.4, 246.0), PI, 3]])

func _ground() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(SLAB.size.x, 1.0, SLAB.size.y)
	shape.shape = box
	var c := SLAB.get_center()
	body.position = Vector3(c.x, -0.5, c.y)
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box.size
	mesh.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = SNOW
	m.roughness = 1.0
	mesh.material_override = m
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh)
	add_child(body)

func _process(_delta: float) -> void:
	_run_jobs()
	_wait -= _delta
	if _wait > 0.0:
		return
	_wait = EVERY
	var player = get_parent().get("player") if get_parent() else null
	if player == null:
		return
	var p: Vector3 = to_local(player.global_position)
	var build := ""
	var best := 1.0e9
	for key: String in cells:
		var d := _distance(key, p)
		if live.has(key):
			if d > free_r:
				live[key].queue_free()
				live.erase(key)
				_jobs = _jobs.filter(func(j): return is_instance_valid(j[0]) and j[0].get_parent() != null)
		elif d < load_r and d < best:
			best = d
			build = key
	if build != "":
		_build_cell(build)   # one cell per check, nearest first

func _distance(key: String, p: Vector3) -> float:
	var parts := key.split("_")
	var x0 := float(parts[0]) * cell_m
	var z0 := float(parts[1]) * cell_m
	var dx := maxf(maxf(x0 - p.x, p.x - (x0 + cell_m)), 0.0)
	var dz := maxf(maxf(z0 - p.z, p.z - (z0 + cell_m)), 0.0)
	return sqrt(dx * dx + dz * dz)

func _build_cell(key: String) -> void:
	var bytes := FileAccess.get_file_as_bytes(DIR + "cell_%s.bin" % key)
	if bytes.size() < 32:
		return
	var counts: Array = []
	for i in 6:
		counts.append(bytes.decode_u32(4 + i * 4))
	var f := bytes.slice(32).to_float32_array()
	var cell := Node3D.new()
	cell.name = "cell_" + key
	add_child(cell)
	live[key] = cell
	var off := 0
	for k in 4:
		var n: int = counts[k]
		if n > 0:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.instance_count = n
			mm.mesh = _meshes[k]
			mm.buffer = f.slice(off, off + n * 16)
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = _mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cell.add_child(mi)
		off += n * 16
	var ncol: int = counts[4]
	if ncol > 0:
		var body := StaticBody3D.new()
		cell.add_child(body)
		_jobs.append([body, f.slice(off, off + ncol * 16), 0, ncol])
	off += ncol * 16
	var ntree: int = counts[5]
	if ntree > 0:
		var trees := []
		for i in ntree:
			var o := off + i * 4
			trees.append([Vector3(f[o], f[o + 1], f[o + 2]), maxf(f[o + 3], 3.0), "green", float(i) * 2.4, 1])   # shape 1 = the lighter tree (1.9k tris)
		var parts := key.split("_")
		var origin := Vector3((float(parts[0]) + 0.5) * cell_m, 0.0, (float(parts[1]) + 0.5) * cell_m)
		Foliage.add_forest(cell, origin, trees, 80.0 if Graphics.is_low() else 130.0)

# colliders: kind, 3x4 rotation + origin (row major), size
func _run_jobs() -> void:
	var left := PER_FRAME
	while left > 0 and not _jobs.is_empty():
		var job: Array = _jobs[0]
		var body = job[0]   # untyped: the cell may already be freed
		if not is_instance_valid(body) or not body.is_inside_tree():
			_jobs.pop_front()
			continue
		var a: PackedFloat32Array = job[1]
		var i: int = job[2]
		var o := i * 16
		var basis := Basis(Vector3(a[o + 1], a[o + 5], a[o + 9]), Vector3(a[o + 2], a[o + 6], a[o + 10]), Vector3(a[o + 3], a[o + 7], a[o + 11]))
		var origin := Vector3(a[o + 4], a[o + 8], a[o + 12])
		var size := Vector3(a[o + 13], a[o + 14], a[o + 15])
		var cs := CollisionShape3D.new()
		match int(a[o]):
			1:
				var cv := ConvexPolygonShape3D.new()
				var pts := PackedVector3Array()
				for q in [Vector3(-.5, -.5, -.5), Vector3(.5, -.5, -.5), Vector3(-.5, -.5, .5), Vector3(.5, -.5, .5), Vector3(-.5, .5, .5), Vector3(.5, .5, .5)]:
					pts.append(q * size)
				cv.points = pts
				cs.shape = cv
				cs.transform = Transform3D(basis, origin)
			2:
				var cy := CylinderShape3D.new()
				cy.radius = minf(size.y, size.z) * 0.5
				cy.height = size.x
				cs.shape = cy
				cs.transform = Transform3D(Basis(basis.z, basis.x, basis.y), origin)   # cylinder axis Y = part X
			3:
				var sp := SphereShape3D.new()
				sp.radius = maxf(size.x, maxf(size.y, size.z)) * 0.5
				cs.shape = sp
				cs.transform = Transform3D(basis, origin)
			_:
				var bx := BoxShape3D.new()
				bx.size = size
				cs.shape = bx
				cs.transform = Transform3D(basis, origin)
		body.add_child(cs)
		i += 1
		left -= 1
		if i >= int(job[3]):
			_jobs.pop_front()
		else:
			job[2] = i

# ---- unit meshes (instance transform = rotation * size)
static func _box() -> Mesh:
	var m := BoxMesh.new()
	m.size = Vector3.ONE
	return m

static func _cylinder() -> Mesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.5
	m.bottom_radius = 0.5
	m.height = 1.0
	m.radial_segments = 12
	m.rings = 1
	return m

static func _ball() -> Mesh:
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 10
	m.rings = 5
	return m

# Roblox wedge: vertical wall at +Z, the slope falls to -Z, triangles left and right.
static func _wedge() -> Mesh:
	var A := Vector3(-.5, -.5, -.5)
	var B := Vector3(.5, -.5, -.5)
	var C := Vector3(-.5, -.5, .5)
	var D := Vector3(.5, -.5, .5)
	var E := Vector3(-.5, .5, .5)
	var F := Vector3(.5, .5, .5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in [[[A, B, D, C], Vector3.DOWN], [[C, D, F, E], Vector3.BACK], [[A, B, F, E], Vector3(0, 1, -1).normalized()], [[A, C, E], Vector3.LEFT], [[B, F, D], Vector3.RIGHT]]:
		var v: Array = face[0]
		var n: Vector3 = face[1]
		for t in range(1, v.size() - 1):
			var tri := [v[0], v[t], v[t + 1]]
			if (tri[1] - tri[0]).cross(tri[2] - tri[0]).dot(n) > 0.0:   # Godot front faces are clockwise
				tri = [tri[0], tri[2], tri[1]]
			for q in tri:
				st.set_normal(n)
				st.add_vertex(q)
	return st.commit()
