extends "res://scripts/world.gd"
# Step 6.1/6.2/7.1/7.3 - Solo Play. The lobby picks the map (Save "solo_map": meadow | sky_castle | villa | skate_plaza)
# and opens scenes/solo.tscn.

const Meadow := preload("res://scripts/meadow.gd")
const SkyCastle := preload("res://scripts/sky_castle.gd")
const Villa := preload("res://scripts/villa.gd")
const SkatePlaza := preload("res://scripts/skate_plaza.gd")

var map_title := "Solo Play - Meadow"

func _init() -> void:
	if str(Save.get_value("solo_map", "meadow")) == "sky_castle":
		ground_color = Color("#a9d8ff")   # no green below a floating island

func _build_map() -> void:
	var which := str(Save.get_value("solo_map", "meadow"))
	if which == "sky_castle":
		map_title = "Solo Play - Sky Castle"
		spawn = SkyCastle.SPAWN
		add_child(SkyCastle.new())
	elif which == "villa":
		map_title = "Solo Play - Luxury Villa"
		spawn = Villa.SPAWN
		add_child(Villa.new())
	elif which == "skate_plaza":
		map_title = "Solo Play - Skate Plaza"
		spawn = SkatePlaza.SPAWN
		add_child(SkatePlaza.new())
	else:
		spawn = Meadow.SPAWN
		add_child(Meadow.new())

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
