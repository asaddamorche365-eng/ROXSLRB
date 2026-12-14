extends Control
# Step 6.3 - map menu: "Menu" (pause: Resume / Exit to lobby) and "Chat" (type a line, it shows in a
# small log; world.gd also puts a bubble over the head). Multiplayer hooks into chat_sent in 8.x/9.4.

signal chat_sent(text: String)
signal exit_requested
signal teleport_requested(id: String)
signal paused_changed(paused: bool)
signal test_bot_toggled(on: bool)   # 17.1
signal test_bot_ask               # 17.1

const Maps := preload("res://scripts/maps.gd")
const MAX_LINES := 5
const MAX_LEN := 200
const SHOW_SECONDS := 10.0

var _menu_panel: PanelContainer
var _menu_col: VBoxContainer
var _exit_button: Button
var _bot_on := false
var _bot_button: Button
var _bot_ask_button: Button
var _travel_panel: PanelContainer   # 11.3
var _chat_bar: HBoxContainer
var _input: LineEdit
var _log: VBoxContainer
var _log_timer := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the menu must work while the game is paused
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var menu := _button("Menu", Color("#2b3142"), Vector2(140, 68))
	menu.position = Vector2(24, 24)
	menu.pressed.connect(func(): _set_menu(true))
	add_child(menu)
	var chat := _button("Chat", Color("#2b6f9e"), Vector2(140, 68))
	chat.position = Vector2(176, 24)
	chat.pressed.connect(_toggle_chat)
	add_child(chat)

	_log = VBoxContainer.new()
	_log.position = Vector2(24, 112)
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_log)

	_chat_bar = HBoxContainer.new()
	_chat_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_chat_bar.offset_left = -360
	_chat_bar.offset_right = 360
	_chat_bar.offset_top = 112
	_chat_bar.offset_bottom = 184
	_chat_bar.add_theme_constant_override("separation", 10)
	_chat_bar.visible = false
	add_child(_chat_bar)
	_input = LineEdit.new()
	_input.placeholder_text = "Say something..."
	_input.max_length = MAX_LEN
	_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input.add_theme_font_size_override("font_size", 28)
	_input.text_submitted.connect(func(_t): _send())
	_chat_bar.add_child(_input)
	var send := _button("Send", Color("#2e9e5b"), Vector2(130, 68))
	send.pressed.connect(_send)
	_chat_bar.add_child(send)

	_menu_panel = PanelContainer.new()
	_menu_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_menu_panel.offset_left = -220
	_menu_panel.offset_right = 220
	_menu_panel.offset_top = -170
	_menu_panel.offset_bottom = 170
	_menu_panel.add_theme_stylebox_override("panel", _box(Color("#14171df5"), 24))
	_menu_panel.visible = false
	add_child(_menu_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	_menu_panel.add_child(col)
	_menu_col = col
	var title := Label.new()
	title.text = "Paused"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	col.add_child(title)
	var resume := _button("Resume", Color("#2e9e5b"), Vector2(0, 76))
	resume.pressed.connect(func(): _set_menu(false))
	col.add_child(resume)
	var travel := _button("Teleport", Color("#8b5cf6"), Vector2(0, 76))
	travel.pressed.connect(func():
		_menu_panel.visible = false
		_travel_panel.visible = true)
	col.add_child(travel)
	_build_travel()
	var exit := _button("Exit to lobby", Color("#e5243b"), Vector2(0, 76))
	_exit_button = exit
	exit.pressed.connect(func():
		_set_menu(false)
		exit_requested.emit())
	col.add_child(exit)

# 17.1 - Solo Play only: "Test character" adds a fake second player (scripts/test_bot.gd)
func add_test_buttons() -> void:
	_bot_button = _button("Test character: Off", Color("#0e7490"), Vector2(0, 76))
	_bot_button.pressed.connect(func():
		_bot_on = not _bot_on
		_bot_button.text = "Test character: " + ("On" if _bot_on else "Off")
		_bot_ask_button.visible = _bot_on
		test_bot_toggled.emit(_bot_on)
		_set_menu(false))
	_menu_col.add_child(_bot_button)
	_menu_col.move_child(_bot_button, _exit_button.get_index())
	_bot_ask_button = _button("Test character asks me", Color("#c2410c"), Vector2(0, 76))
	_bot_ask_button.visible = false
	_bot_ask_button.pressed.connect(func():
		test_bot_ask.emit()
		_set_menu(false))
	_menu_col.add_child(_bot_ask_button)
	_menu_col.move_child(_bot_ask_button, _exit_button.get_index())
	_menu_panel.offset_top = -300
	_menu_panel.offset_bottom = 300

# 11.3 - one button per map
func _build_travel() -> void:
	_travel_panel = PanelContainer.new()
	_travel_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_travel_panel.offset_left = -220
	_travel_panel.offset_right = 220
	_travel_panel.offset_top = -300
	_travel_panel.offset_bottom = 300
	_travel_panel.add_theme_stylebox_override("panel", _box(Color("#14171df5"), 24))
	_travel_panel.visible = false
	add_child(_travel_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	_travel_panel.add_child(col)
	for e in Maps.picker_maps():
		var b := _button(str(e["title"]), Color(str(e["color"])), Vector2(0, 76))
		b.pressed.connect(func():
			_set_menu(false)
			teleport_requested.emit(str(e["id"])))
		col.add_child(b)
	var back := _button("Back", Color("#3b4a6b"), Vector2(0, 76))
	back.pressed.connect(func(): _set_menu(true))
	col.add_child(back)

func _process(delta: float) -> void:
	if _log_timer > 0.0:
		_log_timer -= delta
		if _log_timer <= 0.0 and not _chat_bar.visible:
			_clear_log()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_set_menu(not _menu_panel.visible)
	if event is InputEventKey and event.pressed and event.keycode == KEY_ENTER and not _chat_bar.visible:
		_toggle_chat()

func _set_menu(open: bool) -> void:
	if _travel_panel:
		_travel_panel.visible = false
	_menu_panel.visible = open
	if open:
		_chat_bar.visible = false
	get_tree().paused = open
	paused_changed.emit(open)

func _toggle_chat() -> void:
	_chat_bar.visible = not _chat_bar.visible
	if _chat_bar.visible:
		_input.grab_focus()
	else:
		_input.release_focus()

func _send() -> void:
	var text := _input.text.strip_edges()
	_input.text = ""
	if text == "":
		return
	chat_sent.emit(text.substr(0, MAX_LEN))
	_input.grab_focus()   # keep typing

# Shows a line in the on-screen log; hides again after a while.
func add_line(who: String, text: String) -> void:
	var label := Label.new()
	label.text = "%s: %s" % [who, text]
	label.custom_minimum_size.x = 520
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	_log.add_child(label)
	while _log.get_child_count() > MAX_LINES:
		var old := _log.get_child(0)
		_log.remove_child(old)
		old.queue_free()
	_log_timer = SHOW_SECONDS

func _clear_log() -> void:
	for c in _log.get_children():
		c.queue_free()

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
	b.add_theme_font_size_override("font_size", 28)
	for state in ["normal", "hover"]:
		b.add_theme_stylebox_override(state, _box(color, 8))
	b.add_theme_stylebox_override("pressed", _box(color.darkened(0.25), 8))
	return b
