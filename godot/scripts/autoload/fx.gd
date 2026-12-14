extends Node
# 10.2 - short sounds (generated in code, no files), vibration and the Music / SFX buses.
# Every Button clicks by itself. Switches are in lobby Settings (Save "sfx", "music", "haptics").

const RATE := 22050
const BUS_OF := {"sfx": "SFX", "music": "Music"}
const STEP_DB := -26.0   # footsteps are very light (raise this if you want them louder)
const STEP_COUNT := 8
const FILES := {"pan_hit": ["res://assets/sounds/pan_hit.ogg", -6.0]}   # recorded clip + volume (dB)

var streams := {}
var voices: Array[AudioStreamPlayer] = []
var next := 0
var step_sounds := {"normal": [], "grass": []}   # step_<surface>_<n>.ogg
var step_voice: AudioStreamPlayer
var _last_step := -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # buttons of the pause menu click too
	for key in BUS_OF:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS_OF[key])
		AudioServer.set_bus_mute(i, not enabled(key))
	# name: [seconds, start Hz, end Hz, noise 0..1, volume]
	streams = {
		"click": _make(0.05, 900.0, 650.0, 0.0, 0.35),
		"jump": _make(0.16, 280.0, 620.0, 0.0, 0.3),
		"land": _make(0.12, 140.0, 60.0, 0.5, 0.5),
		"step": _make(0.06, 110.0, 70.0, 0.8, 0.22),
		"pop": _make(0.14, 520.0, 1040.0, 0.0, 0.3),
		"hit": _make(0.22, 180.0, 50.0, 0.6, 0.7),
		"ollie": _make(0.07, 520.0, 180.0, 0.7, 0.5),        # 12.4 - tail snap
		"board_land": _make(0.14, 230.0, 80.0, 0.9, 0.6),    # 12.4 - board lands (clack + rumble)
		"push": _make(0.09, 160.0, 90.0, 0.95, 0.3),         # 12.4 - foot scrapes the ground
		"roll": _make_roll(),                                # 12.4 - wheels, loops (skate_sound.gd)
	}
	for id in FILES:
		var clip := load(FILES[id][0]) as AudioStream
		if clip:
			streams[id] = clip
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		voices.append(p)
	for surface in step_sounds:
		for n in range(1, STEP_COUNT + 1):
			var st := load("res://assets/sounds/step_%s_%d.ogg" % [surface, n]) as AudioStream
			if st:
				step_sounds[surface].append(st)
	step_voice = AudioStreamPlayer.new()
	step_voice.bus = "SFX"
	step_voice.volume_db = STEP_DB
	add_child(step_voice)
	get_tree().node_added.connect(_on_node_added)

func enabled(key: String) -> bool:
	return bool(Save.get_value(key, true))

func set_enabled(key: String, on: bool) -> void:
	Save.set_value(key, on)
	if BUS_OF.has(key):
		AudioServer.set_bus_mute(AudioServer.get_bus_index(BUS_OF[key]), not on)

func play(id: String) -> void:
	if not streams.has(id):
		return
	var p := voices[next]
	next = (next + 1) % voices.size()
	p.stream = streams[id]
	p.volume_db = FILES[id][1] if FILES.has(id) else 0.0
	p.play()

# one footstep: a recorded clip for the surface (never the same one twice in a row), tiny pitch change
func step(on_grass: bool) -> void:
	var list: Array = step_sounds["grass" if on_grass else "normal"]
	if list.is_empty():
		play("step")   # files missing: the old generated tick
		return
	var i := randi() % list.size()
	if i == _last_step:
		i = (i + 1) % list.size()
	_last_step = i
	step_voice.stream = list[i]
	step_voice.pitch_scale = randf_range(0.94, 1.06)
	step_voice.play()

func buzz(ms: int) -> void:
	if enabled("haptics"):
		Input.vibrate_handheld(ms)

func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).pressed.connect(_tap)

func _tap() -> void:
	play("click")
	buzz(15)

# a falling / rising tone mixed with noise, fading out
func _make(seconds: float, from_hz: float, to_hz: float, noise: float, volume: float) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 10
	var n := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var smooth := 0.0
	for i in n:
		var u := float(i) / n
		phase += TAU * lerpf(from_hz, to_hz, u) / RATE
		smooth = lerpf(smooth, rng.randf_range(-1.0, 1.0), 0.35)
		var v := lerpf(sin(phase), smooth * 1.8, noise) * volume * (1.0 - u) * minf(1.0, i / 60.0)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	return s

# 12.4 - wheel rumble: low-passed noise that loops (the end is blended into the start so it does not click)
func _make_roll() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var n := RATE / 2
	var raw := PackedFloat32Array()
	raw.resize(n)
	var smooth := 0.0
	for i in n:
		smooth = lerpf(smooth, rng.randf_range(-1.0, 1.0), 0.22)
		raw[i] = smooth
	var data := PackedByteArray()
	data.resize(n * 2)
	var fade := n / 8
	for i in n:
		var v := raw[i]
		if i >= n - fade:   # last part crossfades into the first samples
			var k := float(i - (n - fade)) / fade
			v = lerpf(raw[i], raw[i - (n - fade)], k)
		data.encode_s16(i * 2, int(clampf(v * 1.6 * 0.6, -1.0, 1.0) * 32767))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = n
	return s
