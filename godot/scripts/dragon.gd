extends Node3D
# Step 7.4 - the rideable dragon of the Sky Castle (web/sky.js DRAGON). It stands on the island with its
# wings folded, walks while ridden, and flies when JUMP is held. Local only (the partner seat and
# online sync come with multiplayer, Step 8/9).
#   Ride button (or E) near it -> climb on. Joystick = steer, hold JUMP (Space) = fly up, let go = glide
#   down, Shift = dive. Land to get off.
# Web numbers (units) * UNIT = metres. Origin = island centre, y = 0 deck. Added by sky_castle.gd.

const UNIT := 1.8 / 5.25
const MODEL_PATH := "res://assets/models/dragon_fly.glb"
const LENGTH := 36.0                     # model length in web units
const TOES := ["Bip01_L_Toe0Nub", "Bip01_L_Toe1Nub", "Bip01_L_Toe2Nub", "Bip01_R_Toe0Nub", "Bip01_R_Toe1Nub", "Bip01_R_Toe2Nub"]
const HIP_HEIGHT := 0.9                  # character feet to hips (m)
const RIDE_RANGE := 8.0                  # m from the dragon centre to the Ride button
const CAM_MUL := 26.0 / 17.0             # camera pulls back while riding
const WORLD := Rect2(-194, -334, 388, 508)   # where it may go (solo.gd GROUND, 6 m inside the walls)
const CEILING := 160.0                   # world height (m), same as the Fly button

var island_r := 74.0                     # set by sky_castle.gd
var wall_half := 34.0

var pivot: Node3D
var skel: Skeleton3D
var anim: AnimationPlayer
var saddle := -1
var toes: Array = []
var wings: Array = []                    # {side, u, f, h, t, extra: [[bone, child]]}
var x := -22.0 * UNIT
var z := 50.0 * UNIT
var y := 0.0
var yaw := 0.35
var speed := 0.0
var vy := 0.0
var pitch := 0.0
var roll := 0.0
var dyaw := 0.0
var snapped := false
var lift := 0.0          # drawn height above y that keeps the toes on the ground (y itself = the floor when landed)
var riding := false
var clock := 0.0
var wing_until := 0.0
var frozen := false                      # parked on the ground: nothing moves at all (no animation, no wing bob)
var saddle_pos := Vector3.ZERO

var world: Node
var button: Button
var toast: Label
var toast_time := 0.0
var sound: AudioStreamPlayer
var space_ready := false
var seq := 0.0              # online: time of the last ride; the highest seq decides where the dragon rests
var remote_rider := false   # somebody else is flying it (their state drives it here)
var applied := 0.0          # seq of the resting place THIS dragon node already moved to

func _ready() -> void:
	_load_model()
	_make_ui()
	sound = AudioStreamPlayer.new()
	sound.bus = "SFX"
	var s := load("res://assets/sounds/dragon_wings.mp3") as AudioStreamMP3
	if s:
		s.loop = true
		sound.stream = s
		sound.volume_db = -80.0
		add_child(sound)

# ---------------------------------------------------------------- model

func _load_model() -> void:
	var res := load(MODEL_PATH) as PackedScene
	if res == null:
		return
	var model: Node3D = res.instantiate()
	pivot = Node3D.new()
	add_child(pivot)
	var cal := Node3D.new()
	pivot.add_child(cal)
	cal.add_child(model)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.extra_cull_margin = 40.0
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i)
			if mat is BaseMaterial3D:
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				mat.alpha_scissor_threshold = 0.08
				mat.metallic = minf(mat.metallic, 0.15)
				mat.roughness = maxf(mat.roughness, 0.75)
	# model units -> metres: length LENGTH web units, centred
	var body := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var box := body.get_aabb()
	var sc := LENGTH * UNIT / maxf(box.size.x, box.size.z)
	model.scale = Vector3.ONE * sc
	model.position = -(box.position + box.size / 2.0) * sc
	var sk := model.find_children("*", "Skeleton3D", true, false)
	if sk.is_empty():
		return
	skel = sk[0]
	saddle = _bone("Dummy_Saddle")
	# turn the model so the head points +Z
	var head := _bone("Bip01_Head_")
	var pel := _bone("Bip01_Pelvis")
	if head >= 0 and pel >= 0:
		var a := skel.global_transform * skel.get_bone_global_pose(head).origin
		var c := skel.global_transform * skel.get_bone_global_pose(pel).origin
		cal.rotation.y = -atan2(a.x - c.x, a.z - c.z)
	for t in TOES:
		var b := _bone(t)
		if b >= 0:
			toes.append(b)
	# put the lowest toe at the pivot, so `y` is the height of the feet
	var low := 1.0e9
	for b in toes:
		low = minf(low, (skel.global_transform * skel.get_bone_global_pose(b).origin).y)
	if low < 1.0e8:
		model.position.y -= low - global_position.y   # 11.1: x/y/z are chunk coordinates
	for side in ["L", "R"]:
		var u := _bone("Bip01_%s_UpperArm" % side)
		var f := _bone("Bip01_%s_Forearm" % side)
		var h := _bone("Bip01_%s_Hand" % side)
		var t := _bone("Bip01_%s_Finger0_" % side)
		if u < 0 or f < 0 or h < 0 or t < 0:
			continue
		var extra: Array = []
		for k in skel.get_bone_count():
			if skel.get_bone_parent(k) == f and skel.get_bone_name(k).begins_with("Bone"):
				for k2 in skel.get_bone_count():
					if skel.get_bone_parent(k2) == k:
						extra.append([k, k2])
						break
		wings.append({"side": 1.0 if side == "L" else -1.0, "u": u, "f": f, "h": h, "t": t, "extra": extra})
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		anim = players[0]
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var list := anim.get_animation_list()
		if not list.is_empty():
			anim.get_animation(list[0]).loop_mode = Animation.LOOP_LINEAR
			anim.play(list[0])
	_place()

