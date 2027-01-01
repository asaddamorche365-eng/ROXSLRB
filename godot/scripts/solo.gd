extends "res://scripts/world.gd"
# Step 6.1/6.2/7.1 - Solo Play. The lobby picks the map (Save "solo_map" = id from scripts/maps.gd)
# and opens scenes/solo.tscn. Maps are listed in scripts/maps.gd, nothing to change here for a new map.

const Maps := preload("res://scripts/maps.gd")
const Streamer := preload("res://scripts/streamer.gd")
const Roads := preload("res://scripts/roads.gd")
const Grass := preload("res://scripts/grass.gd")
const Landscape := preload("res://scripts/landscape.gd")
const SnowBase := preload("res://scripts/snow_base.gd")
const Wilderness := preload("res://scripts/wilderness.gd")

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
	streamer = Streamer.new()
	streamer.world = self
	if entry.get("separate", false):   # its own map: no open world around it
		streamer.only = str(entry["id"])
		var own: Node3D = streamer.ensure(entry)
		spawn = own.position + Maps.spawn_of(own.get_script())
		add_child(streamer)
		_walls([_slab_rect()])
		return
	_shared_ground()
	var start: Node3D = streamer.ensure(entry)   # the floor must exist before the player appears
	spawn = start.position + Maps.spawn_of(start.get_script())
	add_child(streamer)
	add_child(Roads.new())
	var land := Landscape.new()
	add_child(land)
	land.setup(self, GROUND)
	var wild := Wilderness.new()   # 20.3: trees on the open land round the maps
	add_child(wild)
	wild.setup(self, FAR, [GROUND.grow(10.0)])

# Just under the maps' own floors (their tops are at y = 0).
const GROUND := Rect2(-200, -340, 400, 520)   # x, z
# 13.2: Boom Park has a bowl that goes below y = 0, so the shared ground is open under it
const BOWL := Rect2(-2.6, -241.0, 13.5, 6.5)
const FAR := Rect2(-420, -440, 840, 620)     # far ground hugs the maps (south = the sea)

func _shared_ground() -> void:
	var g := GROUND
	var h := BOWL
	for r: Rect2 in [Rect2(g.position.x, g.position.y, g.size.x, h.position.y - g.position.y),
			Rect2(g.position.x, h.end.y, g.size.x, g.end.y - h.end.y),
			Rect2(g.position.x, h.position.y, h.position.x - g.position.x, h.size.y),
			Rect2(h.end.x, h.position.y, g.end.x - h.end.x, h.size.y)]:
		var c := r.get_center()
		_block(Vector3(r.size.x, 1, r.size.y), Vector3(c.x, -0.53, c.y), Color("#426b24"), Grass.ground_material())
	# green ground round the maps to the far edge, a sea to the south
	for r: Rect2 in _minus(FAR, g):
		var c2 := r.get_center()
		_block(Vector3(r.size.x, 1, r.size.y), Vector3(c2.x, -0.53, c2.y), Color("#426b24"), Grass.ground_material())
	# looks only (no collision): one flat sheet so the land does not stop in mid air
	var skirt := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(2400.0, 1200.0)
	skirt.mesh = sheet
	skirt.material_override = Grass.ground_material()
	skirt.position = Vector3(0, -0.6, FAR.end.y - 600.0)
	add_child(skirt)
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(FAR.size.x + 4000.0, 3000.0)
	sea.mesh = plane
	var sea_mat := StandardMaterial3D.new()
	sea_mat.albedo_color = Color("#2478b8")
	sea_mat.roughness = 1.0
	sea.material_override = sea_mat
	sea.position = Vector3(0, -0.06, FAR.end.y + 1500.0)
	add_child(sea)
	_walls([FAR])   # only the very edge of the far ground (the south edge is the shore, the others are 2.5 km away in fog)

# the Snow Base ground slab in world coordinates
func _slab_rect() -> Rect2:
	var so := Maps.offset_of(Maps.find("snow_base"))
	return Rect2(so.x + SnowBase.SLAB.position.x, so.z + SnowBase.SLAB.position.y, SnowBase.SLAB.size.x, SnowBase.SLAB.size.y)

# r minus h = up to four rects
static func _minus(r: Rect2, h: Rect2) -> Array:
	if not r.intersects(h):
		return [r]
	var i := r.intersection(h)
	var out := []
	for q in [Rect2(r.position.x, r.position.y, r.size.x, i.position.y - r.position.y),
			Rect2(r.position.x, i.end.y, r.size.x, r.end.y - i.end.y),
			Rect2(r.position.x, i.position.y, i.position.x - r.position.x, i.size.y),
			Rect2(i.end.x, i.position.y, r.end.x - i.end.x, i.size.y)]:
		if q.size.x > 0.01 and q.size.y > 0.01:
			out.append(q)
	return out

