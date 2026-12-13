extends ColorRect
# Step 9.1 - Friends panel: add by username, answer incoming requests, cancel sent requests,
# remove friends, see who is online. Data = GET /api/lobby (friends / incoming / outgoing),
# actions = POST /api/friends/request | respond | remove (godot-plan/API.md).
# Joining a friend's map is wired in 9.3 (signal join_requested already here).

signal join_requested(room_id: String)
signal changed
signal closed

var list: VBoxContainer
var status: Label
var name_edit: LineEdit
var add_button: Button
var busy := false
var confirm_remove := ""   # username waiting for a second tap on Remove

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
	title.text = "Friends"
	title.add_theme_font_size_override("font_size", 38)
	box.add_child(title)

	var add_row := HBoxContainer.new()
	add_row.add_theme_constant_override("separation", 12)
	box.add_child(add_row)
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Friend's username"
	name_edit.max_length = 16
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.custom_minimum_size = Vector2(0, 64)
	name_edit.add_theme_font_size_override("font_size", 26)
	name_edit.text_submitted.connect(func(_t: String): _add_friend())
	add_row.add_child(name_edit)
	add_button = _button("Add", Color("#2f80ed"))
	add_button.custom_minimum_size = Vector2(130, 64)
	add_button.pressed.connect(_add_friend)
	add_row.add_child(add_button)

	status = Label.new()
	status.add_theme_font_size_override("font_size", 22)
	status.text = "Loading..."
	box.add_child(status)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 340)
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

func refresh_list(keep_message := false) -> void:
	if not keep_message:
		status.text = "Loading..."
	var r: Dictionary = await Net.request("GET", "/api/lobby")
	if not is_inside_tree():
		return
	if not r["ok"] or typeof(r["data"]) != TYPE_DICTIONARY:
		status.text = "Could not load friends (%d)" % int(r["code"])
		return
	show_data(r["data"], keep_message)
	changed.emit()

func show_data(data: Dictionary, keep_message := false) -> void:
	for c in list.get_children():
		c.queue_free()
	var incoming: Array = _arr(data.get("incoming"))
	var friends: Array = _arr(data.get("friends"))
	var outgoing: Array = _arr(data.get("outgoing"))
	if not incoming.is_empty():
		list.add_child(_header("Requests for you (%d)" % incoming.size()))
		for it in incoming:
			if it is Dictionary:
				list.add_child(_request_row(str(it.get("username", "?"))))
	var online := friends.filter(func(f): return f is Dictionary and bool(f.get("online", false))).size()
	list.add_child(_header("Friends  %d/%d online" % [online, friends.size()]))
	if friends.is_empty():
		list.add_child(_note("No friends yet. Type a username above and tap Add."))
	for f in friends:
		if f is Dictionary:
			list.add_child(_friend_row(f))
	if not outgoing.is_empty():
		list.add_child(_header("Sent requests (%d)" % outgoing.size()))
		for it in outgoing:
			if it is Dictionary:
				list.add_child(_sent_row(str(it.get("username", "?"))))
	if not keep_message:
		status.text = "%d friend%s" % [friends.size(), "" if friends.size() == 1 else "s"]

static func _arr(v: Variant) -> Array:
	return v if v is Array else []

# ---------- actions ----------

func _add_friend() -> void:
	var uname := name_edit.text.strip_edges()
	if uname == "":
		status.text = "Type a username first"
		return
	var r := await _call("/api/friends/request", {"username": uname})
	if r.is_empty():
		return
	name_edit.text = ""
	var shown := str(r.get("username", uname))
	status.text = ("You and %s are friends now!" % shown) if bool(r.get("accepted", false)) else ("Request sent to %s" % shown)
	refresh_list(true)

func _respond(uname: String, accept: bool) -> void:
	var r := await _call("/api/friends/respond", {"username": uname, "accept": accept})
	if r.is_empty():
		return
	status.text = ("%s is your friend now" % uname) if accept else ("Request from %s declined" % uname)
	refresh_list(true)

func _cancel(uname: String) -> void:
	# the server deletes a pending pair on respond(accept:false), whoever sent it
	var r := await _call("/api/friends/respond", {"username": uname, "accept": false})
	if r.is_empty():
		return
	status.text = "Request to %s cancelled" % uname
	refresh_list(true)

