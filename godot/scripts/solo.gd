extends "res://scripts/world.gd"
# Step 6.1/6.2/7.1 - Solo Play. The lobby picks the map (Save "solo_map" = id from scripts/maps.gd)
# and opens scenes/solo.tscn. Maps are listed in scripts/maps.gd, nothing to change here for a new map.

const Maps := preload("res://scripts/maps.gd")

var entry := Maps.find(str(Save.get_value("solo_map", "meadow")))
var map_title := "Solo Play - " + str(entry["title"])

func _init() -> void:
	ground_color = Maps.ground_color(entry)   # e.g. no green below a floating island

func _build_map() -> void:
	var script := Maps.map_script(entry)
	spawn = Maps.spawn_of(script)
	add_child(script.new())

func _ready() -> void:
	super._ready()
	var ui := get_child(get_child_count() - 1)
	var title := Label.new()
	title.text = map_title
	title.add_theme_font_size_override("font_size", 26)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(-140, 14)
	if ui is CanvasLayer:
		ui.add_child(title)
