extends Node
# In-app update: checks version.json on GitHub, asks, downloads the APK inside the app, opens the system installer.

const VERSION_URL := Config.UPDATE_URL

var plugin: Object
var info: Dictionary
var http: HTTPRequest
var dialog: ConfirmationDialog
var bar: ProgressBar
var layer: CanvasLayer

func _ready() -> void:
	if not OS.has_feature("android") or not Engine.has_singleton("RoxUpdater"):
		return
	plugin = Engine.get_singleton("RoxUpdater")
	layer = CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	http = HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(_on_version)
	http.request(VERSION_URL + "?t=" + str(Time.get_unix_time_from_system()), ["Cache-Control: no-cache"])

func _on_version(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	http.request_completed.disconnect(_on_version)
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("versionCode") or not parsed.has("url"):
		return
	info = parsed
	if int(info["versionCode"]) <= int(plugin.getVersionCode()):
		return
	dialog = ConfirmationDialog.new()
	dialog.title = "New version available"
	dialog.dialog_text = "%s\n\nUpdate now? The app downloads the new version and installs it over this one." % str(info.get("versionName", ""))
	dialog.ok_button_text = "Update"
	dialog.cancel_button_text = "Later"
	dialog.confirmed.connect(_start)
	layer.add_child(dialog)
	dialog.popup_centered(Vector2i(640, 300))

func _start() -> void:
	if not plugin.canInstall():
		var d := AcceptDialog.new()
		d.title = "Allow installs"
		d.dialog_text = "Turn on \"Allow from this source\" for this app, then come back and open the app again."
		d.confirmed.connect(plugin.openInstallSettings)
		layer.add_child(d)
		d.popup_centered(Vector2i(640, 300))
		return
	bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(600, 40)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	layer.add_child(bar)
	http.download_file = "user://update.apk"
	http.request_completed.connect(_on_downloaded)
	http.request(info["url"])
	set_process(true)

func _process(_d: float) -> void:
	if bar and http:
		var total := http.get_body_size()
		if total > 0:
			bar.value = 100.0 * http.get_downloaded_bytes() / total

func _on_downloaded(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	set_process(false)
	if bar:
		bar.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		var d := AcceptDialog.new()
		d.dialog_text = "Update download failed (%d / %d)." % [result, code]
		layer.add_child(d)
		d.popup_centered(Vector2i(640, 240))
		return
	var err := str(plugin.installApk(ProjectSettings.globalize_path("user://update.apk")))
	if err != "":
		var e := AcceptDialog.new()
		e.dialog_text = "Could not open the installer:\n" + err
		layer.add_child(e)
		e.popup_centered(Vector2i(800, 360))
