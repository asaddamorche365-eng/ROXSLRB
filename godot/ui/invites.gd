extends ColorRect
# Step 9.2 - Invites panel.
# Receive: invites from GET /api/lobby (room, name, zone, players, max, from) with Join / Dismiss
#   (POST /api/invites/dismiss {room}). Join is wired in 9.3 (signal join_requested already here).
# Send: pick one of MY maps (GET /api/rooms, mine=true) and one friend (GET /api/lobby),
#   POST /api/rooms/:id/invite {username}  (friends only, server checks).

signal join_requested(room_id: String)
signal changed
signal closed

const ZONES := ["Sakura Flower Park", "Mega Downtown City", "Carnival & Ferris Wheel", "City Sports Stadium",
	"Skate & Hoops Park", "Couple Park", "Pine Campgrounds", "Sunny Beach & Lighthouse", "Suburban Homes",
	"Skate Plaza", "Luxury Villa"]

var list: VBoxContainer
var status: Label
var map_pick: OptionButton
var friend_pick: OptionButton
var send_button: Button
var my_rooms: Array = []
var friend_names: Array = []
var busy := false

func _ready() -> void:
	color = Color(0, 0, 0, 0.55)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 0)
	panel.add_theme_stylebox_override("panel", _box(Color("#112242"), 28, 24))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Invites"
	title.add_theme_font_size_override("font_size", 38)
	box.add_child(title)
	status = Label.new()
	status.add_theme_font_size_override("font_size", 22)
	status.text = "Loading..."
	box.add_child(status)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 220)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)

	box.add_child(_header("Invite a friend to my map"))
	var send_row := HBoxContainer.new()
	send_row.add_theme_constant_override("separation", 10)
	box.add_child(send_row)
	map_pick = _picker("My map")
	send_row.add_child(map_pick)
	friend_pick = _picker("Friend")
	send_row.add_child(friend_pick)
	send_button = _button("Send", Color("#e8930c"))
	send_button.custom_minimum_size = Vector2(130, 60)
	send_button.pressed.connect(_send)
	send_row.add_child(send_button)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	box.add_child(buttons)
	var refresh := _button("Refresh", Color("#2b73a3"))
	refresh.pressed.connect(refresh_all)
	buttons.add_child(refresh)
	var close := _button("Close", Color("#3a4a6b"))
	close.pressed.connect(func():
		closed.emit()
		queue_free())
	buttons.add_child(close)
	refresh_all()

func refresh_all(keep_message := false) -> void:
	if not keep_message:
		status.text = "Loading..."
	var lobby: Dictionary = await Net.request("GET", "/api/lobby")
	if not is_inside_tree():
		return
	if not lobby["ok"] or typeof(lobby["data"]) != TYPE_DICTIONARY:
		status.text = "Could not load invites (%d)" % int(lobby["code"])
		return
	var rooms: Dictionary = await Net.request("GET", "/api/rooms")
	if not is_inside_tree():
		return
	var mine: Array = []
	if rooms["ok"]:
		var arr: Array = _arr(rooms["data"]) if rooms["data"] is Array else _arr((rooms["data"] as Dictionary).get("rooms") if rooms["data"] is Dictionary else null)
		mine = arr.filter(func(r): return r is Dictionary and bool(r.get("mine", false)))
	show_data(lobby["data"], mine, keep_message)
	changed.emit()

func show_data(data: Dictionary, mine: Array, keep_message := false) -> void:
	for c in list.get_children():
		c.queue_free()
	var invites: Array = _arr(data.get("invites"))
	if invites.is_empty():
		list.add_child(_note("No invites right now."))
	for inv in invites:
		if inv is Dictionary:
			list.add_child(_invite_row(inv))
	# send section
	my_rooms = mine
	map_pick.clear()
	for r in mine:
		map_pick.add_item("%s (%s)" % [str(r.get("name", "Map")), str(r.get("id", ""))])
	friend_names.clear()
	friend_pick.clear()
	for f in _arr(data.get("friends")):
		if f is Dictionary:
			friend_names.append(str(f.get("username", "")))
			friend_pick.add_item(str(f.get("username", "")) + ("  ●" if bool(f.get("online", false)) else ""))
	send_button.disabled = mine.is_empty() or friend_names.is_empty()
	if not keep_message:
		if mine.is_empty():
			status.text = "%d invite%s  •  create a map (9.3) to invite friends" % [invites.size(), "" if invites.size() == 1 else "s"]
		elif friend_names.is_empty():
			status.text = "%d invite%s  •  add friends first to invite them" % [invites.size(), "" if invites.size() == 1 else "s"]
		else:
			status.text = "%d invite%s" % [invites.size(), "" if invites.size() == 1 else "s"]

