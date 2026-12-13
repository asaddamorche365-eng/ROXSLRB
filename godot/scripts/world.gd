extends Node3D
# Step 5.1 - a plain test ground with a few blocks. The Meadow map replaces it in 6.2.

const Player := preload("res://scripts/player.gd")
const FollowCamera := preload("res://scripts/follow_camera.gd")
const TouchControls := preload("res://ui/touch_controls.gd")
const EmoteMenu := preload("res://ui/emote_menu.gd")
const Graphics := preload("res://scripts/graphics.gd")
const SIZE := 60.0

var spawn := Vector3.ZERO   # maps set this in _build_map()
var player: CharacterBody3D
var camera: Camera3D
var controls: Control
var fps: Label

func _ready() -> void:
	Graphics.apply(get_viewport())
	_build_sky()
	_build_map()

	player = Player.new()
	add_child(player)
	player.position = spawn
	camera = FollowCamera.new()
	camera.target = player
	camera.fov = 60.0
	add_child(camera)
	camera.snap()
	camera.make_current()
	player.character.rotation.y = PI

	var ui := CanvasLayer.new()
	add_child(ui)
	controls = TouchControls.new()
	ui.add_child(controls)
	controls.camera_drag.connect(camera.turn)
	var emotes := EmoteMenu.new()
	ui.add_child(emotes)
	emotes.picked.connect(player.character.start_emote)
	emotes.stopped.connect(player.character.stop_emote)
	var back := Button.new()
	back.text = "Exit"
	back.focus_mode = Control.FOCUS_NONE
	back.position = Vector2(24, 24)
	back.custom_minimum_size = Vector2(140, 68)
	back.add_theme_font_size_override("font_size", 28)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/lobby.tscn"))
	ui.add_child(back)
	fps = Label.new()
	fps.position = Vector2(184, 42)
	fps.add_theme_font_size_override("font_size", 22)
	ui.add_child(fps)

func _process(_delta: float) -> void:
	fps.text = "%d FPS%s" % [Engine.get_frames_per_second(), " (low)" if Graphics.is_low() else ""]

func _physics_process(_delta: float) -> void:
	player.move = controls.move
	player.jump_held = controls.jump
	player.camera_yaw = camera.yaw
	if player.position.y < -10.0:
		player.position = spawn
		player.velocity = Vector3.ZERO

# Override in a map scene (solo.gd builds the Meadow). Default = the flat test ground from 5.1.
func _build_map() -> void:
	_block(Vector3(SIZE, 1, SIZE), Vector3(0, -0.5, 0), Color("#6fbf5a"))
	for side in [-1, 1]:   # invisible walls
		_block(Vector3(1, 8, SIZE), Vector3(side * (SIZE / 2 + 0.5), 4, 0), Color.TRANSPARENT)
		_block(Vector3(SIZE, 8, 1), Vector3(0, 4, side * (SIZE / 2 + 0.5)), Color.TRANSPARENT)
	# x, z, width, height
	for b in [[-4, -6, 2, 0.5], [-1.5, -9, 2, 1.0], [1.5, -11, 2, 1.5], [6, -4, 1, 3.0], [-8, 3, 3, 1.0], [7, 8, 2, 2.0]]:
		_block(Vector3(b[2], b[3], b[2]), Vector3(b[0], b[3] / 2.0, b[1]), Color("#c9a26b"))

func _build_sky() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#3fa9f5")
	sky_mat.sky_horizon_color = Color("#cdeeff")
	sky_mat.ground_horizon_color = Color("#cdeeff")
	sky_mat.ground_bottom_color = Color("#8fc97c")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.5
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	add_child(sun)

func _block(size: Vector3, at: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	if color.a > 0.0:
		var mesh := BoxMesh.new()
		mesh.size = size
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.material_override = mat
		body.add_child(instance)
	add_child(body)
