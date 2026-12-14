extends RefCounted
# Low-poly prop builder: every shape goes into ONE vertex-coloured mesh (one draw call) and one body.
var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var idx := PackedInt32Array()
var body := StaticBody3D.new()

func _add(mesh: PrimitiveMesh, xf: Transform3D, color: Color) -> void:
	var a := mesh.get_mesh_arrays()
	var base := v.size()
	for p in a[Mesh.ARRAY_VERTEX]:
		v.append(xf * p)
		c.append(color)
	for p in a[Mesh.ARRAY_NORMAL]:
		n.append((xf.basis * p).normalized())
	for i in a[Mesh.ARRAY_INDEX]:
		idx.append(base + i)

func _solid(shape: Shape3D, xf: Transform3D) -> void:
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = xf
	body.add_child(col)

# at = centre
func box(at: Vector3, size: Vector3, color: String, solid := false, yaw := 0.0) -> void:
	var m := BoxMesh.new()
	m.size = size
	var xf := Transform3D(Basis(Vector3.UP, yaw), at)
	_add(m, xf, Color(color))
	if solid:
		var s := BoxShape3D.new()
		s.size = size
		_solid(s, xf)

# at = bottom centre; top = 0 makes a cone
func cyl(at: Vector3, r: float, h: float, color: String, solid := false, top := -1.0, sides := 8) -> void:
	var m := CylinderMesh.new()
	m.bottom_radius = r
	m.top_radius = r if top < 0.0 else top
	m.height = h
	m.radial_segments = sides
	m.rings = 1
	var xf := Transform3D(Basis.IDENTITY, at + Vector3(0, h / 2.0, 0))
	_add(m, xf, Color(color))
	if solid:
		var s := CylinderShape3D.new()
		s.radius = r
		s.height = h
		_solid(s, xf)

func ball(at: Vector3, r: float, color: String) -> void:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 1.7
	m.radial_segments = 8
	m.rings = 4
	_add(m, Transform3D(Basis.IDENTITY, at), Color(color))

# gable roof, at = bottom centre
func roof(at: Vector3, size: Vector3, color: String) -> void:
	var m := PrismMesh.new()
	m.size = size
	_add(m, Transform3D(Basis.IDENTITY, at + Vector3(0, size.y / 2.0, 0)), Color(color))

func tree(at: Vector3, s: float, leaf: String) -> void:
	cyl(at, 0.3 * s, 2.2 * s, "#6b4a2b", true)
	ball(at + Vector3(0, 3.0 * s, 0), 1.6 * s, leaf)
	ball(at + Vector3(0.8 * s, 2.4 * s, 0.3 * s), 1.0 * s, leaf)

func pine(at: Vector3, s: float) -> void:
	cyl(at, 0.25 * s, 1.0 * s, "#5b3d23", true)
	cyl(at + Vector3(0, 0.9 * s, 0), 1.5 * s, 2.2 * s, "#1f5c38", false, 0.0)
	cyl(at + Vector3(0, 2.0 * s, 0), 1.1 * s, 2.0 * s, "#2a7047", false, 0.0)

func bench(at: Vector3, yaw := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	box(at + Vector3(0, 0.45, 0), Vector3(2.2, 0.15, 0.6), "#a16207", true, yaw)
	box(at + b * Vector3(0, 0.85, -0.28), Vector3(2.2, 0.55, 0.1), "#a16207", false, yaw)
	for x in [-0.9, 0.9]:
		box(at + b * Vector3(x, 0.2, 0), Vector3(0.12, 0.4, 0.5), "#374151", false, yaw)

func lamp(at: Vector3) -> void:
	cyl(at, 0.09, 3.4, "#374151", true)
	ball(at + Vector3(0, 3.55, 0), 0.28, "#fef3c7")

static func material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	return m

func commit(parent: Node3D) -> MeshInstance3D:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material()
	parent.add_child(mi)
	if body.get_child_count() > 0:
		parent.add_child(body)
	else:
		body.free()
	return mi
