extends Node3D
# Step 12.1 - skateboards of the Skate Plaza. Added by skate_plaza.gd at the board rack.
#   near the rack: "Take board" / "Put back"; with a board: "Ride" / "Get off" (or E).
# The board is carried at my side until I ride it; leaving the plaza puts it back. Local only (sync = 12.4),
# riding physics live in player.gd _skate(), the skate pose in character.gd _play_skate (12.3).

const DECK_TOP := 0.15          # m from the floor to the top of the deck
const RACK_RANGE := 2.5         # m from the rack front
const COLORS := ["#ec4899", "#facc15", "#14b8a6", "#f97316"]

var radius := 30.0              # plaza radius, set by skate_plaza.gd
var rack: Array = []            # the boards standing in the rack
var board: Node3D               # my board, null = none
var taken := -1
var riding := false
var player: CharacterBody3D

const SkateSound := preload("res://scripts/skate_sound.gd")
var sound: Node
var take_button: Button
var ride_button: Button

# A board along +Z, wheels resting on y = 0.
static func make_model(color: Color) -> Node3D:
	var root := Node3D.new()
	var deck := _mat(color)
	var grip := _mat(Color("#1f2937"))
	var steel := _mat(Color("#b5bcc4"))
	steel.metallic = 0.7
	var wheel := _mat(Color("#f7f5f0"))
	_box(root, deck, Vector3(0.27, 0.025, 0.78), Vector3(0, 0.132, 0))
	_box(root, grip, Vector3(0.25, 0.006, 0.76), Vector3(0, 0.147, 0))
	for end: float in [-1.0, 1.0]:
		var tail := _box(root, deck, Vector3(0.27, 0.025, 0.17), Vector3(0, 0.152, end * 0.465))
		tail.rotation.x = -end * 0.28   # kicktail bends up
		_box(root, steel, Vector3(0.07, 0.04, 0.09), Vector3(0, 0.1, end * 0.29))   # truck base
		_box(root, steel, Vector3(0.24, 0.025, 0.035), Vector3(0, 0.06, end * 0.29))   # axle
		for side: float in [-1.0, 1.0]:
			var m := CylinderMesh.new()
			m.top_radius = 0.045
			m.bottom_radius = 0.045
			m.height = 0.05
			m.radial_segments = 10
			m.rings = 1
			var w := _mesh(root, wheel, m, Vector3(side * 0.13, 0.045, end * 0.29))
			w.rotation.z = PI / 2.0
	return root

static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	return m

static func _mesh(parent: Node3D, mat: Material, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi

static func _box(parent: Node3D, mat: Material, size: Vector3, at: Vector3) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _mesh(parent, mat, m, at)

func _ready() -> void:
	sound = SkateSound.new(false)
	add_child(sound)
	for i in COLORS.size():
		var b := make_model(Color(COLORS[i]))
		# standing on its tail on the rack base, grip side against the back rail, leaning on it
		b.position = Vector3((i - 1.5) * 0.7, 0.75, 0.0)
		b.rotation.x = PI / 2.0 + 0.15   # colored underside and wheels face the plaza
		add_child(b)
		rack.append(b)
	var layer := CanvasLayer.new()
	add_child(layer)
	ride_button = _button(layer, -400.0, toggle_ride)
	take_button = _button(layer, -490.0, toggle_take)

func _button(layer: CanvasLayer, top: float, cb: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 30)
	b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	b.offset_left = -330.0
	b.offset_right = -110.0
	b.offset_top = top
	b.offset_bottom = top + 80.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#0d9488")
	sb.set_corner_radius_all(24)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, sb)
	b.visible = false
	b.pressed.connect(cb)
	layer.add_child(b)
	return b

func _near_rack() -> bool:
	var p := to_local(player.global_position)
	return Vector2(p.x, p.z + 0.6).length() < RACK_RANGE and absf(p.y) < 1.5

# no riding while sitting, in a partner act, or in the air
func _can_ride() -> bool:
	return player.is_on_floor() and not player.sitting and not player.locked and not player.character.seated

func toggle_take() -> void:
	if board == null:
		if not _near_rack():
			return
		taken = 0
		player.board_color = taken
		player.board_mode = 1
		board = make_model(Color(COLORS[taken]))
		player.add_child(board)
		rack[taken].visible = false
		_carry()
	else:
		put_back()

func toggle_ride() -> void:
	if board == null:
		return
	if riding:
		_get_off()
	elif _can_ride():
		riding = true
		player.board_mode = 2
		player.skate_speed = 0.0
		player.character.stop_emote()
		player.character.skating = true
		player.remove_child(board)
		player.character.add_child(board)   # turns with me
		board.rotation = Vector3.ZERO        # flat again (carried it stands upright)
		board.visible = true
	Fx.play("step")

func _get_off() -> void:
	riding = false
	player.board_mode = 1
	sound.silence()
	player.skate_speed = 0.0
	player.character.skating = false
	player.character.skate_pitch = 0.0
	player.character.skate_push = false
	player.character.position.y = 0.0
	board.get_parent().remove_child(board)
	player.add_child(board)
	_carry()

# held upright at my side (follows the character's turn in _process)
func _carry() -> void:
	place_carried(board, player.character.rotation.y)

# also used for other players' boards (remote_player.gd)
static func place_carried(b: Node3D, yaw: float) -> void:
	b.position = Vector3(cos(yaw) * 0.42, 0.95, -sin(yaw) * 0.42)
	b.rotation = Vector3(-PI / 2.0, yaw, 0.0)

# the deck follows the ramp; in the air the nose goes up, then levels
func _tilt() -> void:
	var angle := 0.0
	if player.is_on_floor():
		var n := player.get_floor_normal()
		var yaw: float = player.character.rotation.y
		angle = atan2(-(n.x * sin(yaw) + n.z * cos(yaw)), n.y)   # + = uphill ahead
	else:
		angle = clampf(player.velocity.y * 0.08, -0.15, 0.4)
	board.rotation.x = lerp_angle(board.rotation.x, -angle, 0.3)
	player.character.skate_pitch = board.rotation.x   # 12.3 - the rider tilts with the deck

func put_back() -> void:
	if board == null:
		return
	if riding:
		_get_off()
	board.queue_free()
	board = null
	player.board_mode = 0
	rack[taken].visible = true
	taken = -1

func _process(_delta: float) -> void:
	if player == null:
		var world := get_parent().get_parent()   # plaza -> world
		player = world.get("player") as CharacterBody3D
		if player == null:
			return
	if board:
		var plaza := get_parent() as Node3D
		var p := plaza.to_local(player.global_position)
		if Vector2(p.x, p.z).length() > radius:
			put_back()   # 11.5: skateboards stay in the plaza
		elif riding:
			if player.sitting or player.locked or player.character.seated:
				_get_off()
			else:
				player.character.position.y = DECK_TOP
				board.position = Vector3(0, -DECK_TOP, 0)
				_tilt()
				sound.update(player.skate_speed, player.is_on_floor())
		else:
			board.visible = not player.sitting and not player.character.seated
			_carry()
	var near := _near_rack()
	take_button.visible = near and not riding
	take_button.text = "Take board" if board == null else "Put back"
	ride_button.visible = board != null and (riding or _can_ride())
	ride_button.text = "Get off [E]" if riding else "Ride [E]"

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E and ride_button.visible:
		toggle_ride()

# the chunk can be freed (streaming): leave the player as I found him
func _exit_tree() -> void:
	if is_instance_valid(board) and is_instance_valid(player):
		put_back()
