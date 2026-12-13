extends Node3D
# 11.3 - cobble paths over the shared ground that join the maps (meadow -> villa, meadow -> skate plaza).
# World coordinates. on_road() keeps grass and lawn trees off the paths.

const WIDTH := 3.6
const PATHS := [
	[Vector2(-4.5, -4.5), Vector2(-20.0, -14.0), Vector2(-43.5, -20.0), Vector2(-43.5, -30.0)],
	[Vector2(0.0, -6.5), Vector2(-3.0, -40.0), Vector2(-7.0, -90.0), Vector2(-10.6, -112.0), Vector2(-10.6, -128.0)],
]

static func on_road(p: Vector2, margin := 0.3) -> bool:
	for path in PATHS:
		for i in path.size() - 1:
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, path[i], path[i + 1])) < WIDTH / 2.0 + margin:
				return true
	return false

func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#a89c86")
	mat.roughness = 1.0
	for path in PATHS:
		for i in path.size():
			_disc(path[i], mat)   # round joints and ends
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
