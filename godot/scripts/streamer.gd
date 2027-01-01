extends Node
# Chunk loader for the open world. USER DECISION (Dec 2026): ALL maps are always loaded, in solo and
# online, on every phone. A map is built (nearest first, one per check) and then never freed.
# Set ALWAYS_ALL = false to get the old 11.2 behaviour back (load near, free far, see load_at/free_at).
# Distances are horizontal, from the chunk's edge (offset + radius in maps.gd).
# 22.1 USER DECISION (Dec 2026, replaces the one above): PUBG style - only the maps round me are loaded,
# the far ones are freed, the heavy models of the next maps are read in a background thread first.
# A chunk with `func busy()` returning true is never freed.

const Maps := preload("res://scripts/maps.gd")
const Graphics := preload("res://scripts/graphics.gd")
# m from the chunk edge: build / free (the gap stops flapping). 11.3: the maps are close together now,
# normal graphics keeps them all visible as one world; low graphics only the near ones.
const ALWAYS_ALL := false
var load_at := 1.0e9 if ALWAYS_ALL else (110.0 if Graphics.is_low() else 200.0)
var free_at := 1.0e12 if ALWAYS_ALL else (150.0 if Graphics.is_low() else 260.0)
const PRELOAD_EXTRA := 120.0    # m before a map is built: its `PRELOAD` models start loading in a thread
const EVERY := 0.4       # seconds between checks
const EVERY_LOADING := 0.1   # while maps are still missing, build the next one quickly

var world: Node3D
var chunks := {}         # map id -> chunk node
var hint: Label
var only := ""            # a "separate" map is open: load nothing else
var _wait := 0.0
var _building := false
var _settled := false    # the first round of maps is built: from now on loading is silent (no hint)
var _requested := {}     # model path -> true (threaded load started)

static func edge_distance(entry: Dictionary, at: Vector3) -> float:
	var o := Maps.offset_of(entry)
	return Vector2(at.x - o.x, at.z - o.z).length() - float(entry.get("radius", 40.0))

# Build a chunk now (spawn, and later teleport in 11.3). Chunks are direct children of the world.
func ensure(entry: Dictionary) -> Node3D:
	var id := str(entry["id"])
	if chunks.has(id):
		return chunks[id]
	var chunk: Node3D = Maps.map_script(entry).new()
	chunk.name = id
	chunk.position = Maps.offset_of(entry)
	chunk.set_meta("chunk", Maps.LIST.find(entry))   # seat numbers stay the same on every phone
	chunks[id] = chunk
	world.add_child(chunk)
	return chunk

func _process(delta: float) -> void:
	_wait -= delta
	var player = world.get("player")
	if _wait > 0.0 or _building or player == null:
		return
	_wait = EVERY
	var next := {}
	for e in Maps.visible_maps():
		var id := str(e["id"])
		if (only != "" and id != only) or (only == "" and e.get("separate", false)):
			continue
		var d := edge_distance(e, player.global_position)
		var forced := only == "" and id == "sky_castle" and _dragon_out()   # others must see the dragon
		if forced:
			d = -1000.0
		if chunks.has(id):
			var chunk: Node3D = chunks[id]
			if d > free_at and not (chunk.has_method("busy") and chunk.busy()):
				chunks.erase(id)
				world.remove_child(chunk)   # also takes its seats out of the group right away
				chunk.queue_free()
		elif d < load_at and (next.is_empty() or d < edge_distance(next, player.global_position)):
			next = e
		elif d < load_at + PRELOAD_EXTRA:
			_preload(e)
	if not next.is_empty():
		_wait = EVERY_LOADING
		_load_with_hint(next)
	else:
		_settled = true

func _dragon_out() -> bool:
	var net = world.get("dragon_net")
	if not (net is Dictionary) or net.is_empty():
		return false
	var p: Array = net["pose"]
	return bool(net["rider"]) or Vector2(float(p[0]), float(p[2])).length() > 40.0 or float(p[1]) < -2.0

# read the big models of a map that is about to be built in a thread, so building it does not stall
func _preload(entry: Dictionary) -> void:
	var consts: Dictionary = Maps.map_script(entry).get_script_constant_map()
	for path in consts.get("PRELOAD", []):
		if not _requested.has(path) and ResourceLoader.exists(path):
			_requested[path] = true
			ResourceLoader.load_threaded_request(path)

# show the hint for two frames first, then build (the build itself blocks one frame)
func _load_with_hint(entry: Dictionary) -> void:
	_building = true
	if hint and not _settled:
		hint.text = "Loading %s..." % str(entry["title"])
		hint.visible = true
	if not _settled:
		await get_tree().process_frame
		await get_tree().process_frame
	ensure(entry)
	await get_tree().process_frame
	if hint:
		hint.visible = false
	_building = false
