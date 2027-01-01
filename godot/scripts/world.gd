extends Node3D
# Step 5.1 - a plain test ground with a few blocks. The Meadow map replaces it in 6.2.

const Player := preload("res://scripts/player.gd")
const FollowCamera := preload("res://scripts/follow_camera.gd")
const TouchControls := preload("res://ui/touch_controls.gd")
const HudFrame := preload("res://ui/hud_frame.gd")
const EmoteMenu := preload("res://ui/emote_menu.gd")
const Graphics := preload("res://scripts/graphics.gd")
const MapMenu := preload("res://ui/map_menu.gd")
const SkyCycle := preload("res://scripts/sky_cycle.gd")
const NetSync := preload("res://scripts/net_sync.gd")
const Social := preload("res://scripts/social.gd")
const Pan := preload("res://scripts/pan.gd")
const Wind := preload("res://scripts/wind.gd")
const Car := preload("res://scripts/car.gd")
const Bike := preload("res://scripts/bike.gd")
const Vehicles := preload("res://scripts/vehicles.gd")
const TestBot := preload("res://scripts/test_bot.gd")
const Sitting := preload("res://scripts/sitting.gd")
const SIZE := 60.0

var sky_cycle: Node3D
var spawn := Vector3.ZERO   # maps set this in _build_map()
var ground_color := Color("#8fc97c")   # sky colour below the horizon (Sky Castle uses pale blue)
var player: CharacterBody3D
var camera: Camera3D
var controls: Control
var fps: Label
var players_label: Label   # 8.3: players in the live map
var bubble: Label3D
var map_menu: Control
var fly_button: Button
var pan_node_ref: Node
var car: CharacterBody3D
var ui_layer: CanvasLayer
var hud_frame: Control
var _action_grid: GridContainer
var bike: CharacterBody3D
var _fly_styled := false
var test_bot: Node   # 17.1
var net_sync: Node
var dragon_node: Node        # the dragon of the loaded Sky Castle (dragon.gd registers itself)
var dragon_net := {}         # online: {rider, pose, seq, at, id, applied} from the last state with "dg"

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
	net_sync = NetSync.new()   # 8.2: sends my state / shows other players while Live is connected
	net_sync.player = player
	add_child(net_sync)
	var sitting := Sitting.new()   # 9.5: seats and laps
	sitting.name = "Sitting"
	sitting.player = player
	sitting.net_sync = net_sync
	add_child(sitting)
	net_sync.sitting = sitting
	var social := Social.new()   # 9.4: kiss / shy / kick with the nearest player
	social.player = player
	social.net_sync = net_sync
	social.sitting = sitting
	add_child(social)
	var pan := Pan.new()   # car/pan 1.1: frying pan in my hand
	pan.player = player
	pan.net_sync = net_sync
	pan.social = social
	social.pan = pan
	add_child(pan)
	pan_node_ref = pan
	var wind := Wind.new()   # soft wind gusts over grass, not always
	wind.player = player
	add_child(wind)
	Live.chat_received.connect(_on_live_chat)   # 9.4

	var ui := CanvasLayer.new()
	ui_layer = ui   # 21.3: vehicles.gd needs it for the Ride buttons
	add_child(ui)
	controls = TouchControls.new()
	ui.add_child(controls)
	controls.camera_drag.connect(camera.turn)
	hud_frame = HudFrame.new()
	ui.add_child(hud_frame)
	_build_action_grid()
	var emotes := EmoteMenu.new()
	hud_frame.add_child(emotes)
	emotes.picked.connect(player.character.start_emote)
	emotes.stopped.connect(player.character.stop_emote)
	# 16.1 - FLY button (left of Emote) and F key
	fly_button = Button.new()
	fly_button.text = "Fly"
	fly_button.focus_mode = Control.FOCUS_NONE
	_style_fly(false)
	fly_button.pressed.connect(_toggle_fly)
	hud_frame.add_child(fly_button)
	HudFrame.place_top_action(fly_button, 1)
	if pan_node_ref:
		pan_node_ref.make_button(hud_frame)
		_register_action(pan_node_ref.hit_button)
	# car.gd, bike.gd and vehicles.gd create their own buttons on ui_layer.
	# Collect those buttons without changing their gameplay scripts.
	ui.child_entered_tree.connect(_on_ui_child_entered)
	car = Car.new()   # car/pan 2.x: one drivable car near the spawn
	car.player = player
	car.camera = camera
	car.position = spawn + Vector3(5.5, 1.0, -4.0)
	add_child(car)
	car.make_button(ui)
	bike = Bike.new()   # 21.1: a bicycle next to the car
	bike.player = player
	bike.camera = camera
	bike.position = spawn + Vector3(8.0, 0.5, -2.5)
	bike.rotation.y = 0.6
	bike.heading = 0.6
	add_child(bike)
	bike.make_button(ui)
	Vehicles.spawn(self, self, [   # 21.3: three more bicycles in other colours
		[1, spawn + Vector3(9.5, 0.5, -4.2), 0.6, 1], [1, spawn + Vector3(11.0, 0.5, -5.9), 0.6, 2], [1, spawn + Vector3(12.5, 0.5, -7.6), 0.6, 3]])
	controls.fly_key.connect(_toggle_fly)
	map_menu = MapMenu.new()
	hud_frame.add_child(map_menu)
	if not Live.is_active():   # 17.1 Solo Play: a fake second player to test kiss / chat / fly
		map_menu.add_test_buttons()
		map_menu.test_bot_toggled.connect(_on_test_bot)
		map_menu.test_bot_ask.connect(func():
			if test_bot and is_instance_valid(test_bot):
				test_bot.ask_me())
	map_menu.exit_requested.connect(func(): Loader.go("res://scenes/lobby.tscn"))
	map_menu.paused_changed.connect(func(open: bool):
		if open:
			controls.reset())   # a finger lifted during the pause would leave the stick stuck
	map_menu.chat_sent.connect(func(text: String):
		var user: Dictionary = Save.get_value("user", {})
		var who := str(user.get("username", "me"))
		map_menu.add_line(who, text)
		_bubble(text)
		Live.send_chat(text))   # 9.4: no-op when not in a live map
	fps = Label.new()
	hud_frame.add_child(fps)
	HudFrame.style_readout(fps, 17)
	fps.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	fps.position = Vector2(16, 82)
	fps.size = Vector2(400, 30)
	players_label = Label.new()
	hud_frame.add_child(players_label)
	HudFrame.style_readout(players_label, 18)
	players_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	players_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	players_label.offset_left = -412
	players_label.offset_right = -16
	players_label.offset_top = 82
	players_label.offset_bottom = 112
	players_label.visible = false

