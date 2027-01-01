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
const RiverWater := preload("res://scripts/river.gd")
const SIZE := 60.0

# The low wooden bridges have no navigable clearance. Keep the launch
# in the long reach between the middle and eastern bridge rails.
const BOAT_NEAR := 3.5
const BOAT_INSET := 1.75
const BOAT_BRIDGE_GAP := 2.15
const BOAT_SEAT := Vector3(0.0, 0.12, -0.24)

var _water_mat: ShaderMaterial
var _water_sky: ProceduralSkyMaterial
var _water_sun: DirectionalLight3D
var _water_clock := 0.0
var _water_light_elapsed := 1.0
var _water_night := 0.0
var _wake_elapsed := 0.0
var _wake_points := PackedVector4Array()
var _wake_ages := PackedFloat32Array()
var _wake_previous: Array[Vector2] = [Vector2.INF, Vector2.INF, Vector2.INF, Vector2.INF]
var _wake_next := 0
var _wake_active := false
const WAKE_INTERVAL := 0.10
const WAKE_LIFETIME := 1.35
var _boat: Node3D
var _boat_button: Button
var _boat_driving := false
var _boat_position := Vector2.ZERO
var _boat_heading := PI * 0.5
var _boat_speed := 0.0
var _boat_left := 0.0
var _boat_right := 0.0
var _boat_grid_left := 0.0
var _boat_shapes: Array[CollisionShape3D] = []
var _boat_camera_distance := 1.0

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
var supercar: CharacterBody3D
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
	supercar = Car.new()
	supercar.name = "Supercar"
	supercar.model_index = Car.MODEL_GT
	supercar.player = player
	supercar.camera = camera
	supercar.position = spawn + Vector3(2.1, 1.0, -4.0)
	add_child(supercar)
	supercar.make_button(ui)
	bike = Bike.new()   # 21.1: a bicycle next to the car
	bike.player = player
	bike.camera = camera
	bike.position = spawn + Vector3(8.0, 0.5, -2.5)
	bike.rotation.y = 0.6
	bike.heading = 0.6
	add_child(bike)
	bike.make_button(ui)
	_setup_river_boat.call_deferred()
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

# Procedural launch, with its bow along local +Z like the car.
# Merge all the coloured hull pieces into one small mesh.
func _boat_box(st: SurfaceTool, at: Vector3, dimensions: Vector3, colour: Color, yaw: float = 0.0) -> void:
	var box := BoxMesh.new()
	box.size = dimensions
	var arrays := box.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var basis := Basis(Vector3.UP, yaw)
	for index: int in indices:
		st.set_color(colour)
		st.set_normal(basis * normals[index])
		st.add_vertex(at + basis * vertices[index])

func _make_boat() -> Node3D:
	var root := Node3D.new()
	root.name = "RiverLaunch"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hull := Color("#175270")
	var trim := Color("#f4e8c8")
	var wood := Color("#b87943")
	var dark := Color("#26394a")
	_boat_box(st, Vector3(0, 0.035, -0.17), Vector3(1.22, 0.25, 2.43), hull)
	_boat_box(st, Vector3(0, 0.075, 1.15), Vector3(0.85, 0.23, 0.57), hull)
	_boat_box(st, Vector3(0, 0.17, -0.23), Vector3(1.10, 0.055, 2.08), wood)
	for side: float in [-1.0, 1.0]:
		_boat_box(st, Vector3(side * 0.61, 0.225, -0.28), Vector3(0.12, 0.39, 2.25), hull)
		_boat_box(st, Vector3(side * 0.61, 0.43, -0.28), Vector3(0.15, 0.065, 2.29), trim)
		_boat_box(st, Vector3(side * 0.34, 0.24, 1.12), Vector3(0.12, 0.39, 0.89), hull, -side * 0.75)
		_boat_box(st, Vector3(side * 0.34, 0.45, 1.12), Vector3(0.15, 0.065, 0.90), trim, -side * 0.75)
	_boat_box(st, Vector3(0, 0.24, -1.37), Vector3(1.25, 0.36, 0.12), hull)
	_boat_box(st, Vector3(0, 0.43, -1.37), Vector3(1.30, 0.065, 0.15), trim)
	_boat_box(st, Vector3(0, 0.40, -0.24), Vector3(1.12, 0.10, 0.36), wood)
	_boat_box(st, Vector3(0, 0.40, 0.77), Vector3(1.06, 0.10, 0.32), wood)
	_boat_box(st, Vector3(0, 0.34, -1.50), Vector3(0.34, 0.44, 0.29), dark)
	_boat_box(st, Vector3(0, 0.58, -1.50), Vector3(0.39, 0.13, 0.34), Color("#d34e38"))
	st.index()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.64
	var visual := MeshInstance3D.new()
	visual.mesh = st.commit()
	visual.material_override = mat
	root.add_child(visual)
	return root