# Invisible walls round the outside of the walkable rects only (edges that touch another rect are open).
# Step 20 replaces this with an open ending.
func _walls(rects: Array) -> void:
	for r: Rect2 in rects:
		for e in [[0, r.position.y, r.position.x, r.end.x, -1.0], [0, r.end.y, r.position.x, r.end.x, 1.0],
				[1, r.position.x, r.position.y, r.end.y, -1.0], [1, r.end.x, r.position.y, r.end.y, 1.0]]:
			var spans := [[e[2], e[3]]]
			for o: Rect2 in rects:
				if o == r:
					continue
				var lo := o.position.x if e[0] == 0 else o.position.y
				var hi := o.end.x if e[0] == 0 else o.end.y
				var line := (o.end.y if e[4] < 0.0 else o.position.y) if e[0] == 0 else (o.end.x if e[4] < 0.0 else o.position.x)
				if is_equal_approx(line, e[1]):
					var cut := []
					for sp in spans:
						if sp[0] < lo:
							cut.append([sp[0], minf(sp[1], lo)])
						if sp[1] > hi:
							cut.append([maxf(sp[0], hi), sp[1]])
					spans = cut
			for sp in spans:
				var len: float = sp[1] - sp[0]
				if len < 0.1:
					continue
				var mid: float = (sp[0] + sp[1]) / 2.0
				if e[0] == 0:
					_block(Vector3(len, 90, 1), Vector3(mid, 45, e[1] + e[4] * 0.5), Color.TRANSPARENT)
				else:
					_block(Vector3(1, 90, len), Vector3(e[1] + e[4] * 0.5, 45, mid), Color.TRANSPARENT)

# 11.5 / 13.2 - steeper floors only inside a skate map (ramps are up to about 56 degrees). One place
# decides, so two loaded maps cannot overwrite each other.
func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	var steep := false
	for chunk in streamer.chunks.values():
		if chunk.has_method("is_steep") and chunk.is_steep(player.global_position):
			steep = true
	player.floor_max_angle = deg_to_rad(56.0 if steep else 45.0)
	_soft_limit(delta)

# 20.2 - the far edge is never a visible wall: in the last 150 m the player is carried gently back inland
# (up to 10 m/s at the edge, more than walking speed). The south is the sea, handled by the shore wall.
const SOFT_MARGIN := 40.0

func _soft_limit(delta: float) -> void:
	if streamer.only != "":
		return
	var pp := player.global_position
	var push := Vector3.ZERO
	if pp.x < FAR.position.x + SOFT_MARGIN:
		push.x = (FAR.position.x + SOFT_MARGIN - pp.x) / SOFT_MARGIN
	elif pp.x > FAR.end.x - SOFT_MARGIN:
		push.x = -(pp.x - (FAR.end.x - SOFT_MARGIN)) / SOFT_MARGIN
	if pp.z < FAR.position.y + SOFT_MARGIN:
		push.z = (FAR.position.y + SOFT_MARGIN - pp.z) / SOFT_MARGIN
	if push != Vector3.ZERO:
		player.global_position += push.limit_length(1.0) * 10.0 * delta

# 11.3 - jump to a map from the pause menu
func teleport(id: String) -> void:
	var e := Maps.find(id)
	var to_own := str(e["id"]) if e.get("separate", false) else ""
	if to_own != streamer.only:   # crossing between maps: open it fresh
		if live_mode:
			map_menu.add_line("Teleport", "Snow Base is a separate map: open it from Solo Play")
			return
		Save.set_value("solo_map", str(e["id"]))
		Loader.go("res://scenes/solo.tscn")
		return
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
	var low := Graphics.is_low()
	camera.far = 320.0 if low else 650.0   # nothing farther is drawn
	map_menu.teleport_requested.connect(teleport)
	var ui: Control = hud_frame
	var title := Label.new()
	ui.add_child(title)
	HudFrame.style_readout(title, 26)
	title.text = str(Live.room_info.get("name", "Live map")) if live_mode else map_title
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	title.offset_left = -HudFrame.TITLE_WIDTH * 0.5
	title.offset_right = HudFrame.TITLE_WIDTH * 0.5
	title.offset_top = 6 if live_mode else 12
	title.offset_bottom = 42 if live_mode else 68
	if live_mode:
		var code_label := Label.new()
		ui.add_child(code_label)
		HudFrame.style_readout(code_label, 20)
		code_label.text = "Code: %s" % Live.room_id
		code_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		code_label.add_theme_color_override("font_color", Color("#bceaff"))
		code_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		code_label.offset_left = -HudFrame.TITLE_WIDTH * 0.5
		code_label.offset_right = HudFrame.TITLE_WIDTH * 0.5
		code_label.offset_top = 42
		code_label.offset_bottom = 70
	var hint := Label.new()
	ui.add_child(hint)
	HudFrame.style_readout(hint, 26)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_constant_override("outline_size", 8)
	hint.add_theme_color_override("font_outline_color", Color("#0a162e"))
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	hint.offset_left = -204
	hint.offset_right = 204
	hint.offset_top = -24
	hint.offset_bottom = 24
	hint.visible = false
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