func _bone(prefix: String) -> int:
	for i in skel.get_bone_count():
		if skel.get_bone_name(i).begins_with(prefix):
			return i
	return -1

# ---------------------------------------------------------------- ui

func _make_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	button = Button.new()
	button.text = "Ride"
	button.add_theme_font_size_override("font_size", 30)
	button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	button.offset_left = -330.0
	button.offset_right = -110.0
	button.offset_top = -400.0
	button.offset_bottom = -320.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#8b5cf6")
	sb.set_corner_radius_all(24)
	button.add_theme_stylebox_override("normal", sb)
	button.add_theme_stylebox_override("hover", sb)
	button.add_theme_stylebox_override("pressed", sb)
	button.visible = false
	button.pressed.connect(_toggle_ride)
	layer.add_child(button)
	toast = Label.new()
	toast.add_theme_font_size_override("font_size", 26)
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.position = Vector2(-330, 70)
	toast.visible = false
	layer.add_child(toast)

func _say(text: String) -> void:
	toast.text = text
	toast.visible = true
	toast_time = 6.0

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E and button.visible and not button.disabled:
		_toggle_ride()

# ---------------------------------------------------------------- helpers

# chunk-space height of what is under the dragon: the island deck, else the world below it
func _floor_at(px: float, pz: float) -> float:
	if y > -2.0 and Vector2(px, pz).length() < (island_r + 2.0) * UNIT:
		return 0.0
	var hit := _ray(Vector3(px, y + 1.5, pz), Vector3(px, y - 400.0, pz))
	return to_local(hit["position"]).y if not hit.is_empty() else -1000.0

func _place() -> void:
	pivot.position = Vector3(x, y + lift, z)
	pivot.rotation = Vector3(0.0, yaw, 0.0)

func _blocked_ray(from: Vector3, to: Vector3) -> bool:
	return not _ray(from, to).is_empty()

func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(to_global(from), to_global(to))
	if world and world.get("player"):
		q.exclude = [(world.get("player") as CollisionObject3D).get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)

# walking: the rim and anything solid (walls, keep, trees) in the way
func _ground_blocked(nx: float, nz: float) -> bool:
	var rim := (island_r - 7.0) * UNIT   # walking on the island: do not step off the edge
	if absf(y) < 2.0 and Vector2(x, z).length() < rim and Vector2(nx, nz).length() > rim:
		return true
	var dir := Vector2(nx - x, nz - z)
	if dir.length() < 0.0001:
		return false
	dir = dir.normalized()
	var side := Vector2(-dir.y, dir.x)
	for off: float in [0.0, 1.4, -1.4]:
		var p: Vector2 = Vector2(x, z) + side * off
		var q: Vector2 = p + dir * 4.0
		if _blocked_ray(Vector3(p.x, y + 1.0, p.y), Vector3(q.x, y + 1.0, q.y)):
			return true
	return false

# flying below roof height: only the castle wall square is solid (circle inside the yard, never cross the walls)
func _fly_blocked(nx: float, nz: float) -> bool:
	if y >= 32.0 * UNIT or y < -4.0:
		return false
	var edge := (wall_half + 3.0) * UNIT
	var inside_new := absf(nx) < edge and absf(nz) < edge
	var inside_now := absf(x) < edge and absf(z) < edge
	return inside_new != inside_now

