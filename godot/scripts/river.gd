extends RefCounted
# The wide river across the whole map: shape, bridge areas and meshes (used by landscape, roads, grass).
const HALF_WATER := 13.0
const MAX_BANK := 3.0
const BRIDGES := [-90.0, -8.9, 100.0]
const BRIDGE_HALF := 16.0
const BRIDGE_WIDTH := 6.0
# river centre (z) at each bridge: the decks and road ends are laid out round these
const AT_BRIDGE := [-106.6, -103.4, -101.5]

# Nearly straight between the bridges (roads and lawns are close), winding freely outside them.
static func center(x: float) -> float:
	if x < BRIDGES[0]:
		return AT_BRIDGE[0] + 12.0 * sin((BRIDGES[0] - x) / 45.0)
	if x > BRIDGES[2]:
		return AT_BRIDGE[2] + 12.0 * sin((x - BRIDGES[2]) / 45.0)
	var i := 0 if x < BRIDGES[1] else 1
	var t: float = (x - BRIDGES[i]) / (BRIDGES[i + 1] - BRIDGES[i])
	var bend := 0.0 if i == 0 else 2.0 * pow(sin(t * PI), 2.0)
	return lerpf(AT_BRIDGE[i], AT_BRIDGE[i + 1], smoothstep(0.0, 1.0, t)) + bend

static func on_water(p: Vector2, margin := 0.0) -> bool:
	return absf(p.y - center(p.x)) < HALF_WATER + margin

static func on_bridge(p: Vector2, margin := 0.0) -> bool:
	for i in BRIDGES.size():
		if absf(p.x - BRIDGES[i]) < BRIDGE_WIDTH * 0.5 + margin and absf(p.y - AT_BRIDGE[i]) < BRIDGE_HALF + margin:
			return true
	return false

# sand bank, water and the lighter middle, as flat strips from x = left to right
static func build(parent: Node3D, left: float, right: float) -> void:
	for layer in [[HALF_WATER + MAX_BANK, -0.022, "#d9c58b"], [HALF_WATER, -0.008, "#3d9bd9"], [4.0, -0.004, "#6fc0ee"]]:
		var w: float = layer[0]
		var y: float = layer[1]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var x := left
		while x < right:
			var x2 := minf(x + 4.0, right)
			var a := Vector3(x, y, center(x) - w)
			var b := Vector3(x2, y, center(x2) - w)
			var c := Vector3(x2, y, center(x2) + w)
			var d := Vector3(x, y, center(x) + w)
			for p: Vector3 in [a, b, c, a, c, d]:
				st.set_normal(Vector3.UP)
				st.add_vertex(p)
			x = x2
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(str(layer[2]))
		mat.roughness = 0.25 if y > -0.02 else 1.0
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		parent.add_child(mi)

static func draw_map(canvas: CanvasItem, world_rect: Rect2, screen_rect: Rect2) -> void:
	var k := screen_rect.size / world_rect.size
	var points := PackedVector2Array()
	var x := world_rect.position.x
	while x <= world_rect.end.x:
		var z := center(x)
		if z >= world_rect.position.y and z <= world_rect.end.y:
			points.append(screen_rect.position + (Vector2(x, z) - world_rect.position) * k)
		x += 8.0
	if points.size() > 1:
		canvas.draw_polyline(points, Color("#3d9bd9"), maxf(2.0, HALF_WATER * 2.0 * k.y))
