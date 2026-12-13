extends Control
# Step 3.2 - login / register. Same accounts as the web version (POST /api/login, /api/register, GET /api/me).

const NEXT_SCENE := "res://scenes/model_test.tscn"   # becomes res://scenes/lobby.tscn in Step 3.3

var user_edit: LineEdit
var pass_edit: LineEdit
var status: Label
var btn_login: Button
var btn_reg: Button

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#0b1020")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(560, 0)
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)

	var title := Label.new()
	title.text = "ROXSLOB"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 72)
	box.add_child(title)

	user_edit = _field("Username", false)
	box.add_child(user_edit)
	pass_edit = _field("Password", true)
	box.add_child(pass_edit)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	btn_login = _button("Log in")
	btn_login.pressed.connect(_submit.bind("/api/login"))
	row.add_child(btn_login)
	btn_reg = _button("Create account")
	btn_reg.pressed.connect(_submit.bind("/api/register"))
	row.add_child(btn_reg)

	status = Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_font_size_override("font_size", 26)
	box.add_child(status)

	add_child(preload("res://scripts/updater.gd").new())
	_try_saved_login()

func _field(hint: String, secret: bool) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = hint
	e.secret = secret
	e.custom_minimum_size = Vector2(0, 76)
	e.add_theme_font_size_override("font_size", 32)
	e.max_length = 72
	return e

func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 80)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 30)
	return b

func _busy(on: bool, msg: String = "") -> void:
	btn_login.disabled = on
	btn_reg.disabled = on
	status.text = msg

func _try_saved_login() -> void:
	user_edit.text = str(Save.get_value("username", ""))
	if Net.token == "":
		return
	_busy(true, "Signing in...")
	var r: Dictionary = await Net.request("GET", "/api/me")
	if r["ok"]:
		_done(r["data"]["user"])
	else:
		if r["code"] == 401:
			Net.set_token("")
		_busy(false, "" if r["code"] == 401 else "No connection. Check internet and try again.")

func _submit(path: String) -> void:
	var u := user_edit.text.strip_edges()
	var p := pass_edit.text
	if u == "" or p == "":
		status.text = "Type username and password."
		return
	_busy(true, "Please wait...")
	var r: Dictionary = await Net.request("POST", path, {"username": u, "password": p})
	if r["ok"] and typeof(r["data"]) == TYPE_DICTIONARY and r["data"].has("token"):
		Net.set_token(r["data"]["token"])
		Save.set_value("username", r["data"]["user"]["username"])
		_done(r["data"]["user"])
		return
	var msg := "No connection. Check internet and try again."
	if r["code"] != 0 and typeof(r["data"]) == TYPE_DICTIONARY and r["data"].has("error"):
		msg = str(r["data"]["error"])
	_busy(false, msg)

func _done(user: Dictionary) -> void:
	Save.set_value("user", user)
	get_tree().change_scene_to_file(NEXT_SCENE)