func _aim(b: int, c: int, dir_pivot: Vector3, to_skel: Basis) -> void:
	var gb := skel.get_bone_global_pose(b)
	var gc := skel.get_bone_global_pose(c)
	var cur := (gc.origin - gb.origin).normalized()
	var want := (to_skel * dir_pivot).normalized()
	var q := Quaternion(cur, want)
	var new_g := q * gb.basis.orthonormalized().get_rotation_quaternion()
	var parent := skel.get_bone_parent(b)
	var pr := Quaternion.IDENTITY
	if parent >= 0:
		pr = skel.get_bone_global_pose(parent).basis.orthonormalized().get_rotation_quaternion()
	skel.set_bone_pose_rotation(b, pr.inverse() * new_g)

# standing / walking: the wings lie folded along the back
func _fold(still := false) -> void:
	var to_skel := (pivot.global_transform.basis.orthonormalized().inverse() * skel.global_transform.basis).orthonormalized().inverse()
	var bob := 0.0 if still else sin(clock * 1.3) * 0.03
	for w in wings:
		var k: float = w["side"]
		_aim(w["u"], w["f"], Vector3(k * 0.3, 0.22 + bob, -0.93), to_skel)
		_aim(w["f"], w["h"], Vector3(k * 0.14, 0.12 + bob, 0.98), to_skel)
		_aim(w["h"], w["t"], Vector3(k * 0.12, -0.22, -1.0), to_skel)
		var i := 0
		for e in w["extra"]:
			_aim(e[0], e[1], Vector3(k * (0.14 + 0.05 * i), 0.12 - 0.12 * i + bob, -1.0), to_skel)
			i += 1

# 10.4: standing pose - neck up, head level (pivot space: +Z forward, +Y up). Parent bones first.
func _raise_neck() -> void:
	var to_skel := (pivot.global_transform.basis.orthonormalized().inverse() * skel.global_transform.basis).orthonormalized().inverse()
	var chain := [["Bip01_Neck_", "Bip01_Neck1_", Vector3(0.0, 0.55, 1.0)], ["Bip01_Neck1_", "Bip01_Head_", Vector3(0.0, 0.45, 1.0)], ["Bip01_Head_", "Bip01_HeadNub", Vector3(0.0, -0.12, 1.0)]]
	for c in chain:
		var b := _bone(c[0])
		var k := _bone(c[1])
		if b >= 0 and k >= 0:
			_aim(b, k, c[2], to_skel)

# ---------------------------------------------------------------- riding

func _find_world() -> void:
	if world == null:
		world = get_parent().get_parent()
		if world and world.get("player") == null:
			world = null
		elif world:
			world.set("dragon_node", self)

func _near() -> bool:
	if world == null:
		return false
	var p: Vector3 = to_local((world.get("player") as Node3D).global_position)
	return Vector2(p.x - x, p.z - z).length() < RIDE_RANGE and absf(p.y - y) < 4.0

func _air() -> bool:
	return y > _floor_at(x, z) + 1.5 * UNIT

# online: my dragon pose for net_sync.gd (x y z yaw speed vy, chunk metres)
func net_pose() -> Array:
	return [snappedf(x, 0.01), snappedf(y, 0.01), snappedf(z, 0.01), snappedf(yaw, 0.01), snappedf(speed, 0.01), snappedf(vy, 0.01)]

# online: follow the rider's state, or move to where the last rider left it
func _net_follow(delta: float) -> void:
	var net: Dictionary = world.get("dragon_net")
	remote_rider = false
	if net.is_empty() or riding:
		return
	var p: Array = net["pose"]
	seq = maxf(seq, float(net["seq"]))
	if bool(net["rider"]) and Time.get_ticks_msec() - int(net["at"]) < 1500:
		remote_rider = true
		var far := Vector3(x, y, z).distance_to(Vector3(p[0], p[1], p[2])) > 4.0
		var k := 1.0 if far else minf(1.0, delta * 12.0)
		var ny := lerp_angle(yaw, float(p[3]), k)
		dyaw = angle_difference(yaw, ny) / maxf(delta, 0.001)
		yaw = ny
		x = lerpf(x, float(p[0]), k)
		y = lerpf(y, float(p[1]), k)
		z = lerpf(z, float(p[2]), k)
		speed = lerpf(speed, float(p[4]), k)
		vy = lerpf(vy, float(p[5]), k)
		frozen = false
		if vy > 0.2 * UNIT:
			wing_until = clock + 0.3
	elif not bool(net["rider"]) and float(net["seq"]) > applied:
		applied = float(net["seq"])   # a new resting place (the last rider got off there)
		x = float(p[0])
		y = float(p[1])
		z = float(p[2])
		yaw = float(p[3])
		speed = 0.0
		vy = 0.0
		dyaw = 0.0
		snapped = false
		frozen = false

