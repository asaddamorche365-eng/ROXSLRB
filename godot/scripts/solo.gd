extends "res://scripts/world.gd"
# Step 6.1/6.2 - Solo Play: the Meadow map. Lobby "Solo Play" opens scenes/solo.tscn.

const Meadow := preload("res://scripts/meadow.gd")
const MAP_TITLE := "Solo Play - Meadow"

func _build_map() -> void:
	spawn = Meadow.SPAWN
	add_child(Meadow.new())

func _ready() -> void:
	super._ready()
	var ui := get_child(get_child_count() - 1)
	var title := Label.new()
	title.text = MAP_TITLE
	title.add_theme_font_size_override("font_size", 26)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(-140, 14)
	if ui is CanvasLayer:
		ui.add_child(title)
