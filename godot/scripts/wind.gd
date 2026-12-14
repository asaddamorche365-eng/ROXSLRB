extends Node
# Soft wind in the grass (user request). NOT always on: long quiet stretches, then now and then a
# gentle gust that fades in, stays a little and fades out. Only on grass (Landscape.is_grass), and it
# fades away when I walk off it. Very low volume; change WIND_DB to adjust.

const SOUND := "res://assets/sounds/wind_grass.ogg"
const WIND_DB := -16.0           # gain at the top of a gust (the clip itself is already quiet)
const QUIET_MIN := 30.0          # seconds of silence between gusts
const QUIET_MAX := 90.0
const GUST_MIN := 9.0            # length of one gust
const GUST_MAX := 18.0

var player: Node3D
var _voice: AudioStreamPlayer
var _land: Node
var _rng := RandomNumberGenerator.new()
var _wait := 0.0                 # silence left before the next gust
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
	_wait = _rng.randf_range(4.0, 14.0)   # the first gust comes soon after you start

func _on_grass() -> bool:
	if player == null:
		return false
	if _land == null or not is_instance_valid(_land):
		_land = get_tree().get_first_node_in_group("landscape")
	return _land != null and _land.is_grass(Vector2(player.global_position.x, player.global_position.z))

func _process(delta: float) -> void:
	_grass = move_toward(_grass, 1.0 if _on_grass() else 0.0, delta / 2.5)
	if _gust <= 0.0:
		if _grass > 0.5:
			_wait -= delta   # only count the silence down while standing on grass
		if _wait <= 0.0 and _grass > 0.5:
			_gust = _rng.randf_range(GUST_MIN, GUST_MAX)
			_age = 0.0
			_voice.volume_db = -80.0
			_voice.play(_rng.randf() * maxf(0.0, _voice.stream.get_length() - 0.1))
		return
	_age += delta
	if _age >= _gust:
		_gust = 0.0
		_wait = _rng.randf_range(QUIET_MIN, QUIET_MAX)
		_voice.stop()
		return
	var u := _age / _gust
	var env := pow(sin(PI * u), 2.0)   # in, hold a little, out
	_voice.volume_db = linear_to_db(maxf(env * _grass, 0.0001)) + WIND_DB
