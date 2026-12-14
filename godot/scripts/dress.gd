extends RefCounted
# Shirt dresses for the Classic character. Textures are Roblox shirt templates (585x559),
# baked by tools/dress/bake.py. look["dress"]: 0 = none (plain outfit colour), 1.. = LIST index + 1.

const LIST := [
	{"name": "Web", "tex": "res://assets/avatar/dress_web.png", "pants": 0x17171a, "gloves": true},
	{"name": "Kitty", "tex": "res://assets/avatar/dress_kitty.png", "pants": 0xf58cab, "gloves": false},
]
const SIZE := Vector2(585, 559)

# Template rects. Faces: f = front, b = back, r / l = the character's right / left side, u = up, d = down.
const TORSO := {"f": Rect2(231, 74, 128, 128), "b": Rect2(427, 74, 128, 128), "r": Rect2(165, 74, 64, 128),
	"l": Rect2(361, 74, 64, 128), "u": Rect2(231, 8, 128, 64), "d": Rect2(231, 204, 128, 64)}
const ARM_R := {"l": Rect2(19, 355, 64, 128), "b": Rect2(85, 355, 64, 128), "r": Rect2(151, 355, 64, 128),
	"f": Rect2(217, 355, 64, 128), "u": Rect2(217, 289, 64, 64), "d": Rect2(217, 485, 64, 64)}
const ARM_L := {"f": Rect2(308, 355, 64, 128), "l": Rect2(374, 355, 64, 128), "b": Rect2(440, 355, 64, 128),
	"r": Rect2(506, 355, 64, 128), "u": Rect2(308, 289, 64, 64), "d": Rect2(308, 485, 64, 64)}

static var _mats := {}

static func info(id: int) -> Dictionary:
	return LIST[id - 1] if id >= 1 and id <= LIST.size() else {}

static func material(d: Dictionary) -> StandardMaterial3D:
	var path: String = d["tex"]
	if not _mats.has(path):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(path)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.texture_repeat = false
		m.roughness = 0.85
		_mats[path] = m
	return _mats[path]

# Box projection: which face a surface pointing along n belongs to (the character faces +Z, its right is -X).
static func face_of(n: Vector3) -> String:
	var a := n.abs()
	if a.y > a.x and a.y > a.z:
		return "u" if n.y > 0.0 else "d"
	if a.x > a.z:
		return "l" if n.x > 0.0 else "r"
	return "f" if n.z > 0.0 else "b"

# Template UV of point p on face "face" of the box "box". 2 px inset hides the template's outline.
static func uv(rects: Dictionary, face: String, p: Vector3, box: AABB) -> Vector2:
	var t := ((p - box.position) / box.size).clamp(Vector3.ZERO, Vector3.ONE)
	var q := Vector2.ZERO
	match face:
		"f": q = Vector2(t.x, 1.0 - t.y)
		"b": q = Vector2(1.0 - t.x, 1.0 - t.y)
		"r": q = Vector2(t.z, 1.0 - t.y)
		"l": q = Vector2(1.0 - t.z, 1.0 - t.y)
		"u": q = Vector2(t.x, t.z)
		"d": q = Vector2(t.x, 1.0 - t.z)
	var r: Rect2 = (rects[face] as Rect2).grow(-2.0)
	return (r.position + q * r.size) / SIZE

# Six textured quads around the torso.
static func torso_mesh(size: Vector3) -> ArrayMesh:
	var box := AABB(-size / 2.0, size)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var up := Vector3.FORWARD if absf(n.y) > 0.5 else Vector3.UP
		var side: Vector3 = up.cross(n)
		var c := [n - side + up, n + side + up, n + side - up, n - side - up]
		for i in [0, 1, 2, 0, 2, 3]:
			var p: Vector3 = (c[i] as Vector3) * size / 2.0
			st.set_normal(n)
			st.set_uv(uv(TORSO, face_of(n), p, box))
			st.add_vertex(p)
	return st.commit()

# A copy of an arm mesh with template UVs. offset = where the segment sits below the shoulder,
# box = the whole straight arm, so the texture runs on across elbow and wrist.
static func wrap_arm(mesh: ArrayMesh, offset: Vector3, box: AABB, right: bool) -> ArrayMesh:
	var a := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var centre := mesh.get_aabb().get_center()
	var rects := ARM_R if right else ARM_L
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, index.size(), 3):
		var p0 := verts[index[i]]
		var p1 := verts[index[i + 1]]
		var p2 := verts[index[i + 2]]
		var n := (p1 - p0).cross(p2 - p0)
		if n.dot((p0 + p1 + p2) / 3.0 - centre) < 0.0:
			n = -n
		var face := face_of(n)
		for k in 3:
			var v := index[i + k]
			st.set_normal(normals[v])
			st.set_uv(uv(rects, face, verts[v] + offset, box))
			st.add_vertex(verts[v])
	return st.commit()
