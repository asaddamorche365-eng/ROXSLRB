extends CanvasLayer
# 10.2 - loading screen between scenes. Use Loader.go(path) instead of change_scene_to_file:
# the cover is drawn first, then the new scene builds its map behind it, then the cover fades out.

var cover: ColorRect
var bar: Label
var wanted := ""
var busy := false

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	cover = ColorRect.new()
	cover.color = Color("#3fa9f5")
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.visible = false
	add_child(cover)
	bar = Label.new()
	bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_theme_font_size_override("font_size", 44)
	bar.add_theme_constant_override("outline_size", 10)
	bar.add_theme_color_override("font_outline_color", Color("#0a162e"))
	cover.add_child(bar)

func go(path: String) -> void:
	wanted = path
	if busy:
		return   # the running loop picks up the newest path
	busy = true
	bar.text = "ROXSLOB\nLoading..."
	cover.modulate.a = 1.0
	cover.visible = true
	while wanted != "":
		var next := wanted
		wanted = ""
		await _frames(2)   # let the cover reach the screen before the heavy work
		var old := get_tree().current_scene
		if get_tree().change_scene_to_file(next) != OK:
			continue
		while get_tree().current_scene == null or get_tree().current_scene == old:
			await get_tree().process_frame
		await _frames(3)   # first frames upload meshes and shaders
	var fade := create_tween()
	fade.tween_property(cover, "modulate:a", 0.0, 0.25)
	await fade.finished
	cover.visible = false
	busy = false
	if wanted != "":   # asked for while fading
		go(wanted)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