func _toggle_ride() -> void:
	var player := world.get("player") as CharacterBody3D
	if not riding:
		if not _near():
			return
		if remote_rider:
			_say("Someone is already flying the dragon")
			return
		seq = Time.get_unix_time_from_system() * 1000.0
		riding = true
		wing_until = clock + 2.5
		player.character.stop_emote()
		player.character.seated = true
		player.on_dragon = true
		player.set_physics_process(false)
		player.velocity = Vector3.ZERO
		world.get("camera").set("dist_mul", CAM_MUL)
		_say("Dragon! Joystick = move, UP = fly higher, DOWN = dive")
	elif not _air():
		riding = false
		seq = Time.get_unix_time_from_system() * 1000.0
		speed = 0.0
		vy = 0.0
		player.character.seated = false
		player.on_dragon = false
		player.character.rotation = Vector3(0.0, player.character.rotation.y, 0.0)
		player.set_physics_process(true)
		world.get("camera").set("dist_mul", 1.0)
		var spot := Vector3(x + cos(yaw) * 4.0, y + 0.2, z - sin(yaw) * 4.0)
		for pr in [[4.0, 0.0], [4.0, PI], [5.0, 0.7], [5.0, -0.7], [5.0, 2.4], [5.0, -2.4], [6.0, 1.5], [6.0, -1.5]]:
			var c := Vector3(x + cos(yaw + pr[1]) * pr[0], y + 0.3, z - sin(yaw + pr[1]) * pr[0])
			var on_island := absf(y) > 2.0 or Vector2(c.x, c.z).length() < (island_r - 4.0) * UNIT
			if on_island and not _blocked_ray(Vector3(x, y + 1.0, z), c + Vector3(0, 0.7, 0)):
				spot = c
				break
		player.position = to_global(spot)
		player.velocity = Vector3.ZERO

