extends Node
# Smart rendering: FPS kome gele 3D resolution komay (button/lekha sharp thake), FPS bhalo thakle baray.
# Sobcheye niche o slow hole shadow ar mesh detail komay.

const Graphics := preload("res://scripts/graphics.gd")

var scale := 1.0
var light := false       # shadow/detail komano obostha
var _time := 0.0
var _frames := 0
var _good := 0

func enabled() -> bool:
	return bool(Save.get_value("smart_render", true))

func _process(delta: float) -> void:
	var vp := get_tree().root
	if not enabled():
		if light:
			_set_light(false)
			Graphics.apply(vp)
		return
	if delta > 0.25:      # loading / app switch: hisab bad
		_time = 0.0
		_frames = 0
		return
	_time += delta
	_frames += 1
	var low := Graphics.is_low()
	var top := 0.7 if low else 1.0
	scale = clampf(scale, 0.5 if low else 0.6, top)
	if _time >= 2.0:
		tune(_frames / _time, float(Engine.max_fps if Engine.max_fps > 0 else 60), low)
		_time = 0.0
		_frames = 0
	if not is_equal_approx(vp.scaling_3d_scale, scale):
		vp.scaling_3d_scale = scale

func tune(fps: float, target: float, low: bool) -> void:
	var floor_scale := 0.5 if low else 0.6
	if fps < target * 0.85:
		_good = 0
		if scale > floor_scale + 0.01:
			scale = maxf(floor_scale, scale - 0.1)
		elif not light:
			_set_light(true)
	elif fps > target * 0.95:
		_good += 1
		if _good >= 4:     # 8 s bhalo thakle ek dhap upore
			_good = 0
			if light:
				_set_light(false)
			else:
				scale = minf(0.7 if low else 1.0, scale + 0.05)

func _set_light(on: bool) -> void:
	light = on
	var normal := int(ProjectSettings.get_setting_with_override("rendering/lights_and_shadows/directional_shadow/size"))
	RenderingServer.directional_shadow_atlas_set_size(1024 if on else normal, true)
	get_tree().root.mesh_lod_threshold = 4.0 if on else 1.0