func _remove(uname: String) -> void:
	if confirm_remove != uname:
		confirm_remove = uname
		status.text = "Tap Remove again to unfriend %s" % uname
		return
	confirm_remove = ""
	var r := await _call("/api/friends/remove", {"username": uname})
	if r.is_empty():
		return
	status.text = "%s removed" % uname
	refresh_list(true)

# POST helper: returns the response dict, or {} after showing the server's error text
func _call(path: String, body: Dictionary) -> Dictionary:
	if busy:
		return {}
	busy = true
	var r: Dictionary = await Net.request("POST", path, body)
	busy = false
	if not is_inside_tree():
		return {}
	if not r["ok"]:
		var msg := ""
		if r["data"] is Dictionary and (r["data"] as Dictionary).get("error") is String:
			msg = r["data"]["error"]
		status.text = msg if msg != "" else "Request failed (%d)" % int(r["code"])
		return {}
	return r["data"] if r["data"] is Dictionary else {"ok": true}

# ---------- rows ----------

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

func _row_base() -> Array:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _box(Color("#0a162e"), 18, 14))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	row.add_child(h)
	return [row, h]

func _name_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 28)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	return l

func _small_button(text: String, c: Color) -> Button:
	var b := _button(text, c)
	b.custom_minimum_size = Vector2(120, 56)
	b.add_theme_font_size_override("font_size", 22)
	return b

func _request_row(uname: String) -> Control:
	var p := _row_base()
	var h: HBoxContainer = p[1]
	h.add_child(_name_label(uname))
	var yes := _small_button("Accept", Color("#27ae60"))
	yes.pressed.connect(_respond.bind(uname, true))
	h.add_child(yes)
	var no := _small_button("Decline", Color("#b03a48"))
	no.pressed.connect(_respond.bind(uname, false))
	h.add_child(no)
	return p[0]

func _sent_row(uname: String) -> Control:
	var p := _row_base()
	var h: HBoxContainer = p[1]
	var l := _name_label(uname + "  (waiting)")
	l.modulate = Color(1, 1, 1, 0.75)
	h.add_child(l)
	var cancel := _small_button("Cancel", Color("#3a4a6b"))
	cancel.pressed.connect(_cancel.bind(uname))
	h.add_child(cancel)
	return p[0]

func _friend_row(f: Dictionary) -> Control:
	var uname := str(f.get("username", "?"))
	var p := _row_base()
	var h: HBoxContainer = p[1]
	var is_online := bool(f.get("online", false))
	var dot := Label.new()
	dot.text = "●"
	dot.add_theme_font_size_override("font_size", 26)
	dot.modulate = Color("#3ddc84") if is_online else Color("#6b7690")
	h.add_child(dot)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(text)
	text.add_child(_name_label(uname))
	var info := Label.new()
	info.add_theme_font_size_override("font_size", 20)
	info.modulate = Color(1, 1, 1, 0.7)
	var room = f.get("room")
	if room is Dictionary:
		info.text = "In map \"%s\"  %d/%d" % [str(room.get("name", "Map")), int(room.get("players", 0)), int(room.get("max", 0))]
	elif is_online:
		info.text = "Online"
	else:
		info.text = _last_seen(float(f.get("lastSeen", 0)))
	text.add_child(info)
	if room is Dictionary:
		var join := _small_button("Join", Color("#27ae60"))
		join.disabled = true   # 9.3
		join.tooltip_text = "Coming in Step 9.3"
		join.pressed.connect(func(): join_requested.emit(str(room.get("id", ""))))
		h.add_child(join)
	var rm := _small_button("Remove", Color("#b03a48"))
	rm.pressed.connect(_remove.bind(uname))
	h.add_child(rm)
	return p[0]

static func _last_seen(ms: float) -> String:
	if ms <= 0:
		return "Offline"
	var mins := int((Time.get_unix_time_from_system() * 1000.0 - ms) / 60000.0)
	if mins < 1:
		return "Offline"
	if mins < 60:
		return "Last seen %d min ago" % mins
	if mins < 1440:
		return "Last seen %d h ago" % int(mins / 60)
	return "Last seen %d d ago" % int(mins / 1440)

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
