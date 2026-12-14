extends "res://scripts/world.gd"
# Step 6.1/6.2/7.1 - Solo Play. The lobby picks the map (Save "solo_map" = id from scripts/maps.gd)
# and opens scenes/solo.tscn. Maps are listed in scripts/maps.gd, nothing to change here for a new map.

const Maps := preload("res://scripts/maps.gd")
const Streamer := preload("res://scripts/streamer.gd")
const Roads := preload("res://scripts/roads.gd")
const Grass := preload("res://scripts/grass.gd")
const Landscape := preload("res://scripts/landscape.gd")

var live_mode := Live.is_active() and not Live.room_info.is_empty()   # 9.3: opened by Join/Create Map
var entry := _pick_entry()
var map_title := _make_title()

# Live map: the server room's zone decides the map (web-only zones fall back to the first map).
# Solo Play: the lobby picker's choice.
static func _pick_entry() -> Dictionary:
	if Live.is_active() and not Live.room_info.is_empty():
		var e := Maps.by_zone(int(Live.room_info.get("zone", 0)))
		return e if not e.is_empty() else Maps.LIST[0]
	return Maps.find(str(Save.get_value("solo_map", "meadow")))

func _make_title() -> String:
	if live_mode:
		return "%s  (code %s)" % [str(Live.room_info.get("name", "Live map")), Live.room_id]
	return "Solo Play - Open World"

# 11.1 - one open world: every map is a chunk at its own offset, under one sky and one sun, over one
# shared ground. The picked / joined map only decides where I start.
# 11.2 - streamer.gd builds the chunks near me and frees the far ones.
var streamer: Node

func _build_map() -> void:
	_shared_ground()
	streamer = Streamer.new()
	streamer.world = self
	var start: Node3D = streamer.ensure(entry)   # the floor must exist before the player appears
	spawn = start.position + Maps.spawn_of(start.get_script())
	add_child(streamer)
	add_child(Roads.new())
	var land := Landscape.new()
	add_child(land)
	land.setup(self, GROUND)

# Just under the maps' own floors (their tops are at y = 0).
const GROUND := Rect2(-200, -340, 400, 520)   # x, z
# 13.2: Boom Park has a bowl that goes below y = 0, so the shared ground is open under it
const BOWL := Rect2(-2.6, -241.0, 13.5, 6.5)

func _shared_ground() -> void:
	var g := GROUND
	var h := BOWL
	for r: Rect2 in [Rect2(g.position.x, g.position.y, g.size.x, h.position.y - g.position.y),
			Rect2(g.position.x, h.end.y, g.size.x, g.end.y - h.end.y),
			Rect2(g.position.x, h.position.y, h.position.x - g.position.x, h.size.y),
			Rect2(h.end.x, h.position.y, g.end.x - h.end.x, h.size.y)]:
		var c := r.get_center()
		_block(Vector3(r.size.x, 1, r.size.y), Vector3(c.x, -0.53, c.y), Color("#426b24"), Grass.ground_material())
	var mid := g.get_center()
	for side in [-1, 1]:   # invisible walls round the whole world only
		_block(Vector3(1, 90, g.size.y), Vector3(mid.x + side * (g.size.x + 1) / 2.0, 45, mid.y), Color.TRANSPARENT)
		_block(Vector3(g.size.x, 90, 1), Vector3(mid.x, 45, mid.y + side * (g.size.y + 1) / 2.0), Color.TRANSPARENT)

# 11.5 / 13.2 - steeper floors only inside a skate map (ramps are up to about 56 degrees). One place
# decides, so two loaded maps cannot overwrite each other.
func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	var steep := false
	for chunk in streamer.chunks.values():
		if chunk.has_method("is_steep") and chunk.is_steep(player.global_position):
			steep = true
	player.floor_max_angle = deg_to_rad(56.0 if steep else 45.0)

# 11.3 - jump to a map from the pause menu
func teleport(id: String) -> void:
	var e := Maps.find(id)
	var chunk: Node3D = streamer.ensure(e)
	if not player.is_physics_processing():
		map_menu.add_line("Teleport", "Get off the dragon first")
		return
	for child in get_children():
		if child.has_method("nearest_free"):   # sitting.gd
			child.stand()
	player.position = chunk.position + Maps.spawn_of(chunk.get_script())
	player.velocity = Vector3.ZERO
	camera.snap()

func _ready() -> void:
	super._ready()
	map_menu.teleport_requested.connect(teleport)
	var ui: Node = null   # the HUD layer (other nodes, e.g. a test bot, may be added after it)
	for c in get_children():
		if c is CanvasLayer:
			ui = c
	var title := Label.new()
	title.text = map_title
	title.add_theme_font_size_override("font_size", 26)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(-140, 14)
	if ui is CanvasLayer:
		ui.add_child(title)
		var hint := Label.new()
		hint.add_theme_font_size_override("font_size", 30)
		hint.add_theme_constant_override("outline_size", 8)
		hint.add_theme_color_override("font_outline_color", Color("#0a162e"))
		hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
		hint.visible = false
		ui.add_child(hint)
		streamer.hint = hint
		if live_mode:
			Live.closed.connect(_on_live_closed.bind(ui))

# Kicked / map closed / connection lost: say why, then back to the lobby (1000 = I left myself).
func _on_live_closed(code: int, reason: String, ui: Node) -> void:
	if code == 1000 or not is_inside_tree():
		return
	var msg := reason if reason != "" else "Disconnected (%d)" % code
	if code == 4001:
		msg = "You opened this map on another device"
	var l := Label.new()
	l.text = msg + "\nBack to the lobby..."
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 30)
	l.add_theme_stylebox_override("normal", _banner_box())
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.grow_vertical = Control.GROW_DIRECTION_BOTH
	ui.add_child(l)
	await get_tree().create_timer(2.5).timeout
	if is_inside_tree():
		Loader.go("res://scenes/lobby.tscn")

func _banner_box() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#0a162eee")
	s.set_corner_radius_all(18)
	s.set_content_margin_all(24)
	return s
