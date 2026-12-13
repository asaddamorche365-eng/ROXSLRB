extends ColorRect
# Update page (opened from Settings > Check for updates): shows the installed and the latest
# version, checks GitHub release "godot-latest" (version.json), downloads the APK in the app and
# opens the Android installer. Every step writes what happened into the status line.

const VERSION_URL := Config.UPDATE_URL

var plugin: Object = null
var info := {}
var check_http: HTTPRequest
var dl_http: HTTPRequest
var installed_label: Label
var latest_label: Label
var status: Label
var bar: ProgressBar
var check_btn: Button
var install_btn: Button
var downloading := false

func _ready() -> void:
	color = Color(0, 0, 0, 0.6)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if OS.has_feature("android") and Engine.has_singleton("RoxUpdater"):
		plugin = Engine.get_singleton("RoxUpdater")
	check_http = HTTPRequest.new()
	add_child(check_http)
	check_http.request_completed.connect(_on_checked)
	dl_http = HTTPRequest.new()
	dl_http.download_file = "user://update.apk"
	add_child(dl_http)
	dl_http.request_completed.connect(_on_downloaded)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 0)
	panel.add_theme_stylebox_override("panel", _box(Color("#112242"), 32))
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	panel.add_child(col)
	col.add_child(_label("App update", 40))
	installed_label = _label(_installed_text(), 28)
	col.add_child(installed_label)
	latest_label = _label("Latest: not checked yet", 28)
	col.add_child(latest_label)
	status = _label("", 26)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.x = 556
	col.add_child(status)
	bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 36)
	bar.visible = false
	col.add_child(bar)
	check_btn = _button("Check for updates", Color("#2b6f9e"))
	check_btn.pressed.connect(_check)
	col.add_child(check_btn)
	install_btn = _button("Download and install", Color("#2e9e5b"))
	install_btn.visible = false
	install_btn.pressed.connect(_install)
	col.add_child(install_btn)
	var close := _button("Close", Color("#3b4a6b"))
	close.pressed.connect(queue_free)
	col.add_child(close)
	_check()

func _installed_text() -> String:
	var ver := str(ProjectSettings.get_setting("application/config/version", "?"))
	if plugin:
		return "Installed: v%s (build %d)" % [ver, int(plugin.getVersionCode())]
	return "Installed: v%s (computer)" % ver

func _check() -> void:
	if plugin == null:
		status.text = "Updates only work on the Android app."
		return
	if downloading:
		return
	install_btn.visible = false
	check_btn.disabled = true
	status.text = "Checking..."
	var err := check_http.request(VERSION_URL + "?t=" + str(Time.get_unix_time_from_system()), ["Cache-Control: no-cache"])
	if err != OK:
		check_btn.disabled = false
		status.text = "Could not start the check (error %d). Is the internet on?" % err

func _on_checked(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	check_btn.disabled = false
	if result != HTTPRequest.RESULT_SUCCESS:
		status.text = "No connection to the update server (error %d)." % result
		return
	if code != 200:
		status.text = "Update server answered %d. Try again in a minute." % code
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("versionCode") or not parsed.has("url"):
		status.text = "The update file is not readable."
		return
	info = parsed
	latest_label.text = "Latest: v%s (build %d)" % [str(info.get("versionName", "?")), int(info["versionCode"])]
	if int(info["versionCode"]) > int(plugin.getVersionCode()):
		status.text = "A new version is ready. Tap Download and install."
		install_btn.visible = true
	else:
		status.text = "You already have the latest version."

func _install() -> void:
	if downloading or info.is_empty():
		return
	if not plugin.canInstall():
		status.text = "Allow installs from this app in the Android screen that opens, then come back and tap Download and install again."
		plugin.openInstallSettings()
		return
	downloading = true
	check_btn.disabled = true
	install_btn.disabled = true
	bar.value = 0
	bar.visible = true
	status.text = "Downloading..."
	var err := dl_http.request(str(info["url"]))
	if err != OK:
		_download_failed("could not start (error %d)" % err)

func _process(_d: float) -> void:
	if downloading:
		var total := dl_http.get_body_size()
		var got := dl_http.get_downloaded_bytes()
		if total > 0:
			bar.value = 100.0 * got / total
			status.text = "Downloading... %d%% (%.1f MB)" % [int(bar.value), got / 1048576.0]
		else:
			status.text = "Downloading... %.1f MB" % (got / 1048576.0)

func _on_downloaded(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_download_failed("error %d / HTTP %d" % [result, code])
		return
	downloading = false
	bar.visible = false
	check_btn.disabled = false
	install_btn.disabled = false
	status.text = "Downloaded. The Android installer opens now - tap Install."
	var err := str(plugin.installApk(ProjectSettings.globalize_path("user://update.apk")))
	if err != "":
		status.text = "Could not open the installer: " + err

func _download_failed(why: String) -> void:
	downloading = false
	bar.visible = false
	check_btn.disabled = false
	install_btn.disabled = false
	status.text = "Download failed: %s. Tap Download and install to try again." % why

func _box(color: Color, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(20)
	s.set_content_margin_all(pad)
	return s

func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	return l

func _button(text: String, color: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 76)
	b.add_theme_font_size_override("font_size", 30)
	for state in ["normal", "hover"]:
		b.add_theme_stylebox_override(state, _box(color, 8))
	b.add_theme_stylebox_override("pressed", _box(color.darkened(0.25), 8))
	return b
