extends Node
# Step 9.5 - sitting on benches / sofas / chairs / stools, and sitting on a partner's lap.
# Maps register seats with add_seat(). A seat number is chunk * 1000 + creation order inside the chunk,
# the same on every phone even when chunks load in a different order (11.2), so the state field "si"
# tells the others which seat is taken.
# social.gd owns the buttons and the lap kiss requests; this node only moves and poses my player.

const UNIT := 1.8 / 5.25
const GROUP := "seats"
const RANGE := 1.7          # metres: how close I must stand to get the Sit button
const NEIGHBOUR := 1.9      # metres between two seats that count as "next to each other"
const LAP_GRACE := 3.0      # seconds the partner may look gone (network delay) before the lap ends

var player: CharacterBody3D
var net_sync: Node
var seat := -1              # my seat, -1 = standing
var stand_at := Vector3.ZERO
var lap_with := ""          # partner id while on a lap (top or bottom) or resting on one (lie / pillow)
const HEAD := 1.6           # metres from the feet to the head of a lying character
var _lap_ok := 0.0

# pos = hip point in metres, yaw = facing. kind: chair / stool / sofa / bench (only sofa + bench pair up)
static func add_seat(map: Node3D, pos: Vector3, yaw: float, kind: String) -> void:
	var m := Marker3D.new()
	m.position = pos
	m.rotation.y = yaw
	m.set_meta("kind", kind)
	m.add_to_group(GROUP)
	var n := int(map.get_meta("seats", 0))
	map.set_meta("seats", n + 1)
	m.set_meta("id", int(map.get_meta("chunk", 0)) * 1000 + n)
	map.add_child(m)

func _seats() -> Array:
	return get_tree().get_nodes_in_group(GROUP)

# the seat with this number, or null (standing, or its chunk is not loaded here)
func _seat(i: int) -> Node3D:
	for m in _seats():
		if m.get_meta("id") == i:
			return m
	return null

func sitting() -> bool:
	return seat >= 0

func _remote(id: String) -> Node3D:
	var r = net_sync.remotes.get(id) if net_sync else null
	return r if r and is_instance_valid(r) else null

func _taken(i: int) -> bool:
	for id in net_sync.remotes:
		var r := _remote(id)
		if r and r.seat == i:
			return true
	return false

# nearest free seat I can reach, or -1
func nearest_free() -> int:
	if seat >= 0 or player.locked or player.character.seated or not player.is_on_floor():
		return -1
	var best := -1
	var best_d := RANGE
	var list := _seats()
	for m in list:
		var i: int = m.get_meta("id")
		var at: Vector3 = m.global_position
		var rise := at.y - player.position.y
		var d := Vector2(at.x - player.position.x, at.z - player.position.z).length()
		if d < best_d and rise > -0.2 and rise < 1.5 and not _taken(i):
			best_d = d
			best = i
	return best

static func neighbours(a: Node3D, b: Node3D) -> bool:
	var ka := str(a.get_meta("kind"))
	if a == b or ka != str(b.get_meta("kind")) or not (ka == "sofa" or ka == "bench"):
		return false
	# the Meadow bench is an octagon, so neighbouring seats may be turned by 45 degrees
	return absf(angle_difference(a.rotation.y, b.rotation.y)) < 0.8 and a.global_position.distance_to(b.global_position) < NEIGHBOUR

# the player sitting next to me ("" = nobody). While on a lap it is the lap partner.
func mate() -> String:
	if seat < 0:
		return ""
	if lap_with != "":
		return lap_with
	var best := ""
	var best_d := NEIGHBOUR
	for id in net_sync.remotes:
		var r := _remote(id)
		if r == null or r.seat < 0 or r.character.sit_mode != "sit":
			continue
		var mine := _seat(seat)
		var theirs := _seat(r.seat)
		if mine and theirs and neighbours(mine, theirs):
			var d: float = mine.global_position.distance_to(theirs.global_position)
			if d < best_d:
				best_d = d
				best = id
	return best

func sit(i: int) -> void:
	var m := _seat(i)
	if m == null or seat >= 0:
		return
	seat = i
	stand_at = player.position
	player.sitting = true
	player.velocity = Vector3.ZERO
	player.character.stop_emote()
	player.character.sit_stool = str(m.get_meta("kind")) == "stool"
	_to_own_seat()

func _to_own_seat() -> void:
	var m := _seat(seat)
	player.position = m.global_position - Vector3(0, 1.9 * UNIT, 0)
	player.character.rotation.y = m.rotation.y
	player.character.head_yaw = 0.0
	player.character.set_sit("sit")

func stand() -> void:
	if seat < 0:
		return
	lap_with = ""
	seat = -1
	player.sitting = false
	player.character.set_sit("")
	player.position = stand_at

# top = I sit sideways on the partner's thighs, else I carry them (and keep my seat)
func start_lap(id: String, top: bool) -> bool:
	var r := _remote(id)
	if r == null or seat < 0 or _seat(r.seat) == null:
		return false
	lap_with = id
	_lap_ok = Time.get_ticks_msec() / 1000.0
	if top:
		var other := _seat(r.seat)
		var yaw := other.rotation.y
		var fwd := Vector3(sin(yaw), 0, cos(yaw))
		player.position = other.global_position + fwd * 1.36 * UNIT - Vector3(0, 1.35 * UNIT, 0)
		player.character.rotation.y = yaw + PI / 2.0
		player.character.sit_stool = false
		player.character.set_sit("lap_top")
	else:
		player.character.set_sit("lap_bottom")
	return true

# lie = my head goes on the partner's lap (body stretched away from them), else their head on mine
func start_rest(id: String, lie: bool) -> bool:
	var r := _remote(id)
	var mine := _seat(seat) if seat >= 0 else null
	if r == null or mine == null or _seat(r.seat) == null:
		return false
	lap_with = id
	_lap_ok = Time.get_ticks_msec() / 1000.0
	if lie:
		var p := lie_pose(mine, _seat(r.seat))
		player.character.set_sit("lie")
		player.position = p[0]
		player.character.rotation.y = p[1]
	else:
		player.character.set_sit("pillow")
	return true

# [feet position, yaw] of someone from seat `mine` resting their head on the lap at seat `other`
static func lie_pose(mine: Node3D, other: Node3D) -> Array:
	var d := other.global_position - mine.global_position
	d = Vector3(d.x, 0, d.z).normalized()
	var yaw := other.global_rotation.y
	var lap := other.global_position + Vector3(sin(yaw), 0, cos(yaw)) * 0.3
	return [lap - d * HEAD + Vector3(0, 0.28, 0), atan2(-d.x, -d.z)]

func end_lap() -> void:
	if lap_with == "":
		return
	lap_with = ""
	if seat >= 0:
		_to_own_seat()

func _process(_delta: float) -> void:
	if seat < 0 or net_sync == null:
		return
	# two players took the same seat at once: the higher id gets up
	for id in net_sync.remotes:
		var r := _remote(id)
		if r and r.seat == seat and str(id) < Live.my_id:
			stand()
			return
	if lap_with == "":
		return
	var now := Time.get_ticks_msec() / 1000.0
	var partner := _remote(lap_with)
	var mine: String = player.character.sit_mode
	if partner and partner.seat >= 0:
		var theirs: String = partner.character.sit_mode
		if (mine == "lap_top" and theirs != "lap_top") or (mine == "lap_bottom" and theirs == "lap_top") \
				or (mine == "lie" and theirs != "lie") or (mine == "pillow" and theirs == "lie"):
			_lap_ok = now
	if partner == null or now - _lap_ok > LAP_GRACE:
		end_lap()
