extends RefCounted
# Step 5.3 - emote data exported from the web game (assets/avatar/emotes.json).
# Each frame holds 6 parts in PARTS order: rotation (int16 / 32767) and offset (int16 / 4096).

const PARTS := ["Torso", "Head", "ArmL", "ArmR", "LegL", "LegR"]
# song file and volume
const SONGS := {"boogie": ["emote_boogie.mp3", 0.36], "gambler": ["emote_gambler.mp3", 0.36],
	"float": ["emote_gojo.mp3", 0.65], "oj": ["emote_oj.mp3", 0.36],
	"company": ["emote_company.mp3", 0.36]}

static var _data := {}

static func _load() -> Dictionary:
	if _data.is_empty():
		var list: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/avatar/emotes.json"))
		for e in list:
			e["raw"] = Marshalls.base64_to_raw(e["b"])
			e.erase("b")
			if e["d"] < 0.1:   # single pose (T-Pose): hold it
				e["d"] = 1.0
				e["loop"] = true
			_data[e["id"]] = e
	return _data

static func has(id: String) -> bool:
	return _load().has(id)

static func info(id: String) -> Dictionary:
	return _load()[id]

# [[id, name], ...] for the menu; "dapgo" is only the second half of the partner emote.
static func list() -> Array:
	var out := []
	for id in _load():
		if id != "dapgo":
			out.append([id, _data[id]["n"]])
	return out

# -> one [Quaternion, Vector3] per part; weight fades the emote in from the rest pose.
static func sample(id: String, time: float, weight: float) -> Array:
	var e: Dictionary = _load()[id]
	var raw: PackedByteArray = e["raw"]
	var frames := raw.size() / 84
	var t := fmod(time, e["d"]) if e["loop"] else minf(time, e["d"])
	var f := minf(t * e["fps"], frames - 1)
	var i := int(f)
	var u := f - i
	var j := mini(i + 1, frames - 1)
	var out := []
	for part in PARTS.size():
		var a := (i * 6 + part) * 14
		var b := (j * 6 + part) * 14
		var turn := _quat(raw, a).slerp(_quat(raw, b), u)
		if weight < 1.0:
			turn = Quaternion.IDENTITY.slerp(turn, weight)
		var at := Vector3(raw.decode_s16(a + 8), raw.decode_s16(a + 10), raw.decode_s16(a + 12))
		var next := Vector3(raw.decode_s16(b + 8), raw.decode_s16(b + 10), raw.decode_s16(b + 12))
		out.append([turn, at.lerp(next, u) / 4096.0 * weight])
	return out

static func _quat(raw: PackedByteArray, at: int) -> Quaternion:
	return Quaternion(raw.decode_s16(at), raw.decode_s16(at + 2), raw.decode_s16(at + 4), raw.decode_s16(at + 6)).normalized()
