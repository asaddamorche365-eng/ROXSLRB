extends Control
# Step 5.3 - "Emote" button (right side) with a scrollable list of emotes.

signal picked(id: String)
signal stopped

const Emotes := preload("res://scripts/emotes.gd")

var panel: PanelContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var open := _button("Emote", Color("#be3c6e"), Vector2(150, 68))
	open.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	open.offset_left = -174
	open.offset_right = -24
	open.offset_top = 24
	open.offset_bottom = 92
	open.pressed.connect(func(): panel.visible = not panel.visible)
	add_child(open)

	panel = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -584
	panel.offset_right = -24
	panel.offset_top = 104
	panel.offset_bottom = 500
	panel.add_theme_stylebox_override("panel", _box(Color("#14171df0"), 16))
	panel.visible = false
	add_child(panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	for item in Emotes.list():
		var b := _button(item[1], Color("#2b3142"), Vector2(0, 68))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.mouse_filter = Control.MOUSE_FILTER_PASS   # drag to scroll
		b.pressed.connect(_pick.bind(item[0]))
		grid.add_child(b)
	var stop := _button("Stop emote", Color("#e5243b"), Vector2(0, 64))
	stop.pressed.connect(func():
		panel.visible = false
		stopped.emit())
	col.add_child(stop)

func _pick(id: String) -> void:
	panel.visible = false
	picked.emit(id)

func _box(color: Color, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(18)
	s.set_content_margin_all(pad)
	return s

func _button(text: String, color: Color, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", 26)
	for state in ["normal", "hover"]:
		b.add_theme_stylebox_override(state, _box(color, 8))
	b.add_theme_stylebox_override("pressed", _box(color.darkened(0.25), 8))
	return b