func _setup_river_boat() -> void:
	if not has_meta(RiverWater.WATER_META) or not has_meta("roxs_river_ground"):
		return
	_water_mat = get_meta(RiverWater.WATER_META) as ShaderMaterial
	_wake_points.resize(RiverWater.WAKE_COUNT)
	_wake_ages.resize(RiverWater.WAKE_COUNT)
	_wake_ages.fill(WAKE_LIFETIME)
	var ground: Rect2 = get_meta("roxs_river_ground")
	_boat_grid_left = ground.position.x
	var clearance := RiverWater.BRIDGE_WIDTH * 0.5 + BOAT_BRIDGE_GAP
	_boat_left = maxf(ground.position.x + 2.0, float(RiverWater.BRIDGES[1]) + clearance)
	_boat_right = minf(ground.end.x - 2.0, float(RiverWater.BRIDGES[2]) - clearance)
	_update_water_light()
	if _boat_right - _boat_left < 6.0:
		return
	var launch_x := minf(_boat_left + 2.0, _boat_right - 2.0)
	_boat_position = Vector2(launch_x, RiverWater.center(launch_x) + RiverWater.HALF_WATER - BOAT_INSET)
	_boat = _make_boat()
	add_child(_boat)
	_float_boat()
	_boat_button = Button.new()
	_boat_button.text = "Boat"
	_boat_button.focus_mode = Control.FOCUS_NONE
	_boat_button.visible = false
	_boat_button.pressed.connect(_toggle_boat)
	ui_layer.add_child(_boat_button)
	_register_action(_boat_button)

func _update_water_light() -> void:
	if _water_mat == null or not is_instance_valid(_water_sun) or _water_sky == null:
		return
	_water_mat.set_shader_parameter("sky_top", _water_sky.sky_top_color)
	_water_mat.set_shader_parameter("sky_horizon", _water_sky.sky_horizon_color)
	_water_mat.set_shader_parameter("sun_direction", _water_sun.global_transform.basis.z.normalized())
	_water_mat.set_shader_parameter("sun_tint", _water_sun.light_color)
	var strength := clampf(_water_sun.light_energy, 0.0, 1.0)
	if not _water_sun.is_visible_in_tree():
		strength = 0.0
	_water_mat.set_shader_parameter("daylight", strength)
	# Match the sky cycle's stars and moon, including the twilight fade.
	_water_night = smoothstep(0.02, 0.28, -float(sky_cycle.elevation))
	_water_mat.set_shader_parameter("night_glow", _water_night)

func _sample_wake(slot: int, p: Vector2, wet: bool, radius: float, elapsed: float) -> void:
	var previous := _wake_previous[slot]
	if not wet or not RiverWater.on_water(p) or RiverWater.on_bridge(p, 0.15):
		_wake_previous[slot] = Vector2.INF
		return
	_wake_previous[slot] = p
	if not previous.is_finite():
		return
	var travel := p - previous
	var speed := travel.length() / maxf(elapsed, 0.001)
	# Ignore stationary bodies, tiny physics corrections and teleports.
	if speed < 0.20 or speed > 48.0:
		return
	var power := smoothstep(0.20, 3.5, speed)
	var at := p - travel * 0.35
	_wake_points[_wake_next] = Vector4(at.x, at.y, radius, power)
	_wake_ages[_wake_next] = 0.0
	_wake_next = (_wake_next + 1) % RiverWater.WAKE_COUNT

