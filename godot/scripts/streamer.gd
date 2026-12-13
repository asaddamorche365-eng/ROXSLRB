extends Node
# 11.2 - chunk streaming for the open world: a map is built only when the player is near it and freed
# when far away, so a phone carries one map (two at a border). Distances are horizontal, from the
# chunk's edge (offset + radius in maps.gd). A chunk with `func busy()` returning true is kept.

const Maps := preload("res://scripts/maps.gd")
const Graphics := preload("res://scripts/graphics.gd")
# m from the chunk edge: build / free (the gap stops flapping). 11.3: the maps are close together now,
# normal graphics keeps them all visible as one world; low graphics only the near ones.
var load_at := 35.0 if Graphics.is_low() else 130.0
var free_at := 55.0 if Graphics.is_low() else 170.0
const EVERY := 0.4       # seconds between checks

var world: Node3D
var chunks := {}         # map id -> chunk node
var hint: Label
var _wait := 0.0
var _building := false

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
		var d := edge_distance(e, player.global_position)
		if chunks.has(id):
			var chunk: Node3D = chunks[id]
			if d > free_at and not (chunk.has_method("busy") and chunk.busy()):
				chunks.erase(id)
				world.remove_child(chunk)   # also takes its seats out of the group right away
				chunk.queue_free()
		elif d < load_at and (next.is_empty() or d < edge_distance(next, player.global_position)):
			next = e
	if not next.is_empty():
		_load_with_hint(next)

# show the hint for two frames first, then build (the build itself blocks one frame)
func _load_with_hint(entry: Dictionary) -> void:
	_building = true
	hint.text = "Loading %s..." % str(entry["title"])
	hint.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	ensure(entry)
	await get_tree().process_frame
	hint.visible = false
	_building = false
