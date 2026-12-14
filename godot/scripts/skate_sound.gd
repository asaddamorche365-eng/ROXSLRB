extends Node
# Step 12.4 - wheel rumble of a skateboard. Louder and higher the faster it rolls, silent in the air.
# Mine: plain player. Other riders (remote_player.gd): positional, so it fades with distance.

var _p: Node

func _init(positional: bool = false) -> void:
	if positional:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "SFX"
		p3.unit_size = 4.0
		p3.max_distance = 30.0
		_p = p3
	else:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		_p = p
	add_child(_p)

func _ready() -> void:
	_p.stream = Fx.streams["roll"]

# speed in m/s (any sign); call every frame while riding
func update(speed: float, grounded: bool) -> void:
	var v := clampf(absf(speed) / 9.0, 0.0, 1.0)
	if not grounded or v < 0.04:
		if _p.playing:
			_p.stop()
		return
	_p.volume_db = linear_to_db(0.12 + 0.5 * v)
	_p.pitch_scale = 0.7 + 0.9 * v
	if not _p.playing:
		_p.play()

func silence() -> void:
	if _p.playing:
		_p.stop()
