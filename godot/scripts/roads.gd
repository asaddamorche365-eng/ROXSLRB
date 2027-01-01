extends Node3D
# 11.3 - cobble paths over the shared ground that join the maps (meadow -> villa, meadow -> skate plaza).
# 13.2: skate plaza -> Boom Park goes round the west side of the plaza and ends on a ramp up to the park
# floor (the park's south edge is 1.1 m high).
# World coordinates. on_road() keeps grass and lawn trees off the paths.

const River := preload("res://scripts/river.gd")
const WIDTH := 6.0   # 21.3: wide enough for a car (was 3.6); lamps and grass keep clear of it by this constant
const PATHS := [
	[Vector2(-10.0, -10.0), Vector2(-20.0, -14.0), Vector2(-43.5, -20.0), Vector2(-43.5, -30.0)],
	# Middle bridge: straight approaches meet the ends of the wooden deck.
	[Vector2(0.0, -13.5), Vector2(-3.0, -40.0), Vector2(-8.9, -77.0), Vector2(-8.9, -87.4)],
	[Vector2(-8.9, -119.4), Vector2(-10.6, -128.0)],
	[Vector2(-10.6, -128.0), Vector2(-26.0, -134.0), Vector2(-26.0, -156.0), Vector2(-19.0, -164.0), Vector2(-19.0, RAMP_FOOT)],
	# Step 14: boulevard, two avenues, two cross streets
	[Vector2(-172.0, 48.0), Vector2(172.0, 48.0)],
	# West bridge, centre z = -106.6.
	[Vector2(-90.0, 48.0), Vector2(-90.0, -90.6)],
	[Vector2(-90.0, -122.6), Vector2(-90.0, -300.0)],
	# East bridge, centre z = -101.5.
	[Vector2(100.0, 48.0), Vector2(100.0, -85.5)],
	[Vector2(100.0, -117.5), Vector2(100.0, -285.0)],
	# Follow the north bank without placing cobbles in the river.
	[Vector2(-90.0, -123.5), Vector2(-42.0, -123.5), Vector2(-14.0, -120.0), Vector2(100.0, -120.0)],
	[Vector2(-90.0, -180.0), Vector2(100.0, -180.0)],
	# Step 19.4: the long road north from Boom Park to the Snow Base (ground: solo.gd CORRIDOR)
	[Vector2(-90.0, -300.0), Vector2(-90.0, -815.0), Vector2(-250.0, -836.0)],
	# ways into the zones
	[Vector2(6.0, 11.0), Vector2(0.0, 26.0), Vector2(0.0, 104.0)],
	[Vector2(62.0, 48.0), Vector2(62.0, 27.0)],
	[Vector2(100.0, -57.0), Vector2(75.0, -57.0)],
	[Vector2(100.0, -30.0), Vector2(122.0, -30.0)],
	[Vector2(100.0, -150.0), Vector2(116.0, -150.0)],
	[Vector2(100.0, -255.0), Vector2(132.0, -255.0)],
	[Vector2(45.0, -180.0), Vector2(45.0, -164.0)],
]
# Step 20.1: roads that carry on past the last zone to the edge of the far ground (no lamps)
const FAR_PATHS := [
	[Vector2(172.0, 48.0), Vector2(2450.0, 48.0)],
	[Vector2(-172.0, 48.0), Vector2(-2450.0, 48.0)],
	[Vector2(-250.0, -1440.0), Vector2(-250.0, -2950.0)],
	[Vector2(100.0, -285.0), Vector2(100.0, -2950.0)],
]
const RAMP_FOOT := -179.0
const RAMP_TOP := -186.8      # just over the park edge
const RAMP_HEIGHT := 1.1

static func on_road(p: Vector2, margin := 0.3) -> bool:
	# A bridge remains part of the traversable road network for gameplay,
	# grass exclusion and existing callers, but has no cobbles underneath.
	if River.on_bridge(p, margin):
		return true
	for path in PATHS + FAR_PATHS:
		for i in path.size() - 1:
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, path[i], path[i + 1])) < WIDTH / 2.0 + margin:
				return true
	return false

func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#a89c86")
	mat.roughness = 1.0
	for path in PATHS + FAR_PATHS:
		for i in path.size():
			# Flat ends at bridges; round caps elsewhere. A round cap at a
			# bridge entrance would extend underneath its wooden deck.
			var joint: Vector2 = path[i]
			if not River.on_bridge(joint, 0.05):
				_disc(joint, mat)
			if i + 1 < path.size():
				var a: Vector2 = path[i]
				var b: Vector2 = path[i + 1]
				var box := BoxMesh.new()
				box.size = Vector3(WIDTH, 0.04, a.distance_to(b))
				var mi := MeshInstance3D.new()
				mi.mesh = box
				mi.material_override = mat
				mi.position = Vector3((a.x + b.x) / 2.0, 0.01, (a.y + b.y) / 2.0)
				mi.rotation.y = atan2(b.x - a.x, b.y - a.y)
				add_child(mi)
	_park_ramp(mat)

# 13.2 - solid slope (and a short landing) from the road up to the Boom Park floor
func _park_ramp(mat: Material) -> void:
	var run := RAMP_FOOT - RAMP_TOP
	var slope := atan2(RAMP_HEIGHT, run)
	_slab(Vector3(WIDTH, 0.3, Vector2(run, RAMP_HEIGHT).length()), Vector3(-19.0, RAMP_HEIGHT / 2.0 - 0.15 / cos(slope), (RAMP_FOOT + RAMP_TOP) / 2.0), slope, mat)
	_slab(Vector3(WIDTH, 0.3, 1.2), Vector3(-19.0, RAMP_HEIGHT - 0.15, RAMP_TOP - 0.6), 0.0, mat)

func _slab(size: Vector3, at: Vector3, tilt: float, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.rotation.x = tilt
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	var box := BoxMesh.new()
	box.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.material_override = mat
	body.add_child(mi)
	add_child(body)

func _disc(at: Vector2, mat: Material) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = WIDTH / 2.0
	disc.bottom_radius = WIDTH / 2.0
	disc.height = 0.042
	disc.radial_segments = 20
	disc.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = disc
	mi.material_override = mat
	mi.position = Vector3(at.x, 0.01, at.y)
	add_child(mi)
