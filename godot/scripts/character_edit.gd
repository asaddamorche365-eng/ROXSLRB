extends Control
# Step 4.4 - edit the "Classic" character and save it to the account (PUT /api/me/avatar).
# Same fields and palettes as the web customizer. Drag the preview to turn it.

const Character := preload("res://scripts/character.gd")
const Hair := preload("res://scripts/hair.gd")
const Dress := preload("res://scripts/dress.gd")
const LOBBY := "res://scenes/lobby.tscn"
const SKIN_COLORS := [0xf5cba7, 0xe0ac7c, 0xc68642, 0x8d5524]
const OUTFIT_COLORS := [0x27242f, 0x7a2334, 0x26406e, 0x6b3f8f]
const LIP_COLORS := [0, 0xd6334f, 0xe879a8, 0x8b1e3f, 0xc58b7b]
const SHADOW_COLORS := [0, 0x8a5bd6, 0xe879a8, 0x2aa7a0, 0xd4a72c]

var user: Dictionary = {}
var look: Dictionary = {}
var character: Node3D
var holder: Node3D
var name_edit: LineEdit
var hair_name: Label
var status: Label
var save_button: Button
var marks: Array[Callable] = []   # refresh which choice looks selected

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	user = Save.get_value("user", {})
	look = Character.saved_look(user.get("avatar"))

	var bg := ColorRect.new()
	bg.color = Color("#7cc4f5")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 20)
	row.add_theme_constant_override("separation", 20)
	add_child(row)
	row.add_child(_build_preview())
	row.add_child(_build_panel())
	_refresh()

func _build_preview() -> Control:
	var view := SubViewportContainer.new()
	view.stretch = true
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.size_flags_stretch_ratio = 40.0
	view.gui_input.connect(_turn)
	var vp := SubViewport.new()
	vp.own_world_3d = true   # opaque on purpose: a transparent SubViewport showed striped garbage rows on a phone GPU
	view.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#7cc4f5")   # same as the screen background behind it
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = 0.5
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -30, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.0, 3.2)
	cam.fov = 40.0
	vp.add_child(cam)
	holder = Node3D.new()
	holder.rotation.y = 0.3
	vp.add_child(holder)
	character = Character.new()
	holder.add_child(character)
	character.look = look
	character.set_skin("default")
	return view

