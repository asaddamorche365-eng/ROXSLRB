extends CanvasLayer
# Voice chat: mic -> 8 kHz mu-law -> Live event {"type":"voice"} (server e notun kichu lagbe na) -> onno phone e play.
# Server limit ~40 msg/s: 200 ms packet (5/s), sorbochcho 4 jon ke pathano hoy.

const RATE := 8000
const CHUNK := 1600          # 200 ms
const MAX_LISTENERS := 4
const GATE := 0.012          # er niche = chup, kichu pathay na

var mic_on := false
var speaker_on := true
var _mic: AudioStreamPlayer
var _capture: AudioEffectCapture
var _buf := PackedFloat32Array()
var _acc := 0.0
var _sum := 0.0
var _n := 0
var _hang := 0
var _speakers := {}          # id -> AudioStreamPlayer
var _talking := {}           # id -> msec
var _box: HBoxContainer
var _mic_btn: Button
var _spk_btn: Button
var _who: Label

func _ready() -> void:
	layer = 60
	_box = HBoxContainer.new()
	_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.position.y = 8
	_box.add_theme_constant_override("separation", 10)
	_box.visible = false
	add_child(_box)
	_mic_btn = _button("Mic OFF")
	_mic_btn.pressed.connect(func(): set_mic(not mic_on))
	_spk_btn = _button("Sound ON")
	_spk_btn.pressed.connect(func():
		speaker_on = not speaker_on
		_spk_btn.text = "Sound ON" if speaker_on else "Sound OFF")
	_who = Label.new()
	_who.add_theme_font_size_override("font_size", 22)
	_box.add_child(_who)
	Live.event_received.connect(_on_event)
	Live.player_left.connect(_drop)
	Live.closed.connect(func(_c, _r):
		set_mic(false)
		for id in _speakers.keys():
			_drop(id))

func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(150, 56)
	b.add_theme_font_size_override("font_size", 24)
	_box.add_child(b)
	return b

func set_mic(on: bool) -> void:
	if on and OS.has_feature("android") and not OS.get_granted_permissions().has("android.permission.RECORD_AUDIO"):
		OS.request_permission("RECORD_AUDIO")   # allow korar pore abar Mic chapte hobe
		return
	if on == mic_on:
		return
	mic_on = on
	_mic_btn.text = "Mic ON" if on else "Mic OFF"
	_buf.clear()
	if on:
		_setup_bus()
		_capture.clear_buffer()
		_mic = AudioStreamPlayer.new()
		_mic.stream = AudioStreamMicrophone.new()
		_mic.bus = "Mic"
		add_child(_mic)
		_mic.play()
	elif _mic:
		_mic.stop()
		_mic.queue_free()
		_mic = null

func _setup_bus() -> void:
	if _capture:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, "Mic")
	AudioServer.set_bus_mute(i, true)   # nijer awaj nije shunbo na
	_capture = AudioEffectCapture.new()
	AudioServer.add_bus_effect(i, _capture)

func _process(_d: float) -> void:
	_box.visible = Live.connected and not Live.loopback
	var names := PackedStringArray()
	for id in _talking:
		if Time.get_ticks_msec() - int(_talking[id]) < 600:
			names.append(str(Live.players.get(id, "?")))
	_who.text = ", ".join(names) + " bolche" if names.size() else ""
	if not mic_on:
		return
	var frames := _capture.get_buffer(_capture.get_frames_available())
	var step := AudioServer.get_mix_rate() / RATE
	for f in frames:
		_sum += (f.x + f.y) * 0.5
		_n += 1
		_acc += 1.0
		if _acc >= step:
			_acc -= step
			_buf.append(_sum / _n)
			_sum = 0.0
			_n = 0
	while _buf.size() >= CHUNK:
		_send(_buf.slice(0, CHUNK))
		_buf = _buf.slice(CHUNK)

func _send(pcm: PackedFloat32Array) -> void:
	var energy := 0.0
	for s in pcm:
		energy += s * s
	if sqrt(energy / pcm.size()) >= GATE:
		_hang = 2
	elif _hang > 0:
		_hang -= 1
	else:
		return
	var data := Marshalls.raw_to_base64(encode(pcm))
	for id in Live.players.keys().slice(0, MAX_LISTENERS):
		Live.send_event(id, {"type": "voice", "d": data})

static func encode(pcm: PackedFloat32Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(pcm.size())
	for i in pcm.size():
		var s := clampf(pcm[i], -1.0, 1.0)
		var u := log(1.0 + 255.0 * absf(s)) / log(256.0)
		out[i] = int(round((u * signf(s) + 1.0) * 127.5))
	return out

static func decode(bytes: PackedByteArray) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(bytes.size())
	for i in bytes.size():
		var u := bytes[i] / 127.5 - 1.0
		var s := signf(u) * (pow(256.0, absf(u)) - 1.0) / 255.0
		out[i] = Vector2(s, s)
	return out

func _on_event(ev: Dictionary) -> void:
	if str(ev.get("type", "")) != "voice" or not speaker_on:
		return
	var id := str(ev.get("from", ""))
	if not Live.players.has(id):
		return
	var p: AudioStreamPlayer = _speakers.get(id)
	if p == null:
		p = AudioStreamPlayer.new()
		var gen := AudioStreamGenerator.new()
		gen.mix_rate = RATE
		gen.buffer_length = 1.0
		p.stream = gen
		add_child(p)
		p.play()
		_speakers[id] = p
	var pb: AudioStreamGeneratorPlayback = p.get_stream_playback()
	var audio := decode(Marshalls.base64_to_raw(str(ev.get("d", ""))))
	if pb.can_push_buffer(audio.size()):
		pb.push_buffer(audio)
	_talking[id] = Time.get_ticks_msec()

func _drop(id: String) -> void:
	if _speakers.has(id):
		_speakers[id].queue_free()
		_speakers.erase(id)
	_talking.erase(id)