func _build_action_grid() -> void:
	_action_grid = GridContainer.new()
	_action_grid.name = "VehicleAndHitActions"
	_action_grid.columns = 3
	_action_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_grid.add_theme_constant_override("h_separation", 10)
	_action_grid.add_theme_constant_override("v_separation", 10)
	hud_frame.add_child(_action_grid)
	_action_grid.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_action_grid.offset_left = -220
	_action_grid.offset_right = 220
	_action_grid.offset_top = -176
	_action_grid.offset_bottom = -22
	_action_grid.grow_vertical = Control.GROW_DIRECTION_BEGIN

func _on_ui_child_entered(child: Node) -> void:
	var button := child as Button
	if button == null:
		return
	if button.text == "Drive" or button.text == "Ride":
		# Do not reparent a node while its parent is adding it.
		_register_action.call_deferred(button)

func _register_action(button: Button) -> void:
	if not is_instance_valid(button) or not is_instance_valid(_action_grid):
		return
	if button.get_parent() == _action_grid or not button.is_inside_tree():
		return
	button.reparent(_action_grid, false)
	button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	button.custom_minimum_size = Vector2(140, 72)
	button.size_flags_horizontal = Control.SIZE_FILL
	button.size_flags_vertical = Control.SIZE_FILL
	button.add_theme_font_size_override("font_size", 26)
	button.clip_text = true