func _turn(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		holder.rotate_y(event.relative.x * 0.01)

func _build_panel() -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = 60.0
	col.add_theme_constant_override("separation", 12)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_theme_stylebox_override("panel", _box(Color("#112242"), 24, 24))
	scroll.add_child(card)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	card.add_child(rows)

	name_edit = LineEdit.new()
	name_edit.max_length = 16
	var avatar: Variant = user.get("avatar")
	name_edit.text = str(avatar.get("name", "")) if typeof(avatar) == TYPE_DICTIONARY else str(user.get("username", ""))
	name_edit.placeholder_text = "Character name"
	name_edit.add_theme_font_size_override("font_size", 28)
	_row(rows, "Name", name_edit)

	var genders := HBoxContainer.new()
	for item in [["Boy", "male"], ["Girl", "female"]]:
		var b := _button(item[0], Color("#2f80ed"))
		b.pressed.connect(_set_value.bind("", "gender", item[1]))
		genders.add_child(b)
		marks.append(func(): b.modulate.a = 1.0 if look["gender"] == item[1] else 0.45)
	_row(rows, "Gender", genders)

	var styles := HBoxContainer.new()
	for step in [-1, 1]:
		var arrow := _button("<" if step < 0 else ">", Color("#3b4a6b"))
		arrow.pressed.connect(_step_hair.bind(step))
		styles.add_child(arrow)
	hair_name = _label("", 26)
	hair_name.custom_minimum_size = Vector2(260, 0)
	hair_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	styles.add_child(hair_name)
	styles.move_child(hair_name, 1)
	_row(rows, "Hair", styles)

	_swatches(rows, "Hair colour", "", "hair_color", Hair.COLORS)
	_swatches(rows, "Skin", "", "skin_color", SKIN_COLORS)
	_swatches(rows, "Outfit", "", "outfit_color", OUTFIT_COLORS)
	_dresses(rows)
	_slider(rows, "Height", "body", "height", 0.9, 1.1)
	_slider(rows, "Waist", "body", "waist", 0.85, 1.1)
	_slider(rows, "Hips", "body", "hips", 0.9, 1.3)
	_swatches(rows, "Lips", "makeup", "lip", LIP_COLORS)
	_swatches(rows, "Eye shadow", "makeup", "shadow", SHADOW_COLORS)
	_slider(rows, "Blush", "makeup", "blush", 0.0, 2.0)

	status = _label("", 24)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(status)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	col.add_child(buttons)
	var back := _button("Back", Color("#3b4a6b"))
	back.pressed.connect(func(): Loader.go(LOBBY))
	save_button = _button("Save", Color("#2fae62"))
	save_button.pressed.connect(_save)
	for b in [back, save_button]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 72
		buttons.add_child(b)
	return col

func _row(parent: Control, title: String, content: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := _label(title, 26)
	l.custom_minimum_size = Vector2(170, 56)
	row.add_child(l)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(content)
	parent.add_child(row)

func _dresses(parent: Control) -> void:
	var box := HFlowContainer.new()
	var names := ["None"]
	for d in Dress.LIST:
		names.append(d["name"])
	for i in names.size():
		var b := _button(names[i], Color("#2f80ed"))
		b.pressed.connect(_set_value.bind("", "dress", i))
		box.add_child(b)
		marks.append(func(): b.modulate.a = 1.0 if look["dress"] == i else 0.45)
	_row(parent, "Dress", box)

# group = "" for a top-level field of look, else "body" / "makeup"
func _swatches(parent: Control, title: String, group: String, key: String, palette: Array) -> void:
	var box := HFlowContainer.new()
	for hex in palette:
		var fill := Hair.color(hex) if hex else Color("#8a93a8")
		var dot := _button("" if hex else "A", fill)
		dot.custom_minimum_size = Vector2(52, 52)
		dot.pressed.connect(_set_value.bind(group, key, hex))
		box.add_child(dot)
		marks.append(func():
			var style := _box(fill, 26, 4)
			if (look if group == "" else look[group])[key] == hex:
				style.border_color = Color.WHITE
				style.set_border_width_all(5)
			for state in ["normal", "hover", "pressed"]:
				dot.add_theme_stylebox_override(state, style))
	_row(parent, title, box)

func _slider(parent: Control, title: String, group: String, key: String, low: float, high: float) -> void:
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = 0.05
	s.value = look[group][key]
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(v: float): _set_value(group, key, v))
	_row(parent, title, s)

func _set_value(group: String, key: String, value: Variant) -> void:
	var next := look.duplicate(true)
	(next if group == "" else next[group])[key] = value
	look = next
	status.text = ""
	character.set_look(look)
	_refresh()

func _step_hair(step: int) -> void:
	var i := maxi(Hair.STYLES.find(look["hair"]), 0)
	_set_value("", "hair", Hair.STYLES[posmod(i + step, Hair.STYLES.size())])

func _refresh() -> void:
	hair_name.text = Hair.NAMES.get(look["hair"], Hair.NAMES[""])
	for mark in marks:
		mark.call()

func _save() -> void:
	save_button.disabled = true
	status.text = "Saving..."
	var avatar := Character.to_avatar(name_edit.text.strip_edges(), look)
	var r: Dictionary = await Net.request("PUT", "/api/me/avatar", {"avatar": avatar})
	save_button.disabled = false
	if r["ok"] and typeof(r["data"]) == TYPE_DICTIONARY:
		user["avatar"] = r["data"]["avatar"]
		user["avatar"]["dress"] = look["dress"]   # an older server drops this field: keep it on the phone
		Save.set_value("user", user)
		Save.set_value("skin", "default")
		Loader.go(LOBBY)
	elif r["code"] == 401:
		Net.set_token("")
		Loader.go("res://scenes/login.tscn")
	else:
		status.text = "Could not save. Check internet and try again."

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
	return l

func _button(text: String, color: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS   # lets a finger drag scroll the panel
	b.custom_minimum_size = Vector2(110, 56)
	b.add_theme_font_size_override("font_size", 26)
	for state in ["normal", "hover"]:
		b.add_theme_stylebox_override(state, _box(color, 18, 8))
	b.add_theme_stylebox_override("pressed", _box(color.darkened(0.25), 18, 8))
	return b