static func _arr(v: Variant) -> Array:
	return v if v is Array else []

# ---------- actions ----------

func _send() -> void:
	if busy or my_rooms.is_empty() or friend_names.is_empty():
		return
	var room: Dictionary = my_rooms[clampi(map_pick.selected, 0, my_rooms.size() - 1)]
	var uname: String = friend_names[clampi(friend_pick.selected, 0, friend_names.size() - 1)]
	busy = true
	var r: Dictionary = await Net.request("POST", "/api/rooms/%s/invite" % str(room.get("id", "")), {"username": uname})
	busy = false
	if not is_inside_tree():
		return
	if not r["ok"]:
		status.text = _error_text(r)
		return
	status.text = "Invite sent to %s" % uname

func _dismiss(room_id: String) -> void:
	if busy:
		return
	busy = true
	var r: Dictionary = await Net.request("POST", "/api/invites/dismiss", {"room": room_id})
	busy = false
	if not is_inside_tree():
		return
	if not r["ok"]:
		status.text = _error_text(r)
		return
	status.text = "Invite dismissed"
	refresh_all(true)

static func _error_text(r: Dictionary) -> String:
	if r["data"] is Dictionary and (r["data"] as Dictionary).get("error") is String:
		return r["data"]["error"]
	return "Request failed (%d)" % int(r["code"])

# ---------- rows ----------

func _invite_row(inv: Dictionary) -> Control:
	var room_id := str(inv.get("room", ""))
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _box(Color("#0a162e"), 18, 14))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	row.add_child(h)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(text)
	var name_l := Label.new()
	name_l.text = "%s invited you" % str(inv.get("from", "?"))
	name_l.add_theme_font_size_override("font_size", 28)
	name_l.clip_text = true
	text.add_child(name_l)
	var zone := int(inv.get("zone", 0))
	var info := Label.new()
	info.text = "%s  •  %s  •  %s  •  %d/%d" % [str(inv.get("name", "Map")), ZONES[zone] if zone >= 0 and zone < ZONES.size() else "Map %d" % zone,
		_ago(float(inv.get("at", 0))), int(inv.get("players", 0)), int(inv.get("max", 0))]
	info.add_theme_font_size_override("font_size", 20)
	info.modulate = Color(1, 1, 1, 0.7)
	info.clip_text = true
	text.add_child(info)
	var join := _small_button("Join", Color("#27ae60"))
	join.disabled = true   # 9.3
	join.tooltip_text = "Coming in Step 9.3"
	join.pressed.connect(func(): join_requested.emit(room_id))
	h.add_child(join)
	var no := _small_button("Dismiss", Color("#3a4a6b"))
	no.pressed.connect(_dismiss.bind(room_id))
	h.add_child(no)
	return row

static func _ago(ms: float) -> String:
	if ms <= 0:
		return ""
	var mins := int((Time.get_unix_time_from_system() * 1000.0 - ms) / 60000.0)
	if mins < 1:
		return "just now"
	if mins < 60:
		return "%d min ago" % mins
	return "%d h ago" % int(mins / 60)

func _header(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 24)
	l.modulate = Color("#9ec9ff")
	return l

func _note(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 22)
	l.modulate = Color(1, 1, 1, 0.65)
	return l

func _picker(hint: String) -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.custom_minimum_size = Vector2(0, 60)
	o.add_theme_font_size_override("font_size", 22)
	o.tooltip_text = hint
	return o

func _small_button(text: String, c: Color) -> Button:
	var b := _button(text, c)
	b.custom_minimum_size = Vector2(120, 56)
	b.add_theme_font_size_override("font_size", 22)
	return b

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
