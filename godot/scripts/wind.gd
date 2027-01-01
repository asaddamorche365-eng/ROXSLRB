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

# Shared by every vegetation shader. Direction is in world XZ, so randomly
# rotated trees and reed clumps all bend the same way. The travelling wave
# runs entirely on the GPU; only the audio gust envelope changes on the CPU.
const VEGETATION_WIND := """
uniform vec2 wind_direction = vec2(0.96, 0.28);
uniform float wind_gust = 0.0;

vec3 vegetation_wind(vec3 wp, vec2 root, float clock) {
	float phase = dot(root, wind_direction) * 0.32;
	float wave = sin(clock * 1.55 - phase);
	float ripple = sin(clock * 2.35 - phase * 1.73 + wp.y * 0.38);
	float flutter = sin(clock * 4.1 - dot(wp.xz, wind_direction) * 2.3 + wp.y * 2.7);
	float amount = (0.48 + 0.36 * wave + 0.16 * ripple) * (1.0 + wind_gust * 0.85);
	amount += flutter * (0.065 + wind_gust * 0.045);
	return vec3(wind_direction.x * amount, flutter * 0.045, wind_direction.y * amount);
}
"""
const DIRECTION := Vector2(0.96, 0.28)
static var _vegetation: Array[WeakRef] = []
static var _wind_strength := 0.0

# Weak references allow map-specific materials to disappear with their maps.
static func bind_vegetation(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("wind_direction", DIRECTION)
	mat.set_shader_parameter("wind_gust", _wind_strength)
	_vegetation.append(weakref(mat))

static func _set_gust(value: float) -> void:
	if is_equal_approx(value, _wind_strength):
		return
	_wind_strength = value
	for i in range(_vegetation.size() - 1, -1, -1):
		var mat := _vegetation[i].get_ref() as ShaderMaterial
		if mat == null:
			_vegetation.remove_at(i)
		else:
			mat.set_shader_parameter("wind_gust", value)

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
	_set_gust(0.0)
	_wait = _rng.randf_range(4.0, 10.0)
	var s := load(SOUND) as AudioStreamOggVorbis
	if s == null:
		# Visual wind still works if the audio stream is unavailable.
		return
	s.loop = true
	_voice = AudioStreamPlayer.new()
	_voice.bus = "SFX"
	_voice.stream = s
	_voice.volume_db = -80.0
	add_child(_voice)

func _exit_tree() -> void:
	_set_gust(0.0)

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
	_set_gust(env)
	if _voice == null:
		return
	var level := lerpf(db_to_linear(BED_DB), db_to_linear(GUST_DB), env) * lerpf(0.5, 1.0, _grass)
	_voice.volume_db = linear_to_db(level)
	if player != null and not _voice.playing:
		_voice.play()
