extends "res://scripts/world.gd"
# Step 6.1 - Solo Play entry. Lobby "Solo Play" opens scenes/solo.tscn.
# For now it reuses the test ground; 6.2 swaps the content for the Meadow map.

const MAP_TITLE := "Solo Play"

func _ready() -> void:
	super._ready()
	var ui := get_child(get_child_count() - 1)
	var title := Label.new()
	title.text = MAP_TITLE
	title.add_theme_font_size_override("font_size", 26)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(-60, 14)
	if ui is CanvasLayer:
		ui.add_child(title)
