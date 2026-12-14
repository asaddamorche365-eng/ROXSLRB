extends RefCounted
# Map registry. THE ONE PLACE to list maps. The lobby picker and solo.gd read from here.
#
# Add a map = 1) put its files in res://maps/<id>/  (see maps/README.md)
#             2) add ONE entry below.
# Entry keys:
#   id      saved in Save "solo_map"
#   title   shown in the picker and in the map title
#   color   picker button colour
#   offset  11.3 (web layout, meadow = origin): 11.1: where this map's chunk sits in the one open world (maps build relative to their own origin)
#   radius  11.2: size of the chunk (m), used to load / free it
#   script  path of the map script (extends Node3D, has `const SPAWN := Vector3(...)`)
#   ground  (optional) colour under the horizon of the sky, default green
#   enabled (optional) false = hidden from the picker (map stays in the project)
#   zone    number 0..10 the server stores for a live map (Create Map sends it, Join reads it back).
#           Web zones 9 = Skate Plaza, 10 = Luxury Villa; Meadow/Sky Castle use the free web slots 0/1.

const LIST := [
	{"id": "meadow", "radius": 36.0, "offset": Vector3(0, 0, 0), "title": "Meadow", "color": "#2fae62", "script": "res://scripts/meadow.gd", "zone": 0},
	{"id": "sky_castle", "radius": 40.0, "offset": Vector3(-43, 29.2, -37), "title": "Sky Castle", "color": "#8b5cf6", "script": "res://scripts/sky_castle.gd", "ground": "#a9d8ff", "zone": 1},
	{"id": "villa", "radius": 34.0, "offset": Vector3(-43.5, 0.012, -59), "title": "Luxury Villa", "color": "#e8930c", "script": "res://scripts/villa.gd", "zone": 10},
	{"id": "skate_plaza", "radius": 30.0, "offset": Vector3(-10.6, 0.006, -147), "title": "Skate Plaza", "color": "#14b8a6", "script": "res://scripts/skate_plaza.gd", "zone": 9},
	{"id": "boom_park", "radius": 70.0, "offset": Vector3(-10.6, 0, -255), "title": "Boom Skate Park", "color": "#ef4444", "script": "res://maps/boom_park/boom_park.gd", "zone": 4},
	# Step 14: the rest of the web zones, reached on foot (not in the pickers)
	{"id": "sakura", "radius": 28.0, "offset": Vector3(62, 0, 6), "title": "Sakura Flower Park", "color": "#f472b6", "script": "res://scripts/zone.gd", "walk_only": true},
	{"id": "couple", "radius": 25.0, "offset": Vector3(58, 0, -57), "title": "Couple Park", "color": "#f43f5e", "script": "res://scripts/zone.gd", "walk_only": true},
	{"id": "carnival", "radius": 28.0, "offset": Vector3(140, 0, -30), "title": "Carnival & Ferris Wheel", "color": "#f59e0b", "script": "res://scripts/zone.gd", "walk_only": true},
	{"id": "stadium", "radius": 32.0, "offset": Vector3(142, 0, -150), "title": "City Sports Stadium", "color": "#22c55e", "script": "res://scripts/zone.gd", "walk_only": true},
	{"id": "campground", "radius": 32.0, "offset": Vector3(145, 0, -255), "title": "Pine Campgrounds", "color": "#166534", "script": "res://scripts/zone.gd", "walk_only": true},
	{"id": "downtown", "radius": 44.0, "offset": Vector3(-140, 0, -160), "title": "Mega Downtown City", "color": "#3b82f6", "script": "res://scripts/zone.gd", "walk_only": true},
	{"id": "suburbs", "radius": 30.0, "offset": Vector3(-135, 0, -35), "title": "Suburban Homes", "color": "#fb923c", "script": "res://scripts/zone.gd", "walk_only": true},
	{"id": "hoops", "radius": 17.0, "offset": Vector3(45, 0, -148), "title": "Hoops Court", "color": "#c2703d", "script": "res://scripts/zone.gd", "walk_only": true},
	{"id": "beach", "radius": 75.0, "offset": Vector3(0, 0, 112), "title": "Sunny Beach & Lighthouse", "color": "#eab308", "script": "res://scripts/zone.gd", "walk_only": true},
]

static func visible_maps() -> Array:
	return LIST.filter(func(e): return e.get("enabled", true))

# maps offered in the lobby / teleport / Create Map lists (the others are reached on foot)
static func picker_maps() -> Array:
	return visible_maps().filter(func(e): return not e.get("walk_only", false))

static func find(id: String) -> Dictionary:
	for e in LIST:
		if e["id"] == id:
			return e
	return LIST[0]

static func ground_color(entry: Dictionary) -> Color:
	return Color(str(entry.get("ground", "#8fc97c")))

static func offset_of(entry: Dictionary) -> Vector3:
	return entry.get("offset", Vector3.ZERO)

static func map_script(entry: Dictionary) -> GDScript:
	return load(str(entry["script"])) as GDScript

static func spawn_of(script: GDScript) -> Vector3:
	return script.get_script_constant_map().get("SPAWN", Vector3.ZERO)

# names of the web game zones that have no Godot map (shown for rooms made on the web)
const WEB_ZONES := ["Sakura Flower Park", "Mega Downtown City", "Carnival & Ferris Wheel", "City Sports Stadium",
	"Skate & Hoops Park", "Couple Park", "Pine Campgrounds", "Sunny Beach & Lighthouse", "Suburban Homes",
	"Skate Plaza", "Luxury Villa"]

# Godot map of a server zone, {} when the zone is a web-only map
static func by_zone(zone: int) -> Dictionary:
	for e in LIST:
		if int(e.get("zone", -1)) == zone:
			return e
	return {}

static func zone_name(zone: int) -> String:
	var e := by_zone(zone)
	if not e.is_empty():
		return str(e["title"])
	return WEB_ZONES[zone] if zone >= 0 and zone < WEB_ZONES.size() else "Map %d" % zone
