extends Node3D
# Step 1.1 - proof scene: rotating cube + label. Built in code so there is nothing to break.

var cube: MeshInstance3D

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#6cb8f5")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 0.4
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	add_child(sun)

	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.2, 4)
	cam.rotation_degrees = Vector3(-12, 0, 0)
	add_child(cam)

	cube = MeshInstance3D.new()
	cube.mesh = BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#ff6b81")
	cube.material_override = mat
	add_child(cube)

	var layer := CanvasLayer.new()
	var label := Label.new()
	var code := 0
	if Engine.has_singleton("RoxUpdater"):
		code = int(Engine.get_singleton("RoxUpdater").getVersionCode())
	label.text = "ROXSLOB native (Godot %s) build %d" % [Engine.get_version_info().string, code]
	label.position = Vector2(24, 20)
	label.add_theme_font_size_override("font_size", 28)
	layer.add_child(label)
	add_child(layer)
	add_child(preload("res://scripts/updater.gd").new())

func _process(delta: float) -> void:
	cube.rotate_y(delta * 1.2)
	cube.rotate_x(delta * 0.6)
