extends Node
# Soft wind in the grass (user request): a quiet bed that stays under the music while I am on grass
# or in the Meadow, plus a gentle gust now and then. Off the grass it drops to half. Change BED_DB /
# GUST_DB to adjust.

const SOUND := "res://assets/sounds/wind_grass.ogg"
const BED_DB := -12.0            # always-there level (the tree song is about 11 dB louder)
const GUST_DB := -6.0            # level at the top of a gust
const QUIET_MIN := 8.0           # seconds between gusts
const QUIET_MAX := 25.0
const GUST_MIN := 9.0            # length of one gust
const GUST_MAX := 18.0

var player: Node3D
var _voice: AudioStreamPlayer
var _land: Node
var _rng := RandomNumberGenerator.new()
var _wait := 0.0                 # time left before the next gust
var _gust := 0.0                 # gust length (0 = none running)
var _age := 0.0
var _grass := 0.0                # 0..1, smooth "I am on grass"

func _ready() -> void:
	_rng.randomize()
	var s := load(SOUND) as AudioStreamOggVorbis
	if s == null:
		set_process(false)
		return
	s.loop = true
	_voice = AudioStreamPlayer.new()
	_voice.bus = "SFX"
	_voice.stream = s
	_voice.volume_db = -80.0
	add_child(_voice)
	_wait = _rng.randf_range(4.0, 10.0)   # the first gust comes soon after you start

func _on_grass() -> bool:
	if player == null:
		return false
	if _land == null or not is_instance_valid(_land):
		_land = get_tree().get_first_node_in_group("landscape")
	var at := Vector2(player.global_position.x, player.global_position.z)
	return at.length() < 36.0 or (_land != null and _land.is_grass(at))

func _process(delta: float) -> void:
	_grass = move_toward(_grass, 1.0 if _on_grass() else 0.0, delta / 2.5)
	var env := 0.0
	if _gust <= 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_gust = _rng.randf_range(GUST_MIN, GUST_MAX)
			_age = 0.0
	else:
		_age += delta
		if _age >= _gust:
			_gust = 0.0
			_wait = _rng.randf_range(QUIET_MIN, QUIET_MAX)
		else:
			env = pow(sin(PI * _age / _gust), 2.0)   # in, hold a little, out
	var level := lerpf(db_to_linear(BED_DB), db_to_linear(GUST_DB), env) * lerpf(0.5, 1.0, _grass)
	_voice.volume_db = linear_to_db(level)
	if player != null and not _voice.playing:
		_voice.play()