func _tick_water_wakes(delta: float) -> void:
	if _water_night <= 0.0:
		if _wake_active:
			_water_mat.set_shader_parameter("wake_count", 0)
			_wake_active = false
		_wake_elapsed = 0.0
		_wake_previous.fill(Vector2.INF)
		_wake_ages.fill(WAKE_LIFETIME)
		return
	_wake_elapsed += delta
	if _wake_elapsed < WAKE_INTERVAL:
		return
	var elapsed := _wake_elapsed
	_wake_elapsed = 0.0
	for i in RiverWater.WAKE_COUNT:
		_wake_ages[i] += elapsed

	# Use rest-space boat travel, not the wave-driven bobbing of the hull.
	var boat_wet := is_instance_valid(_boat) and _boat_driving
	var stern := _boat_position
	if boat_wet:
		var direction := Vector2(sin(_boat_heading), cos(_boat_heading))
		stern -= direction * (1.20 if _boat_speed >= 0.0 else -1.20)
	_sample_wake(0, stern, boat_wet and absf(_boat_speed) > 0.20, 2.15, elapsed)

	var feet := player.global_position
	var walking: bool = not _boat_driving and not player.flying and not player.sitting
	walking = walking and player.in_car == null and player.on_bike == null and not player.on_dragon
	walking = walking and feet.y >= -0.65 and feet.y <= RiverWater.WATER_LEVEL + 0.10
	_sample_wake(1, Vector2(feet.x, feet.z), walking, 1.30, elapsed)

	if is_instance_valid(car):
		var chassis := car.global_position
		var car_wet := chassis.y >= -0.8 and chassis.y <= RiverWater.WATER_LEVEL + 0.75
		_sample_wake(2, Vector2(chassis.x, chassis.z), car_wet, 2.35, elapsed)
	else:
		_wake_previous[2] = Vector2.INF

	if is_instance_valid(supercar):
		var gt_chassis := supercar.global_position
		var gt_wet := gt_chassis.y >= -0.8 and gt_chassis.y <= RiverWater.WATER_LEVEL + 0.75
		_sample_wake(3, Vector2(gt_chassis.x, gt_chassis.z), gt_wet, 2.35, elapsed)
	else:
		_wake_previous[3] = Vector2.INF

	# Compact the live samples so the shader never visits expired wakes.
	# Each sample stays in world space, spreading and fading behind turns.
	var live := PackedVector4Array()
	live.resize(RiverWater.WAKE_COUNT)
	var count := 0
	for i in RiverWater.WAKE_COUNT:
		var age := _wake_ages[i] / WAKE_LIFETIME
		if age >= 1.0:
			continue
		var point := _wake_points[i]
		var spread := point.z * (1.0 + age * 0.65)
		var fade := 1.0 - smoothstep(0.0, 1.0, age)
		live[count] = Vector4(point.x, point.y, 1.0 / (spread * spread), point.w * fade)
		count += 1
	if count > 0:
		_water_mat.set_shader_parameter("wake_points", live)
	if count > 0 or _wake_active:
		_water_mat.set_shader_parameter("wake_count", count)
	_wake_active = count > 0

func _can_board() -> bool:
	if not is_instance_valid(_boat) or not is_instance_valid(player):
		return false
	if player.locked or player.sitting or player.flying or player.on_dragon:
		return false
	if player.in_car != null or player.on_bike != null:
		return false
	if player.character.seated or player.character.skating:
		return false
	return player.global_position.distance_to(_boat.global_position) < BOAT_NEAR

func _toggle_boat() -> void:
	if get_tree().paused or not is_instance_valid(_boat):
		return
	if _boat_driving:
		_leave_boat()
	elif _can_board():
		_boat_driving = true
		_boat_speed = 0.0
		player.velocity = Vector3.ZERO
		player.locked = true
		player.set_physics_process(false)
		_boat_shapes.clear()
		for child in player.get_children():
			var shape := child as CollisionShape3D
			if shape != null and not shape.disabled:
				shape.disabled = true
				_boat_shapes.append(shape)
		player.character.stop_emote()
		player.character.ground_offset = 0.0
		player.character.vertical_speed = 0.0
		player.character.set_sit("sit")
		_boat_camera_distance = float(camera.dist_mul)
		camera.target = _boat
		camera.dist_mul = 1.45
		_boat_button.text = "Get out"
		_boat_button.visible = true
		_place_boat_driver(0.0)

func _leave_boat() -> void:
	# Moor at the closest bank before stepping out. This also leaves the
	# launch within boarding distance, even when exiting mid-channel.
	var mid := RiverWater.center(_boat_position.x)
	var side := 1.0 if _boat_position.y >= mid else -1.0
	_boat_position.y = mid + side * (RiverWater.HALF_WATER - BOAT_INSET)
	_boat_heading = PI * 0.5 if sin(_boat_heading) >= 0.0 else -PI * 0.5
	_boat_speed = 0.0
	_float_boat()
	_boat_driving = false
	player.global_position = Vector3(_boat_position.x, 0.18, mid + side * (RiverWater.HALF_WATER + 1.0))
	player.velocity = Vector3.ZERO
	player.character.set_sit("")
	player.character.rotation = Vector3(0.0, 0.0 if side > 0.0 else PI, 0.0)
	player.locked = false
	for shape in _boat_shapes:
		if is_instance_valid(shape):
			shape.disabled = false
	_boat_shapes.clear()
	player.set_physics_process(true)
	camera.target = player
	camera.dist_mul = _boat_camera_distance
	_boat_button.text = "Boat"
	_boat_button.visible = _can_board()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		if _boat_driving or _can_board():
			_toggle_boat()
			get_viewport().set_input_as_handled()