# 17.1 - Menu > Test character
func _on_test_bot(on: bool) -> void:
	if on:
		test_bot = TestBot.new()
		test_bot.player = player
		test_bot.sitting = get_node("Sitting")
		add_child(test_bot)
	elif test_bot and is_instance_valid(test_bot):
		test_bot.queue_free()
		test_bot = null

# 16.1 - fly on / off
func _toggle_fly() -> void:
	if get_tree().paused:
		return
	player.toggle_fly()

func _style_fly(on: bool) -> void:
	fly_button.text = "Land" if on else "Fly"
	var c := Color("#e8930c") if on else Color("#2b6f9e")
	for st in ["normal", "hover"]:
		fly_button.add_theme_stylebox_override(st, _fly_box(c))
	fly_button.add_theme_stylebox_override("pressed", _fly_box(c.darkened(0.25)))

func _fly_box(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(18)
	s.set_content_margin_all(8)
	return s

# 9.4 - a chat line from another player: log + speech bubble over their head
func _on_live_chat(id: String, who: String, text: String) -> void:
	if id == Live.my_id:
		return
	map_menu.add_line(who, text)
	net_sync.say(id, text)

var _stats_at := 0.0
var _stats := ""

func _process(_delta: float) -> void:
	# 10.1: FPS + draw calls / triangles / texture memory (twice a second) so a phone screenshot shows what costs
	var now := Time.get_ticks_msec() / 1000.0
	if now - _stats_at > 0.5:
		_stats_at = now
		var rs := RenderingServer
		_stats = "%d dc  %dk tris  %d MB tex" % [rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, rs.get_rendering_info(rs.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576]
	fps.text = "%d FPS%s  %s" % [Engine.get_frames_per_second(), " (low)" if Graphics.is_low() else "", _stats]
	players_label.visible = Live.connected
	if Live.connected:
		players_label.text = "Players %d/%d" % [Live.players.size() + 1, Live.max_players]

func _physics_process(_delta: float) -> void:
	player.move = controls.move
	player.jump_held = controls.jump
	player.down_held = controls.down
	controls.flying = player.flying or player.on_dragon   # UP / DOWN buttons
	if _fly_styled != player.flying:   # also when the player lands / is stopped by a seat, board, act
		_fly_styled = player.flying
		_style_fly(player.flying)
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
	sky_mat.ground_bottom_color = ground_color
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.5
	env.fog_enabled = true          # 20.1: thin haze that melts the far end of the ground into the sky
	env.fog_density = 0.0004
	env.fog_sky_affect = 0.0
	env.fog_light_color = Color("#cdeeff")   # sky_cycle keeps it equal to the horizon colour
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	add_child(sun)
	sky_cycle = SkyCycle.new()   # day / night, clouds, cloud + sun shadows (drives the sky, sun and ambient light)
	add_child(sky_cycle)
	sky_cycle.setup(world_env, sky_mat, sun, ground_color, null)

func _block(size: Vector3, at: Vector3, color: Color, material: Material = null) -> void:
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
		instance.material_override = material if material else mat
		body.add_child(instance)
	add_child(body)

# Speech bubble over the player's head for a few seconds.
func _bubble(text: String) -> void:
	if bubble == null:
		bubble = Label3D.new()
		bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bubble.no_depth_test = true
		bubble.fixed_size = false
		bubble.pixel_size = 0.004
		bubble.font_size = 44
		bubble.outline_size = 14
		bubble.width = 700
		bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bubble.position = Vector3(0, 2.35, 0)
		player.add_child(bubble)
	bubble.text = text
	bubble.visible = true
	bubble.set_meta("until", Time.get_ticks_msec() + 6000)
	get_tree().create_timer(6.05).timeout.connect(func():
		if bubble and Time.get_ticks_msec() >= int(bubble.get_meta("until", 0)):
			bubble.visible = false)
