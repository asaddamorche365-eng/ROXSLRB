extends RefCounted
# Map registry. THE ONE PLACE to list maps. The lobby picker and solo.gd read from here.
#
# Add a map = 1) put its files in res://maps/<id>/  (see maps/README.md)
#             2) add ONE entry below.
# Entry keys:
#   id      saved in Save "solo_map"
#   title   shown in the picker and in the map title
#   color   picker button colour
#   script  path of the map script (extends Node3D, has `const SPAWN := Vector3(...)`)
#   ground  (optional) colour under the horizon of the sky, default green
#   enabled (optional) false = hidden from the picker (map stays in the project)

const LIST := [
	{"id": "meadow", "title": "Meadow", "color": "#2fae62", "script": "res://scripts/meadow.gd"},
	{"id": "sky_castle", "title": "Sky Castle", "color": "#8b5cf6", "script": "res://scripts/sky_castle.gd", "ground": "#a9d8ff"},
	{"id": "villa", "title": "Luxury Villa", "color": "#e8930c", "script": "res://scripts/villa.gd"},
	{"id": "skate_plaza", "title": "Skate Plaza", "color": "#14b8a6", "script": "res://scripts/skate_plaza.gd"},
	{"id": "boom_park", "title": "Boom Skate Park", "color": "#ef4444", "script": "res://maps/boom_park/boom_park.gd", "enabled": false},   # PLAN.md Step 11
]

static func visible_maps() -> Array:
	return LIST.filter(func(e): return e.get("enabled", true))

static func find(id: String) -> Dictionary:
	for e in LIST:
		if e["id"] == id:
			return e
	return LIST[0]

static func ground_color(entry: Dictionary) -> Color:
	return Color(str(entry.get("ground", "#8fc97c")))

static func map_script(entry: Dictionary) -> GDScript:
	return load(str(entry["script"])) as GDScript

static func spawn_of(script: GDScript) -> Vector3:
	return script.get_script_constant_map().get("SPAWN", Vector3.ZERO)
