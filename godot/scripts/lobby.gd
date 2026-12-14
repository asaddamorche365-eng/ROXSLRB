extends Control
# Step 3.3 - lobby: top bar, character preview (left), menu tiles (right), cloud background.
# Layout copied from web/lobby.html. Counters and badges come from GET /api/lobby.

const Character := preload("res://scripts/character.gd")
const Maps := preload("res://scripts/maps.gd")
const Graphics := preload("res://scripts/graphics.gd")
const UpdatePage := preload("res://ui/update_page.gd")
const LiveMaps := preload("res://ui/live_maps.gd")
const Friends := preload("res://ui/friends.gd")
const Invites := preload("res://ui/invites.gd")
const CreateMap := preload("res://ui/create_map.gd")
const POLL_SECONDS := 20.0

var user: Dictionary = {}
var holder: Node3D
var character: Node3D
var skin_buttons := {}
var stat_friends: Label
var stat_rooms: Button
var live_maps: Control
var friends_panel: Control
var invites_panel: Control
var create_panel: Control
var joining := false
var badges := {}
var toast: Label
var toast_tween: Tween
var polling := false
var settings: Control
var picker: Control

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	user = Save.get_value("user", {})
	Live.leave()   # the lobby never has a live map open (exit-to-lobby, kicked, closed)
	_build_background()

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	margin.add_child(root)
	root.add_child(_build_top())

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 20)
	root.add_child(body)
	body.add_child(_build_stage())
	_load_character()   # needs the model in the tree to measure it
	body.add_child(_build_menu())

	toast = Label.new()
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast.add_theme_font_size_override("font_size", 28)
	toast.add_theme_stylebox_override("normal", _box(Color("#0a162eee"), 18, 20))
	toast.visible = false
	add_child(toast)

	var timer := Timer.new()
	timer.wait_time = POLL_SECONDS
	timer.autostart = true
	timer.timeout.connect(_refresh)
	add_child(timer)
	_refresh()

func _build_background() -> void:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.58, 1.0])
	grad.colors = PackedColorArray([Color("#3fa9f5"), Color("#9fdcff"), Color("#e3f6ff")])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_to = Vector2(0, 1)
	var sky := TextureRect.new()
	sky.texture = tex
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(sky)
	# x, y, size, speed (px/s)
	for c in [[80, 130, 1.0, 14], [520, 230, 1.4, 9], [900, 90, 0.8, 11], [300, 420, 1.1, 7]]:
		var cloud := Node2D.new()
		cloud.position = Vector2(c[0], c[1])
		cloud.scale = Vector2.ONE * c[2]
		cloud.set_meta("speed", c[3])
		cloud.add_to_group("clouds")
		cloud.draw.connect(_draw_cloud.bind(cloud))
		add_child(cloud)

func _draw_cloud(cloud: Node2D) -> void:
	var white := Color(1, 1, 1, 0.85)
	cloud.draw_style_box(_box(white, 30, 0), Rect2(-90, -10, 180, 55))
	cloud.draw_circle(Vector2(-30, -8), 42, white)
	cloud.draw_circle(Vector2(30, 0), 32, white)

func _process(delta: float) -> void:
	for cloud in get_tree().get_nodes_in_group("clouds"):
		cloud.position.x += float(cloud.get_meta("speed")) * delta
		if cloud.position.x > size.x + 200:
			cloud.position.x = -200
	if holder:
		holder.rotate_y(delta * 0.5)

