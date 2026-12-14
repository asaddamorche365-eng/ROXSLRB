extends Control
# Step 5.1 - joystick (left half), jump button (bottom right), drag anywhere else to turn the camera.
# Each finger is tracked on its own, so all three work at the same time.
# On a computer: WASD / arrows, space, and mouse drag.

signal camera_drag(relative: Vector2)
signal fly_key   # 16.1 - F pressed on a keyboard

const RADIUS := 100.0
const KNOB := 46.0
const JUMP_RADIUS := 80.0

var move := Vector2.ZERO   # x = right, y = forward
var jump := false
var down := false   # 16.1 - DOWN button while flying (Shift / C on a keyboard)
var flying := false: set = _set_flying   # world.gd mirrors player.flying: JUMP is drawn as UP, DOWN appears

var _stick_finger := -1
var _jump_finger := -1
var _down_finger := -1
var _look_finger := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _stick_home() -> Vector2:
	return Vector2(190, size.y - 180)

func _jump_center() -> Vector2:
	return Vector2(size.x - 170, size.y - 160)

func _set_flying(on: bool) -> void:
	flying = on
	if not on:
		down = false
		_down_finger = -1
	queue_redraw()

func _down_center() -> Vector2:
	return Vector2(size.x - 350, size.y - 110)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		if event.index == _stick_finger:
			_move_stick(event.position)
		elif event.index == _look_finger:
			camera_drag.emit(event.relative)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			camera_drag.emit(event.relative)
	elif event is InputEventKey:
		var right := float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))
		var left := float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
		var up := float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
		var down := float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
		move = Vector2(right - left, up - down).limit_length(1.0)
		jump = Input.is_physical_key_pressed(KEY_SPACE)
		down = flying and (Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_physical_key_pressed(KEY_C))
		if event.pressed and not event.echo and event.physical_keycode == KEY_F:
			fly_key.emit()

func _press(finger: int, at: Vector2) -> void:
	if flying and _down_finger == -1 and at.distance_to(_down_center()) <= JUMP_RADIUS * 0.9:
		_down_finger = finger
		down = true
	elif _jump_finger == -1 and at.distance_to(_jump_center()) <= JUMP_RADIUS * 1.3:
		_jump_finger = finger
		jump = true
	elif _stick_finger == -1 and at.x < size.x * 0.45 and at.y > size.y * 0.35:
		_stick_finger = finger
		_origin = at   # the stick appears under the thumb
		_move_stick(at)
	elif _look_finger == -1:
		_look_finger = finger
	queue_redraw()

func _release(finger: int) -> void:
	if finger == _down_finger:
		_down_finger = -1
		down = false
	elif finger == _jump_finger:
		_jump_finger = -1
		jump = false
	elif finger == _stick_finger:
		_stick_finger = -1
		_knob = Vector2.ZERO
		move = Vector2.ZERO
	elif finger == _look_finger:
		_look_finger = -1
	queue_redraw()

func _move_stick(at: Vector2) -> void:
	_knob = (at - _origin).limit_length(RADIUS)
	move = Vector2(_knob.x, -_knob.y) / RADIUS
	queue_redraw()

# A lost touch (app sent to background) must not leave the player walking.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		reset()

func reset() -> void:
	_stick_finger = -1
	_jump_finger = -1
	_down_finger = -1
	_look_finger = -1
	_knob = Vector2.ZERO
	move = Vector2.ZERO
	jump = false
	down = false
	queue_redraw()

func _draw() -> void:
	var base := _origin if _stick_finger != -1 else _stick_home()
	draw_circle(base, RADIUS, Color(0, 0, 0, 0.25))
	draw_arc(base, RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.5), 4.0, true)
	draw_circle(base + _knob, KNOB, Color(1, 1, 1, 0.75))
	var j := _jump_center()
	draw_circle(j, JUMP_RADIUS, Color(1, 1, 1, 0.55) if jump else Color(0, 0, 0, 0.3))
	draw_arc(j, JUMP_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.7), 4.0, true)
	var font := get_theme_default_font()
	draw_string(font, j + Vector2(-JUMP_RADIUS, 11), "UP" if flying else "JUMP", HORIZONTAL_ALIGNMENT_CENTER, JUMP_RADIUS * 2, 32)
	if flying:
		var d := _down_center()
		var r := JUMP_RADIUS * 0.8
		draw_circle(d, r, Color(1, 1, 1, 0.55) if down else Color(0, 0, 0, 0.3))
		draw_arc(d, r, 0, TAU, 48, Color(1, 1, 1, 0.7), 4.0, true)
		draw_string(font, d + Vector2(-r, 11), "DOWN", HORIZONTAL_ALIGNMENT_CENTER, r * 2, 28)
