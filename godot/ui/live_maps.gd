extends ColorRect
# Step 8.3 - "LIVE MAPS" list: every map I can join (GET /api/rooms) with its player count.
# Step 9.3: Join button + "join by code" row; the lobby does the join (signal join_requested).

const Maps := preload("res://scripts/maps.gd")

signal join_requested(room_id: String)
signal closed

const VIS := {"invite": "Invite only", "friends": "Friends", "public": "Public"}

var list: VBoxContainer
var status: Label
var code_edit: LineEdit

func _ready() -> void:
	color = Color(0, 0, 0, 0.55)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 0)
	panel.add_theme_stylebox_override("panel", _box(Color("#112242"), 28, 28))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Live maps"
	title.add_theme_font_size_override("font_size", 38)
	box.add_child(title)
	status = Label.new()
	status.add_theme_font_size_override("font_size", 24)
	status.text = "Loading..."
	box.add_child(status)

	# join by code (6 characters A-Z / 2-9, like the web game)
	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 12)
	box.add_child(code_row)
	code_edit = LineEdit.new()
	code_edit.placeholder_text = "Map code (6 letters)"
	code_edit.max_length = 6
	code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_edit.custom_minimum_size = Vector2(0, 60)
	code_edit.add_theme_font_size_override("font_size", 26)
	code_edit.text_submitted.connect(func(_t: String): _join_code())
	code_row.add_child(code_edit)
	var code_join := _button("Join", Color("#27ae60"))
	code_join.custom_minimum_size = Vector2(130, 60)
	code_join.pressed.connect(_join_code)
	code_row.add_child(code_join)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 270)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	box.add_child(buttons)
	var refresh := _button("Refresh", Color("#2b73a3"))
	refresh.pressed.connect(refresh_list)
	buttons.add_child(refresh)
	var close := _button("Close", Color("#3a4a6b"))
	close.pressed.connect(func():
		closed.emit()
		queue_free())
	buttons.add_child(close)
	refresh_list()

func _join_code() -> void:
	var code := code_edit.text.strip_edges().to_upper()
	if code.length() != 6:
		status.text = "A map code has 6 letters/numbers"
		return
	join_requested.emit(code)

func refresh_list() -> void:
	status.text = "Loading..."
	var r: Dictionary = await Net.request("GET", "/api/rooms")
	if not is_inside_tree():
		return
	if not r["ok"]:
		status.text = "Could not load the list (%d)" % int(r["code"])
		return
	show_rooms(_rooms_of(r["data"]))

# the server answers {rooms:[...]} (or a bare array); anything else = empty
static func _rooms_of(data: Variant) -> Array:
	if data is Array:
		return data
	if data is Dictionary and data.get("rooms") is Array:
		return data["rooms"]
	return []

func show_rooms(rooms: Array) -> void:
	for c in list.get_children():
		c.queue_free()
	status.text = "%d live map%s" % [rooms.size(), "" if rooms.size() == 1 else "s"] if not rooms.is_empty() else "No live maps right now. Create one and invite friends."
	for room in rooms:
		if room is Dictionary:
			list.add_child(_row(room))

func _row(room: Dictionary) -> Control:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _box(Color("#0a162e"), 18, 16))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	row.add_child(h)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(text)
	var name_l := Label.new()
	name_l.text = str(room.get("name", "Map")) + ("  (yours)" if bool(room.get("mine", false)) else "")
	name_l.add_theme_font_size_override("font_size", 28)
	text.add_child(name_l)
	var zone := int(room.get("zone", 0))
	var info := Label.new()
	info.text = "%s  •  %s  •  code %s%s" % [Maps.zone_name(zone),
		VIS.get(str(room.get("visibility", "")), ""), str(room.get("id", "")),
		("  •  host " + str(room["owner"])) if room.get("owner") is String else ""]
	info.add_theme_font_size_override("font_size", 20)
	info.modulate = Color(1, 1, 1, 0.7)
	text.add_child(info)
	var count := Label.new()
	count.text = "%d/%d" % [int(room.get("players", 0)), int(room.get("max", 0))]
	count.add_theme_font_size_override("font_size", 30)
	h.add_child(count)
	var join := _button("Join", Color("#27ae60"))
	join.pressed.connect(func(): join_requested.emit(str(room.get("id", ""))))
	h.add_child(join)
	return row

func _box(c: Color, radius: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s

func _button(text: String, c: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(150, 64)
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_stylebox_override("normal", _box(c, 22, 10))
	b.add_theme_stylebox_override("hover", _box(c, 22, 10))
	b.add_theme_stylebox_override("pressed", _box(c.darkened(0.25), 22, 10))
	b.add_theme_stylebox_override("disabled", _box(c.darkened(0.45), 22, 10))
	return b