func _process(delta: float) -> void:
	if pivot == null or skel == null:
		return
	clock += delta
	_find_world()
	if world == null:
		return
	if toast_time > 0.0:
		toast_time -= delta
		toast.visible = toast_time > 0.0
	var player := world.get("player") as CharacterBody3D
	var f := _floor_at(x, z)
	var ts := 0.25
	_net_follow(delta)
	f = _floor_at(x, z)
	if riding:
		seq = Time.get_unix_time_from_system() * 1000.0
		var controls = world.get("controls")
		var cam = world.get("camera")
		var mv: Vector2 = controls.get("move")
		var forward := Vector3(sin(cam.get("yaw")), 0.0, cos(cam.get("yaw")))
		var dirv := forward * mv.y + forward.cross(Vector3.UP) * mv.x
		var mag := minf(1.0, dirv.length())
		dyaw = 0.0
		if mag > 0.08:
			var d := angle_difference(yaw, atan2(dirv.x, dirv.z))
			dyaw = d * minf(1.0, delta * 2.6) / maxf(delta, 0.001)
			yaw += d * minf(1.0, delta * 2.6)
		var air0 := _air()
		var top := (30.0 if air0 else 15.0) * UNIT * mag
		speed += (top - speed) * minf(1.0, delta * (1.6 if air0 else 2.2))
		var home := (get_parent() as Node3D).position
		var next := Vector2(x + sin(yaw) * speed * delta, z + cos(yaw) * speed * delta)
		next = next.clamp(WORLD.position - Vector2(home.x, home.z), WORLD.end - Vector2(home.x, home.z))
		var nx := next.x
		var nz := next.y
		var blocked: Callable = _fly_blocked if air0 else _ground_blocked
		if not blocked.call(nx, nz):
			x = nx
			z = nz
		elif not blocked.call(nx, z):
			x = nx
		elif not blocked.call(x, nz):
			z = nz
		else:
			speed = 0.0
		f = _floor_at(x, z)
		var up := 0.0
		if controls.get("jump") or Input.is_physical_key_pressed(KEY_SPACE):
			up = 1.0
		elif controls.get("down") or Input.is_physical_key_pressed(KEY_SHIFT):
			up = -1.0
		var want_vy := up * 16.0 * UNIT if up != 0.0 else (-5.0 * UNIT if y > f + 0.3 * UNIT else 0.0)
		vy += (want_vy - vy) * minf(1.0, delta * 2.5)
		if vy > 0.2 * UNIT or y > f + 0.05 * UNIT:
			y = minf(CEILING - home.y, y + vy * delta)
			if y <= f:
				y = f
				vy = 0.0
				snapped = false
		if f < -500.0 and y < 4.0:   # nothing below the sky: hover instead of falling forever
			y = 4.0
			vy = maxf(vy, 0.0)
		if up > 0.0:
			wing_until = clock + 0.3
		ts = 0.9 + speed / UNIT / 38.0 + maxf(0.0, vy / UNIT) / 40.0 if air0 else 0.4 + speed / UNIT / 22.0
	elif remote_rider:   # someone else flies it: x y z yaw speed vy come from their state
		var air1 := _air()
		ts = 0.9 + speed / UNIT / 38.0 + maxf(0.0, vy / UNIT) / 40.0 if air1 else 0.4 + speed / UNIT / 22.0
	else:
		speed *= 1.0 - minf(1.0, delta * 3.0)
		if y > f + 0.05 * UNIT:
			y = maxf(f, y - 7.0 * UNIT * delta)
			if y <= f:
				snapped = false
		ts = 0.9 if y > f + 1.2 * UNIT else 0.25
	if _air():
		var vu := vy / UNIT
		var su := speed / UNIT
		pitch += (-atan2(vu, maxf(10.0, su)) * 0.7 - pitch) * minf(1.0, delta * 3.0)
		roll += (clampf(-dyaw * 0.32, -0.6, 0.6) - roll) * minf(1.0, delta * 3.0)
	else:
		pitch *= 1.0 - minf(1.0, delta * 4.0)
		roll *= 1.0 - minf(1.0, delta * 4.0)
	# 10.4: parked on the ground and not ridden = a fixed standing pose, nothing moves (no flapping,
	# no breathing bob, no skeleton updates). Riding / moving / flying unfreezes it again.
	var parked := not riding and speed < 0.02 * UNIT and y <= f + 0.05 * UNIT and f > -500.0
	if parked and frozen:
		_ui()
		_sound(delta)
		return
	if not parked:
		frozen = false
	var airn := y > f + 1.2 * UNIT
	if airn:
		lift = lerpf(lift, 0.0, minf(1.0, delta * 4.0))
	_place()
	if anim:
		if not parked:
			anim.advance(delta * ts)
	if parked:
		skel.reset_bone_poses()   # the skeleton's own rest pose = a straight standing body (the flight animation has the head bowed)
	if not airn:
		_fold(parked)
		if parked:
			_raise_neck()
		# pin the lowest toe to the ground (the animation moves the body up and down, the feet stay planted)
		var lo := 1.0e9
		for b in toes:
			lo = minf(lo, (skel.global_transform * skel.get_bone_global_pose(b).origin).y)
		if vy < 0.5 * UNIT and lo < 1.0e8 and f > -500.0:
			var e := f - (lo - global_position.y)
			lift += e * minf(1.0, delta * 8.0) if snapped and not parked else e
			snapped = true
			pivot.position.y = y + lift
	if parked:
		frozen = true
	if saddle >= 0:
		saddle_pos = skel.global_transform * skel.get_bone_global_pose(saddle).origin
	if riding:
		player.position = saddle_pos + Vector3(0.0, 0.5 * UNIT - HIP_HEIGHT, 0.0)
		player.character.rotation_order = EULER_ORDER_YXZ
		player.character.rotation = Vector3(pitch * 0.5, yaw, roll * 0.4)
		player.character.animate(0.0, false, delta)
	_ui()
	_sound(delta)

func _ui() -> void:
	if riding:
		button.visible = true
		button.disabled = _air()
		button.text = "Land to get off" if _air() else "Get off [E]"
	else:
		button.visible = _near()
		button.disabled = remote_rider
		button.text = "In use" if remote_rider else "Ride [E]"

func _sound(delta: float) -> void:
	if sound == null or sound.stream == null:
		return
	var want := -80.0
	if speed > 1.5 * UNIT or clock < wing_until:
		var near := 1.0
		var vol := 0.0
		if riding:
			vol = 0.16 + 0.1 * minf(1.0, speed / (15.0 * UNIT))
		elif world:
			var p: Vector3 = to_local((world.get("player") as Node3D).global_position)
			vol = 0.22 * maxf(0.0, 1.0 - p.distance_to(Vector3(x, y, z)) / (70.0 * UNIT))
		want = linear_to_db(maxf(vol * near, 0.0001))
	sound.volume_db = lerpf(sound.volume_db, want, minf(1.0, delta * 4.0))
	if sound.volume_db > -60.0:
		if not sound.playing:
			sound.play()
	elif sound.playing and sound.volume_db < -70.0:
		sound.stop()
