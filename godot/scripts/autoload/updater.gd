extends CanvasLayer
# Auto update (MEMOO moto): autoload, tai scene bodlaleo thake. App khulle, app e fire ashle ar
# protiti 10 minute e version.json check; notun build thakle popup > Update > download > Install.

var plugin: Object
var info := {}
var check_http: HTTPRequest
var dl_http: HTTPRequest
var dim: ColorRect
var message: Label
var bar: ProgressBar
var later_btn: Button
var ok_btn: Button
var later_code := 0
var last_check := 0
var downloading := false
var downloaded := false
var need_permission := false

const APK := "user://auto_update.apk"

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	if not Engine.has_singleton("RoxUpdater"):
		return
	plugin = Engine.get_singleton("RoxUpdater")
	check_http = HTTPRequest.new()
	check_http.timeout = 20.0
	add_child(check_http)
	check_http.request_completed.connect(_on_version)
	dl_http = HTTPRequest.new()
	dl_http.download_file = APK
	add_child(dl_http)
	dl_http.request_completed.connect(_on_downloaded)
	var timer := Timer.new()
	timer.wait_time = 600.0
	timer.autostart = true
	timer.timeout.connect(_check)
	add_child(timer)
	_check()

func _notification(what: int) -> void:
	if what != NOTIFICATION_APPLICATION_RESUMED or plugin == null:
		return
	if need_permission and plugin.canInstall():
		need_permission = false
		_press()
	elif Time.get_ticks_msec() - last_check > 60000:
		_check()

func _check() -> void:
	if downloading or downloaded or check_http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	last_check = Time.get_ticks_msec()
	check_http.request(Config.UPDATE_URL + "?t=" + str(Time.get_unix_time_from_system()), ["Cache-Control: no-cache"])

func _on_version(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("versionCode") or not parsed.has("url"):
		return
	var remote := int(parsed["versionCode"])
	if remote <= int(plugin.getVersionCode()) or remote == later_code or downloading:
		return
	info = parsed
	_show()

func _show() -> void:
	if dim == null:
		_build()
	var notes := str(info.get("notes", ""))
	message.text = "New version: %s\n%s" % [str(info.get("versionName", "")), notes]
	ok_btn.text = "Install" if downloaded else "Update"
	dim.visible = true

func _build() -> void:
	dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#112242")
	style.set_corner_radius_all(28)
	style.set_content_margin_all(32)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 600
	col.add_theme_constant_override("separation", 20)
	panel.add_child(col)
	message = Label.new()
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.x = 600
	message.add_theme_font_size_override("font_size", 30)
	col.add_child(message)
	bar = ProgressBar.new()
	bar.custom_minimum_size.y = 36
	bar.visible = false
	col.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	col.add_child(row)
	later_btn = _button(row, "Later")
	later_btn.pressed.connect(func():
		later_code = int(info["versionCode"])
		dim.visible = false)
	ok_btn = _button(row, "Update")
	ok_btn.pressed.connect(_press)

func _button(parent: Node, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 80
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 30)
	parent.add_child(b)
	return b

func _press() -> void:
	if not plugin.canInstall():
		need_permission = true
		message.text = "Turn on \"Allow from this source\" for ROXSLOB, then come back."
		plugin.openInstallSettings()
		return
	if downloaded:
		var err := str(plugin.installApk(ProjectSettings.globalize_path(APK)))
		if err != "":
			message.text = "Could not open the installer:\n" + err
		return
	if downloading:
		return
	if dl_http.request(str(info["url"])) != OK:
		message.text = "Download could not start. Try again."
		return
	downloading = true
	ok_btn.disabled = true
	later_btn.disabled = true
	bar.value = 0
	bar.visible = true
	message.text = "Downloading update..."
	set_process(true)

func _process(_d: float) -> void:
	var total := dl_http.get_body_size()
	if total > 0:
		bar.value = 100.0 * dl_http.get_downloaded_bytes() / total

func _on_downloaded(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	set_process(false)
	downloading = false
	ok_btn.disabled = false
	later_btn.disabled = false
	bar.visible = false
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		message.text = "Download failed (%d / %d). Try again." % [result, code]
		return
	downloaded = true
	_show()
	_press()
