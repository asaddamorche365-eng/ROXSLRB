extends ColorRect
# Step 9.3 - Create Map: name, which map, max players, who can join -> POST /api/rooms,
# then join_requested(room id) so the lobby walks the host into the new map.
# Server limits: name <= 24, max 2..10, 4 maps per user (409 text is shown), zone = Maps entry "zone".

const Maps := preload("res://scripts/maps.gd")
const VIS := [["friends", "Friends can join"], ["public", "Public (everyone)"], ["invite", "Invite only"]]

signal join_requested(room_id: String)
signal closed

var name_edit: LineEdit
var max_pick: OptionButton
var vis_pick: OptionButton
var status: Label
var create_button: Button
var busy := false

func _ready() -> void:
	color = Color(0, 0, 0, 0.55)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(700, 0)
	panel.add_theme_stylebox_override("panel", _box(Color("#112242"), 28, 24))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Create map"
	title.add_theme_font_size_override("font_size", 38)
	box.add_child(title)

	name_edit = LineEdit.new()
	var user: Dictionary = Save.get_value("user", {})
	name_edit.placeholder_text = "Map name"
	name_edit.text = "%s's map" % str(user.get("username", "My"))
	name_edit.max_length = 24
	name_edit.custom_minimum_size = Vector2(0, 64)
	name_edit.add_theme_font_size_override("font_size", 26)
	box.add_child(name_edit)

	var world_label := Label.new()   # 15.1: all maps are one world now, nothing to pick
	world_label.text = "OPEN WORLD"
	world_label.add_theme_font_size_override("font_size", 28)
	world_label.add_theme_color_override("font_color", Color("#7dd3fc"))
	world_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_labelled("World", world_label))
	max_pick = _picker()
	for n in range(2, 11):
		max_pick.add_item("%d players" % n)
		max_pick.set_item_metadata(max_pick.item_count - 1, n)
	max_pick.select(2)   # 4, the server default
	box.add_child(_labelled("Max players", max_pick))
	vis_pick = _picker()
	for v in VIS:
		vis_pick.add_item(v[1])
		vis_pick.set_item_metadata(vis_pick.item_count - 1, v[0])
	box.add_child(_labelled("Who can join", vis_pick))

	status = Label.new()
	status.add_theme_font_size_override("font_size", 22)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(status)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	box.add_child(buttons)
	create_button = _button("Create & enter", Color("#2fae62"))
	create_button.custom_minimum_size = Vector2(260, 64)
	create_button.pressed.connect(_create)
	buttons.add_child(create_button)
	var close := _button("Close", Color("#3a4a6b"))
	close.pressed.connect(func():
		closed.emit()
		queue_free())
	buttons.add_child(close)

func _create() -> void:
	if busy:
		return
	var nm := name_edit.text.strip_edges()
	if nm == "":
		status.text = "Give the map a name"
		return
	busy = true
	create_button.disabled = true
	status.text = "Creating..."
	var body := {
		"name": nm,
		"zone": 0,   # spawn zone (Meadow), the room is the whole open world
		"max": int(max_pick.get_item_metadata(max_pick.selected)),
		"visibility": str(vis_pick.get_item_metadata(vis_pick.selected)),
	}
	var r: Dictionary = await Net.request("POST", "/api/rooms", body)
	busy = false
	if not is_inside_tree():
		return
	create_button.disabled = false
	if not r["ok"]:
		if r["data"] is Dictionary and (r["data"] as Dictionary).get("error") is String:
			status.text = r["data"]["error"]
		else:
			status.text = "Could not create the map (%d)" % int(r["code"])
		return
	var room: Variant = (r["data"] as Dictionary).get("room") if r["data"] is Dictionary else null
	var id := str((room as Dictionary).get("id", "")) if room is Dictionary else ""
	if id == "":
		status.text = "The server sent no map code"
		return
	status.text = "Map %s created" % id
	join_requested.emit(id)

func _labelled(text: String, control: Control) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(190, 0)
	l.add_theme_font_size_override("font_size", 24)
	row.add_child(l)
	row.add_child(control)
	return row

func _picker() -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.custom_minimum_size = Vector2(0, 60)
	o.add_theme_font_size_override("font_size", 24)
	return o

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