func _float_boat() -> void:
	# Sample the same displaced mesh triangles at the keel, bow, stern
	# and both gunwales. The two chords give pitch and roll over the hull
	# footprint without the jitter of a single triangle's face normal.
	var along := Vector2(sin(_boat_heading), cos(_boat_heading))
	var across := Vector2(along.y, -along.x)
	var keel := RiverWater.surface_point(_boat_position, _water_clock, _boat_grid_left)
	var bow := RiverWater.surface_point(_boat_position + along * 1.05, _water_clock, _boat_grid_left)
	var stern := RiverWater.surface_point(_boat_position - along * 1.05, _water_clock, _boat_grid_left)
	var port := RiverWater.surface_point(_boat_position + across * 0.52, _water_clock, _boat_grid_left)
	var starboard := RiverWater.surface_point(_boat_position - across * 0.52, _water_clock, _boat_grid_left)
	var forward := (bow - stern).normalized()
	var up := forward.cross(port - starboard).normalized()
	var lateral := up.cross(forward).normalized()
	_boat.global_transform = Transform3D(Basis(lateral, up, forward), keel)

func _place_boat_driver(delta: float) -> void:
	player.global_position = _boat.global_transform * BOAT_SEAT
	player.character.global_basis = _boat.global_transform.basis
	player.character.animate(0.0, false, delta)

func _drive_boat(delta: float) -> void:
	var stick: Vector2 = player.move
	var throttle := stick.y if absf(stick.y) > 0.06 else 0.0
	var target_speed := throttle * (10.0 if throttle >= 0.0 else 4.0)
	var acceleration := 5.5 if absf(target_speed) > absf(_boat_speed) else 8.0
	if player.jump_held:
		target_speed = 0.0
		acceleration = 14.0
	_boat_speed = move_toward(_boat_speed, target_speed, acceleration * delta)
	var steering := stick.x if absf(stick.x) > 0.06 else 0.0
	var reverse := -1.0 if _boat_speed < -0.1 else 1.0
	_boat_heading = wrapf(_boat_heading - steering * 1.85 * reverse * delta, -PI, PI)
	var forward := Vector2(sin(_boat_heading), cos(_boat_heading))
	var next := _boat_position + forward * _boat_speed * delta
	var bounded_x := clampf(next.x, _boat_left, _boat_right)
	var mid := RiverWater.center(bounded_x)
	var room := RiverWater.HALF_WATER - BOAT_INSET
	var bounded_z := clampf(next.y, mid - room, mid + room)
	# Slide along the shore, but never cross a bank or a bridge rail.
	if not is_equal_approx(next.x, bounded_x) and absf(forward.x) > 0.8:
		_boat_speed = 0.0
	elif not is_equal_approx(next.y, bounded_z) and absf(forward.y) > 0.8:
		_boat_speed = 0.0
	_boat_position = Vector2(bounded_x, bounded_z)
	if stick.length_squared() > 0.005 or absf(_boat_speed) > 0.5:
		camera.yaw = lerp_angle(float(camera.yaw), _boat_heading, minf(1.0, delta * 1.8))

func _tick_river(delta: float) -> void:
	if _water_mat == null:
		return
	# One clock for every section and the CPU samples. All temporal
	# frequencies are integers, so wrapping at TAU is seamless.
	_water_clock = fmod(_water_clock + delta, TAU)
	_water_mat.set_shader_parameter("wave_time", _water_clock)
	_water_light_elapsed += delta
	if _water_light_elapsed >= 0.15:
		_water_light_elapsed = 0.0
		_update_water_light()
	if is_instance_valid(_boat):
		if _boat_driving:
			_drive_boat(delta)
		else:
			_boat_button.visible = _can_board()
		_float_boat()
		if _boat_driving:
			_place_boat_driver(delta)
	_tick_water_wakes(delta)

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
	_tick_river(_delta)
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
	env.fog_mode = Environment.FOG_MODE_DEPTH   # fades out just before the camera's far cut
	env.fog_depth_begin = 170.0 if Graphics.is_low() else 360.0
	env.fog_depth_end = 320.0 if Graphics.is_low() else 650.0
	env.fog_density = 1.0
	env.fog_sky_affect = 0.0
	env.fog_light_color = Color("#cdeeff")   # sky_cycle keeps it equal to the horizon colour
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	add_child(sun)
	_water_sky = sky_mat
	_water_sun = sun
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