func _box(color: Color, radius: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s

func _label(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _chip(text: String) -> Label:
	var l := _label(text, 26)
	l.add_theme_stylebox_override("normal", _box(Color("#112242cc"), 18, 16))
	return l

func _button(text: String, color: Color, font_size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_stylebox_override("normal", _box(color, 22, 10))
	b.add_theme_stylebox_override("hover", _box(color, 22, 10))
	b.add_theme_stylebox_override("pressed", _box(color.darkened(0.25), 22, 10))
	return b

func _build_top() -> Control:
	var top := HBoxContainer.new()
	top.custom_minimum_size = Vector2(0, 72)
	top.add_theme_constant_override("separation", 12)
	top.add_child(_chip(str(user.get("username", "player")) + "  •  Online"))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	stat_friends = _chip("0/0 ONLINE")
	top.add_child(stat_friends)
	stat_rooms = _button("0 LIVE MAPS", Color("#112242cc"), 26)   # tap = list of live maps (8.3)
	stat_rooms.pressed.connect(_open_live_maps)
	top.add_child(stat_rooms)
	for item in [["Invites", "invites"], ["Settings", "settings"]]:
		var b := _button(item[0], Color("#112242cc"), 26)
		b.custom_minimum_size = Vector2(150, 0)
		b.pressed.connect(_action.bind(item[1]))
		top.add_child(b)
		if item[1] == "invites":
			_add_badge(b, "top_invites")
	return top

func _build_stage() -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = 34.0

	var view := SubViewportContainer.new()
	view.stretch = true
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(view)
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.own_world_3d = true
	view.add_child(vp)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = 0.5
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -30, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.95, 3.0)
	cam.fov = 40.0
	vp.add_child(cam)
	holder = Node3D.new()
	vp.add_child(holder)

	var skins := HBoxContainer.new()
	skins.alignment = BoxContainer.ALIGNMENT_CENTER
	skins.add_theme_constant_override("separation", 8)
	col.add_child(skins)
	for id in Character.SKINS:
		var pick := _button(Character.SKINS[id]["name"], Color("#112242"), 20)
		pick.custom_minimum_size = Vector2(0, 52)
		pick.pressed.connect(_choose_skin.bind(id))
		skins.add_child(pick)
		skin_buttons[id] = pick

	var edit := _button("✎ Edit character", Color("#ff4f8a"), 26)
	edit.custom_minimum_size = Vector2(280, 64)
	edit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	edit.pressed.connect(_action.bind("character"))
	col.add_child(edit)
	return col

func _load_character() -> void:
	character = Character.new()
	character.look = Character.saved_look(user.get("avatar"))
	holder.add_child(character)
	_pick_skin(Character.saved_skin(str(Save.get_value("skin", ""))))

func _pick_skin(id: String) -> void:
	character.set_skin(id)
	for key in skin_buttons:
		skin_buttons[key].modulate = Color.WHITE if key == id else Color(1, 1, 1, 0.55)

func _choose_skin(id: String) -> void:
	Save.set_value("skin", id)
	_pick_skin(id)

func _build_menu() -> Control:
	var menu := VBoxContainer.new()
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.size_flags_stretch_ratio = 66.0
	menu.add_theme_constant_override("separation", 14)

	var small := GridContainer.new()
	small.columns = 2
	small.size_flags_vertical = Control.SIZE_EXPAND_FILL
	small.add_theme_constant_override("h_separation", 14)
	small.add_theme_constant_override("v_separation", 14)
	menu.add_child(small)
	small.add_child(_tile("FRIENDS", "Add & manage", "friends", Color("#2f80ed")))
	small.add_child(_tile("JOIN MAP", "Code · friends · public", "rooms", Color("#8b5cf6")))
	small.add_child(_tile("CHARACTER", "Hair · outfit · look", "character", Color("#f2789f")))
	small.add_child(_tile("INVITES", "From friends", "invites", Color("#e8930c")))

	var big := HBoxContainer.new()
	big.size_flags_vertical = Control.SIZE_EXPAND_FILL
	big.add_theme_constant_override("separation", 14)
	menu.add_child(big)
	var create := _tile("+ CREATE MAP", "Make a world & invite friends", "create", Color("#2fae62"))
	create.size_flags_stretch_ratio = 1.6
	big.add_child(create)
	big.add_child(_tile("▶ SOLO PLAY", "Explore alone", "solo", Color("#ff4f8a")))
	return menu

func _tile(title: String, sub: String, act: String, color: Color) -> Button:
	var b := _button("", color, 30)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.pressed.connect(_action.bind(act))
	var text := VBoxContainer.new()
	text.set_anchors_preset(Control.PRESET_FULL_RECT)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(text)
	for line in [[title, 34], [sub, 22]]:
		var l := _label(line[0], line[1])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.clip_text = true
		text.add_child(l)
	if act == "friends" or act == "invites":
		_add_badge(b, act)
	return b

func _add_badge(parent: Control, key: String) -> void:
	var l := _label("", 22)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_stylebox_override("normal", _box(Color("#e5243b"), 20, 4))
	l.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	l.offset_left = -44
	l.offset_right = -4
	l.offset_top = 4
	l.offset_bottom = 40
	l.visible = false
	parent.add_child(l)
	badges[key] = l

func _set_badge(key: String, n: int) -> void:
	var l: Label = badges[key]
	l.visible = n > 0
	l.text = "99+" if n > 99 else str(n)

func _refresh() -> void:
	if polling:
		return
	polling = true
	var r: Dictionary = await Net.request("GET", "/api/lobby")
	polling = false
	if r["code"] == 401:
		Net.set_token("")
		Loader.go("res://scenes/login.tscn")
		return
	if not r["ok"] or typeof(r["data"]) != TYPE_DICTIONARY:
		return
	_apply(r["data"])

func _apply(data: Dictionary) -> void:
	var friends: Array = data.get("friends", [])
	var online := friends.filter(func(f): return f.get("online", false)).size()
	stat_friends.text = "%d/%d ONLINE" % [online, friends.size()]
	stat_rooms.text = "%d LIVE MAPS" % int(data.get("liveRooms", 0))
	_set_badge("friends", (data.get("incoming", []) as Array).size())
	var invites := (data.get("invites", []) as Array).size()
	_set_badge("invites", invites)
	_set_badge("top_invites", invites)

func _action(act: String) -> void:
	if act == "character":
		Loader.go("res://scenes/character_edit.tscn")
		return
	if act == "solo":
		_open_solo_picker()
		return
	if act == "settings":
		_open_settings()
		return
	if act == "friends":
		_open_friends()
		return
	if act == "invites":
		_open_invites()
		return
	if act == "rooms":
		_open_live_maps()   # Join Map = live maps list + join by code
		return
	if act == "create":
		_open_create()
		return
	# The real screens arrive in later steps (9.x social).
	_show_toast(act.capitalize() + ": coming soon")

func _show_toast(msg: String) -> void:
	move_child(toast, get_child_count() - 1)   # above the open panels
	toast.text = msg
	toast.visible = true
	toast.modulate.a = 1.0
	if toast_tween:
		toast_tween.kill()
	toast_tween = create_tween()
	toast_tween.tween_interval(2.2)
	toast_tween.tween_property(toast, "modulate:a", 0.0, 0.4)
	toast_tween.tween_callback(toast.hide)

func _open_live_maps() -> void:
	if live_maps and is_instance_valid(live_maps):
		return
	live_maps = LiveMaps.new()
	live_maps.join_requested.connect(_join_room)
	add_child(live_maps)

func _open_friends() -> void:
	if friends_panel and is_instance_valid(friends_panel):
		return
	friends_panel = Friends.new()
	friends_panel.changed.connect(_refresh)   # keep badge + ONLINE counter in step
	friends_panel.closed.connect(_refresh)
	friends_panel.join_requested.connect(_join_room)
	add_child(friends_panel)

func _open_invites() -> void:
	if invites_panel and is_instance_valid(invites_panel):
		return
	invites_panel = Invites.new()
	invites_panel.changed.connect(_refresh)   # keep both Invites badges in step
	invites_panel.closed.connect(_refresh)
	invites_panel.join_requested.connect(_join_room)
	add_child(invites_panel)

func _open_create() -> void:
	if create_panel and is_instance_valid(create_panel):
		return
	create_panel = CreateMap.new()
	create_panel.join_requested.connect(_join_room)
	add_child(create_panel)

# 9.3: every Join button (live maps, code, friends, invites, new map) ends here.
# Live.join = ticket + WebSocket; the world (solo.gd) then reads Live.room_info for its map.
func _join_room(room_id: String) -> void:
	if joining:
		return
	joining = true
	_show_toast("Joining %s..." % room_id)
	var r: Dictionary = await Live.join(room_id)
	joining = false
	if not is_inside_tree():
		return
	if not r["ok"]:
		_show_toast(str(r["error"]))
		return
	Loader.go("res://scenes/solo.tscn")

func _open_settings() -> void:
	if settings:
		return
	settings = ColorRect.new()
	settings.color = Color(0, 0, 0, 0.55)
	settings.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(settings)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	settings.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	panel.add_theme_stylebox_override("panel", _box(Color("#112242"), 28, 32))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)   # 10.2: more rows, must fit 720 px
	panel.add_child(box)
	box.add_child(_label("Settings", 40))
	box.add_child(_label("Account: " + str(user.get("username", "player")), 28))

	var remember := CheckButton.new()
	remember.text = "Remember login"
	remember.focus_mode = Control.FOCUS_NONE
	remember.add_theme_font_size_override("font_size", 28)
	remember.button_pressed = bool(Save.get_value("remember", true))
	remember.toggled.connect(func(on: bool): Save.set_value("remember", on))
	box.add_child(remember)

	var low := CheckButton.new()
	low.text = "Low graphics (faster)"
	low.focus_mode = Control.FOCUS_NONE
	low.add_theme_font_size_override("font_size", 28)
	low.button_pressed = Graphics.is_low()
	low.toggled.connect(func(on: bool): Save.set_value("graphics", "low" if on else "high"))
	box.add_child(low)

	for item in [["Sound effects", "sfx"], ["Music", "music"], ["Vibration", "haptics"]]:   # 10.2
		var sw := CheckButton.new()
		sw.text = item[0]
		sw.focus_mode = Control.FOCUS_NONE
		sw.add_theme_font_size_override("font_size", 28)
		sw.button_pressed = Fx.enabled(item[1])
		var key: String = item[1]
		sw.toggled.connect(func(on: bool): Fx.set_enabled(key, on))
		box.add_child(sw)

	var update := _button("Check for updates  (v%s)" % str(ProjectSettings.get_setting("application/config/version", "?")), Color("#2b6f9e"), 30)
	update.custom_minimum_size = Vector2(0, 54)
	update.pressed.connect(func(): add_child(UpdatePage.new()))
	box.add_child(update)

	var out := _button("Log out", Color("#e5243b"), 30)
	out.custom_minimum_size = Vector2(0, 54)
	out.pressed.connect(_logout.bind(out))
	box.add_child(out)
	var close := _button("Close", Color("#3b4a6b"), 30)
	close.custom_minimum_size = Vector2(0, 54)
	close.pressed.connect(_close_settings)
	box.add_child(close)

	# 13.4: CC-BY 4.0 asks for the author to be named (full list: assets/CREDITS.txt)
	var credit := _label("Boom Skate Park: \"boom karts skate park\" by amogusstrikesback2 (CC-BY 4.0)", 16)
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(credit)

# Solo Play: choose the map (7.1 adds Sky Castle). The choice is remembered.
func _open_solo_picker() -> void:
	if picker:
		return
	picker = ColorRect.new()
	picker.color = Color(0, 0, 0, 0.55)
	picker.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(picker)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	picker.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	panel.add_theme_stylebox_override("panel", _box(Color("#112242"), 28, 32))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	panel.add_child(box)
	box.add_child(_label("Solo Play - choose a map", 36))
	for entry in Maps.visible_maps():
		var b := _button(str(entry["title"]), Color(str(entry["color"])), 32)
		b.custom_minimum_size = Vector2(0, 72)
		b.pressed.connect(func():
			Save.set_value("solo_map", str(entry["id"]))
			Loader.go("res://scenes/solo.tscn"))
		box.add_child(b)
	var cancel := _button("Cancel", Color("#3b4a6b"), 30)
	cancel.custom_minimum_size = Vector2(0, 76)
	cancel.pressed.connect(func():
		picker.queue_free()
		picker = null)
	box.add_child(cancel)

func _close_settings() -> void:
	settings.queue_free()
	settings = null

func _logout(button: Button) -> void:
	button.disabled = true
	button.text = "Logging out..."
	# log out on this phone even if the server cannot be reached
	await Net.request("POST", "/api/logout")
	Net.set_token("")
	Save.set_value("user", {})
	Loader.go("res://scenes/login.tscn")
