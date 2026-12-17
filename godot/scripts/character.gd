extends Node3D
# Step 4.1 - loads a skin .glb, stands it on y=0 at HEIGHT metres, switches skins.
# Same ids as the web version (web/skins.js, state field "ch"). Add this node to the tree before set_skin().

const Blocky := preload("res://scripts/blocky.gd")
const Emotes := preload("res://scripts/emotes.gd")
const Acts := preload("res://scripts/acts.gd")
const Face := preload("res://scripts/face.gd")   # Step 16 - blink / mood overlay for the .glb skins

# "default" is built in code (blocky.gd); it is the only one with changeable hair.
const SKINS := {
	"default": {"name": "Classic", "path": ""},
	"boy": {"name": "Fox Boy", "path": "res://assets/models/skin_boy.glb"},
	"girl": {"name": "Sweater Girl", "path": "res://assets/models/skin_girl.glb"},
	"furry": {"name": "Furry", "path": "res://assets/models/skin_furry.glb"},
}
const HEIGHT := 1.8

var skin_id := ""
var model: Node3D
var pose := {"arm_l": 0.0, "arm_r": 0.0, "leg_l": 0.0, "leg_r": 0.0}
var walk_phase := 0.0
var clock := 0.0
var emote_id := ""
const FLY_SPEED := 12.0   # 16.1 - m/s at full stick while flying (walking is 5.5); player.gd + remote_player.gd
const FLY_HIPS := 0.95    # the body leans around the hips while flying
var flying := false: set = set_flying   # 16.1 - flying (superman pose, leans into the speed); synced as state field "fl"
var seated := false   # 7.4 - sitting astride the dragon
var skating := false: set = _set_skating   # 12.1 - standing on a skateboard (pose = 12.3, _play_skate)
var skate_speed := 0.0   # 12.3 - set by player.gd while skating: m/s along my facing (negative = rolling back)
var skate_push := false  # 12.3 - the stick is pushing (player.gd): a foot goes down and kicks
var skate_pitch := 0.0   # 12.3 - deck pitch (rad, skateboard.gd _tilt): the body tilts with the ramp
var sit_mode := ""    # 9.5 - "" / "sit" / "lap_top" / "lap_bottom" / "lie" / "pillow" (sitting.gd)
var sit_stool := false
var bike_phase := 0.0   # 21.1 - pedal angle (bike.gd), bike_speed = m/s (legs only pedal when moving)
var bike_speed := 0.0
var head_yaw := 0.0   # 9.5 - head turned toward the partner while seated (rad)
var emote_time := 0.0
var act_type := ""    # 9.4 - partner act (kiss/shy/kick/fall) playing; stays set until stop_act()
var act_time := 0.0
var _act_done := {}
var _dizzy: Node3D
var _face: Node3D   # Step 16 - Face (face.gd) on the head bone of boy / girl / furry; null for Classic
var _air_time := 0.0
var _sk := {"a": 0.3, "lean": 0.1, "roll": 0.0, "af": 0.7, "ab": 0.75}   # smoothed skate pose values
var _sk_phase := 0.0   # push cycle: sin > 0 = back foot on the ground pushing
var _sk_land := 0.0    # seconds of landing crouch left
var _sk_air := false
var _sk_yaw := 0.0
var _sk_base := Transform3D.IDENTITY   # model transform before skating
var music: AudioStreamPlayer
var rest := {}   # rest positions of the "Classic" parts
var look := {}   # gender, hair, hair_color, skin_color, outfit_color, dress, body, makeup

# The chosen skin is kept on the phone (the server avatar has no skin field).
static func saved_skin(stored: String) -> String:
	return stored if SKINS.has(stored) else "default"

# Server avatar (web format) -> the look used by blocky.gd.
static func saved_look(avatar: Variant) -> Dictionary:
	var a: Dictionary = avatar if typeof(avatar) == TYPE_DICTIONARY else {}
	var body: Dictionary = a.get("body", {})
	var makeup: Dictionary = a.get("makeup", {})
	return {
		"gender": str(a.get("gender", "male")),
		"hair": str(a.get("hair", "")),
		"hair_color": int(a.get("hairColor", 0)),
		"skin_color": int(a.get("skinColor", 0xe0ac7c)),
		"outfit_color": int(a.get("outfitColor", 0x27242f)),
		"dress": int(a.get("dress", 0)),
		"body": {"height": float(body.get("height", 1.0)), "waist": float(body.get("waist", 1.0)), "hips": float(body.get("hips", 1.0))},
		"makeup": {"lip": int(makeup.get("lip", 0)), "shadow": int(makeup.get("shadow", 0)), "blush": float(makeup.get("blush", 1.0))},
	}

# Body for PUT /api/me/avatar.
static func to_avatar(name: String, l: Dictionary) -> Dictionary:
	return {"name": name, "gender": l["gender"], "hair": l["hair"], "hairColor": l["hair_color"],
		"skinColor": l["skin_color"], "outfitColor": l["outfit_color"], "dress": l["dress"], "body": l["body"], "makeup": l["makeup"]}

func set_skin(id: String) -> void:
	if not SKINS.has(id) or id == skin_id:
		return
	skin_id = id
	_rebuild()

func set_look(new_look: Dictionary) -> void:
	look = new_look
	if skin_id == "default":
		_rebuild()

func _process(_delta: float) -> void:
	if skin_id == "default" and model:
		Blocky.bend(model)

# Step 5.2 - call every frame while the character is being played.
# speed: 0 = standing, 1 = full run. Same poses as the web game; "l" is the limb on -x.
func animate(speed: float, airborne: bool, delta: float) -> void:
	if model == null:
		return
	clock += delta
	_update_face(airborne, delta)
	if sit_mode != "":
		_play_sit(delta)
		return
	if act_type != "":
		_play_act(delta)
		return
	if emote_id != "":
		_play_emote(delta)
		return
	var want := {"arm_l": 0.0, "arm_r": 0.0, "leg_l": 0.0, "leg_r": 0.0}
	var bob := 0.0
	if skating and not seated:
		_play_skate(delta, airborne)
		return
	var lean := 0.0
	if flying and not seated:
		# 16.1 - hovering: arms loose, legs dangle; flying fast: arms stretched ahead, legs trail, body leans forward
		var k := clampf(speed, 0.0, 1.0)
		var flutter := sin(clock * 9.0) * 0.12 * k
		want = {"arm_l": lerpf(-0.45 + sin(clock * 1.7) * 0.15, -2.9, k), "arm_r": lerpf(-0.45 - sin(clock * 1.7) * 0.15, -2.9, k),
			"leg_l": lerpf(0.2 + sin(clock * 1.5) * 0.08, 0.35 + flutter, k), "leg_r": lerpf(0.2 - sin(clock * 1.5) * 0.08, 0.35 - flutter, k)}
		lean = 1.1 * k
		bob = sin(clock * 2.2) * 0.05
	elif seated:
		want = {"arm_l": -1.05, "arm_r": -1.05, "leg_l": -1.15, "leg_r": -1.15}
	elif airborne:
		want = {"arm_l": -2.5, "arm_r": -2.5, "leg_l": 0.3, "leg_r": -0.3}
	elif speed > 0.05:   # a gentle stick push walks, a full push runs
		walk_phase += delta * lerpf(6.0, 13.0, speed)
		var swing := sin(walk_phase) * lerpf(0.4, 0.85, speed)
		want = {"arm_l": swing, "arm_r": -swing, "leg_l": -swing, "leg_r": swing}
		bob = absf(cos(walk_phase)) * 0.08 * speed
	else:
		var breathe := sin(clock * 2.0) * 0.035
		want["arm_l"] = breathe
		want["arm_r"] = -breathe
	var blend := 1.0 - exp(-delta * 18.0)
	for key in pose:
		pose[key] = lerpf(pose[key], want[key], blend)
	model.rotation.x = lerpf(model.rotation.x, 0.1 if speed > 0.7 and not airborne else 0.0, blend)
	if flying and not seated:   # tilt the whole character around the hips (node rotation, so the yaw stays)
		rotation.x = lerpf(rotation.x, lean, 1.0 - exp(-delta * 7.0))
		position = Vector3(0, FLY_HIPS, 0) - basis * Vector3(0, FLY_HIPS, 0)
	if skin_id == "default":
		for pair in [["ArmL", "arm_l"], ["ArmR", "arm_r"], ["LegL", "leg_l"], ["LegR", "leg_r"]]:
			(model.get_node(pair[0]) as Node3D).rotation.x = pose[pair[1]]
		(model.get_node("Torso") as Node3D).position.y = 2.82 + bob
	else:
		_pose_bones()

# Step 12.3 - skate pose. Numbers and stance follow the web game (skatePoseValues + seatAvatar in
# worker/public/index.html): the body stands sideways on the deck, legs splay along it (feet stay on the
# deck because the hips drop), the body leans into the speed, arms out for balance. While slow one
# foot goes down and pushes (dakka), then both feet are back on the deck. Turns lean the body sideways,
# a landing crouches. Both the Classic body and the .glb skins use the emote frame format.
const SKATE_TOP := 9.0       # = player.gd SKATE_MAX (m/s), speed 1.0
const SKATE_LEG := 1.9       # leg length in blocky units
const SKATE_LX := 0.48       # hip joint x in blocky units

func _set_skating(on: bool) -> void:
	if on == skating:
		return
	skating = on
	if model == null:
		return
	if on:
		_sk_base = model.transform
		_sk_phase = 0.0
		_sk_land = 0.0
		_sk_air = false
		_sk_yaw = rotation.y
		_sk = {"a": 0.3, "lean": 0.1, "roll": 0.0, "af": 0.7, "ab": 0.75}
		stop_emote()
	else:
		model.transform = _sk_base
		_reset_pose()

func _play_skate(delta: float, airborne: bool) -> void:
	var v := clampf(absf(skate_speed) / SKATE_TOP, 0.0, 1.0)
	if _sk_air and not airborne:
		_sk_land = 0.3
	_sk_air = airborne
	_sk_land = maxf(0.0, _sk_land - delta)
	var land := _sk_land / 0.3
	# push cycle: advances while pushing; a started stroke is finished, then both feet stay on the deck
	var stroke := sin(_sk_phase) > 0.0
	if (skate_push and not airborne) or stroke:
		_sk_phase = fposmod(_sk_phase + delta * lerpf(8.5, 5.0, v), TAU)
	else:
		_sk_phase = 0.0
	var fade := 1.0 - clampf((v - 0.4) / 0.35, 0.0, 1.0)   # pushing fades out as speed builds up
	var kick := 0.0 if airborne or v < 0.03 else maxf(0.0, sin(_sk_phase)) * fade
	var stroke_p := smoothstep(0.0, 1.0, clampf(_sk_phase / PI, 0.0, 1.0))
	# turning: lean the body into the turn (yaw rate, + = turning left)
	var rate := angle_difference(_sk_yaw, rotation.y) / maxf(delta, 0.0001)
	_sk_yaw = rotation.y
	var blend := 1.0 - exp(-delta * 14.0)
	var want_a := clampf(0.28 + 0.1 * v + 0.1 * land + (0.08 if airborne else 0.0) + 0.25 * kick, 0.2, 0.6)
	var want_lean := 0.06 + 0.14 * v + 0.08 * kick - (0.06 if airborne else 0.0)
	var sway := sin(clock * 2.3) * 0.05 * (1.0 - v)
	var want_roll := clampf(-rate * 0.07 * (0.3 + v), -0.35, 0.35) if not airborne else 0.0
	_sk["a"] = lerpf(_sk["a"], want_a, blend)
	_sk["lean"] = lerpf(_sk["lean"], want_lean, blend)
	_sk["roll"] = lerpf(_sk["roll"], want_roll, blend)
	_sk["af"] = lerpf(_sk["af"], 1.35 if airborne else 0.7 + 0.45 * kick + sway, blend)
	_sk["ab"] = lerpf(_sk["ab"], 1.35 if airborne else 0.75 + 0.2 * kick - sway, blend)
	var a: float = _sk["a"]
	var lean: float = _sk["lean"]
	# hip drop keeps both feet on the deck when the legs spread (a little more for the pushing foot)
	var drop := SKATE_LEG * (1.0 - cos(a)) + 0.15 * kick
	var tl := tan(lean) * SKATE_LX
	# back foot: steps down beside the board, then sweeps back along it
	var back_z := lerpf(-a + lean, lerpf(lean - 0.05, -0.5, stroke_p), kick)
	var frame := [
		[Quaternion.IDENTITY, Vector3.ZERO],
		[Quaternion(Vector3.UP, 0.9), Vector3.ZERO],   # look where the board goes
		[Quaternion(Basis(Vector3.RIGHT, -0.2) * Basis(Vector3.BACK, -float(_sk["ab"]))), Vector3.ZERO],   # ArmL = back arm
		[Quaternion(Basis(Vector3.RIGHT, -0.2) * Basis(Vector3.BACK, float(_sk["af"]))), Vector3.ZERO],   # ArmR = front arm
		[Quaternion(Basis(Vector3.RIGHT, -0.3 * kick) * Basis(Vector3.BACK, back_z)), Vector3(0, -tl, 0)],   # LegL = back foot
		[Quaternion(Basis(Vector3.BACK, a + lean)), Vector3(0, tl, 0)],   # LegR = front foot (toward the nose)
	]
	if skin_id == "default":
		_apply_frame(frame)
	else:
		_pose_bones(frame)
	# whole body: stand sideways on the deck, lean about the hip, tilt with the deck, hip drop
	var u := HEIGHT / Blocky.UNITS_TALL
	var hip := Vector3(0, SKATE_LEG * u, 0)
	var inner := Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3.RIGHT, _sk["roll"]) * Basis(Vector3.BACK, -lean)
	var pitch := Basis(Vector3.RIGHT, skate_pitch)
	var at := hip + inner * (_sk_base.origin - hip) + Vector3(0, -drop * u, 0)
	model.transform = Transform3D(pitch * inner * _sk_base.basis, pitch * at)

# Step 5.3 - emotes. animate() plays them; moving or jumping stops them (player.gd).
func set_flying(on: bool) -> void:
	if on == flying:
		return
	flying = on
	if on:
		stop_emote()
	elif act_type == "":   # back to standing: no lean
		rotation.x = 0.0
		position = Vector3.ZERO

func start_emote(id: String) -> void:
	if not Emotes.has(id) or act_type != "" or sit_mode != "" or flying:
		return
	stop_emote()
	emote_id = id
	emote_time = 0.0
	if Emotes.SONGS.has(id):
		if music == null:
			music = AudioStreamPlayer.new()
			music.bus = "Music"
			add_child(music)
		var stream := load("res://assets/sounds/" + Emotes.SONGS[id][0]) as AudioStreamMP3
		stream.loop = true
		music.stream = stream
		music.volume_db = linear_to_db(Emotes.SONGS[id][1])
		music.play()

func stop_emote() -> void:
	if emote_id == "":
		return
	emote_id = ""
	if music:
		music.stop()
	_reset_pose()

func _reset_pose() -> void:
	pose = {"arm_l": 0.0, "arm_r": 0.0, "leg_l": 0.0, "leg_r": 0.0}
	if skin_id == "default" and model:
		for part in Emotes.PARTS:
			var node := model.get_node(part) as Node3D
			node.position = rest[part]
			node.quaternion = Quaternion.IDENTITY
	elif model:
		_pose_bones()   # back to the rest pose (hips/head/limbs)

func _play_emote(delta: float) -> void:
	emote_time += delta
	var e := Emotes.info(emote_id)
	if not e["loop"] and emote_time >= e["d"]:
		stop_emote()
		return
	var frame := Emotes.sample(emote_id, emote_time, minf(1.0, emote_time / 0.22))
	model.rotation.x = 0.0
	if skin_id != "default":
		_pose_bones(frame)
		return
	_apply_frame(frame)

# 9.4 - partner acts. start_act() is called by social.gd (me) and remote_player.gd (state field "ac").
func start_act(type: String) -> void:
	if not Acts.has(type):
		return
	stop_emote()
	act_type = type
	act_time = 0.0
	_act_done = {}

func stop_act() -> void:
	if act_type == "":
		return
	act_type = ""
	rotation.x = 0.0
	position.y = 0.0
	_set_dizzy(false)
	_reset_pose()

func _play_act(delta: float) -> void:
	act_time += delta
	var ms := act_time * 1000.0
	var a := Acts.sample(act_type, minf(ms, Acts.duration(act_type) * 1000.0))
	model.rotation.x = 0.0
	if skin_id != "default":
		_pose_bones(a["frame"], true)
	else:
		_apply_frame(a["frame"], true)
	rotation.x = a["flip"]
	position.y = a["lift"]
	_set_dizzy(a["dizzy"])
	if act_type == "kiss":
		_kiss_hearts(ms)

# 9.5 - seat poses (numbers from web/plaza_villa.js vSeatPose / lapPose). A kiss or "shy" act played
# while seated only moves the upper body, the legs stay on the seat.
func set_sit(mode: String) -> void:
	if mode == sit_mode:
		return
	stop_emote()
	sit_mode = mode
	rotation.x = -PI / 2.0 if mode == "lie" else 0.0   # lying on my back: feet at the origin, head along -yaw
	if mode == "" and model:
		model.rotation.x = 0.0
		_reset_pose()

func _play_sit(delta: float) -> void:
	var leg := -1.15 if sit_stool else -1.5
	var leg_l := Quaternion(Vector3.RIGHT, leg)
	var leg_r := Quaternion(Vector3.RIGHT, leg)
	var arm_l := Quaternion(Vector3.RIGHT, -0.5)
	var arm_r := Quaternion(Vector3.RIGHT, -0.5)
	var pitch := 0.0
	var yaw := head_yaw
	var lean := 0.0      # 0..1 how far into the kiss
	if sit_mode == "lap_top":
		leg_l = Quaternion(Vector3.RIGHT, -1.3)
		leg_r = Quaternion(Vector3.RIGHT, -1.15 + sin(clock * 2.0) * 0.12)
		arm_l = Quaternion(Vector3.RIGHT, -0.7)
		arm_r = Quaternion(Vector3.RIGHT, -0.5) * Quaternion(Vector3.BACK, 1.9)   # round the partner
		yaw = 1.15
	elif sit_mode == "lap_bottom":
		arm_l = Quaternion(Vector3.RIGHT, -1.15) * Quaternion(Vector3.BACK, -0.1)
		arm_r = Quaternion(Vector3.RIGHT, -1.15) * Quaternion(Vector3.BACK, 0.1)
		yaw = 0.35
		pitch = -0.12
	elif sit_mode == "lie":   # head on the partner's lap, one knee a bit up
		leg_l = Quaternion(Vector3.RIGHT, -0.04)
		leg_r = Quaternion(Vector3.RIGHT, -0.22 + sin(clock * 1.3) * 0.02)
		arm_l = Quaternion(Vector3.RIGHT, -0.28)
		arm_r = Quaternion(Vector3.RIGHT, -0.28)
		yaw = 0.0
		pitch = 0.18
	elif sit_mode == "bike":   # 21.1 pedalling: thighs forward, arms down to the handlebar
		var pedal := clampf(bike_speed / 3.0, 0.0, 1.0)
		leg_l = Quaternion(Vector3.RIGHT, -0.55 + sin(bike_phase) * 0.5 * pedal)
		leg_r = Quaternion(Vector3.RIGHT, -0.55 - sin(bike_phase) * 0.5 * pedal)
		arm_l = Quaternion(Vector3.RIGHT, -0.8)
		arm_r = Quaternion(Vector3.RIGHT, -0.8)
	elif sit_mode == "pillow":   # a head rests on my lap: one hand on their hair, looking down
		arm_l = Quaternion(Vector3.RIGHT, -0.75 + sin(clock * 1.6) * 0.07)
		arm_r = Quaternion(Vector3.RIGHT, -0.95)
		pitch = 0.3
	if act_type != "":
		act_time += delta
		var ms := act_time * 1000.0
		if act_type == "kiss":
			lean = Acts.key(ms, [[700, 0.0], [1600, 1.0], [2250, 0.8], [2900, 1.1], [3600, 0.95], [4300, 0.0]])
			_kiss_hearts(ms)
		elif act_type == "shy":
			var hands := Acts.seg(ms, 100.0, 600.0) * (1.0 - Acts.seg(ms, 1900.0, 2300.0))
			arm_l = arm_l.slerp(Quaternion(Vector3.UP, 0.62) * Quaternion(Vector3.RIGHT, -1.7), hands)
			arm_r = arm_r.slerp(Quaternion(Vector3.UP, -0.62) * Quaternion(Vector3.RIGHT, -1.7), hands)
			pitch += 0.42 * hands
			yaw += (0.35 + sin(ms / 150.0) * 0.18) * hands
	var side := 0.0      # side-by-side kiss: lean toward the partner
	if sit_mode == "sit" and absf(head_yaw) > 0.05:
		side = signf(head_yaw) * lean
	elif sit_mode == "lap_top":
		yaw += 0.4 * lean
		pitch += 0.1 * lean
	elif sit_mode == "lap_bottom":
		yaw += 0.15 * lean
		pitch -= 0.1 * lean
	var frame := [
		[Quaternion(Vector3.BACK, -0.24 * side), Vector3.ZERO],
		[Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, pitch) * Quaternion(Vector3.BACK, 0.22 * lean), Vector3(0.45 * side, 0, 0)],
		[arm_l, Vector3.ZERO], [arm_r, Vector3.ZERO], [leg_l, Vector3.ZERO], [leg_r, Vector3.ZERO]]
	model.rotation.x = 0.0
	if skin_id != "default":
		_pose_bones(frame)
	else:
		_apply_frame(frame)

func _kiss_hearts(ms: float) -> void:
	if ms > 1700.0 and not _act_done.has("h1"):
		_act_done["h1"] = true
		_hearts(3)
	if ms > 2900.0 and not _act_done.has("h2"):
		_act_done["h2"] = true
		_hearts(4)

# floating hearts above the head
func _hearts(n: int) -> void:
	for i in n:
		var l := Label3D.new()
		l.text = "♥"
		l.modulate = Color(1.0, 0.3, 0.5)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.pixel_size = 0.006
		l.font_size = 64
		l.outline_size = 8
		l.position = Vector3(randf_range(-0.5, 0.5), 2.0 + randf_range(0.0, 0.3), randf_range(0.3, 0.9))
		add_child(l)
		var tw := l.create_tween()
		tw.set_parallel(true)
		tw.tween_property(l, "position:y", l.position.y + 1.4, 1.6).set_delay(i * 0.18)
		tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(1.1 + i * 0.18)
		tw.chain().tween_callback(l.queue_free)

# orbiting stars over the head while dizzy
func _set_dizzy(on: bool) -> void:
	if not on:
		if _dizzy:
			_dizzy.queue_free()
			_dizzy = null
		return
	if _dizzy == null:
		_dizzy = Node3D.new()
		_dizzy.position.y = 2.15
		for i in 5:
			var m := MeshInstance3D.new()
			var s := SphereMesh.new()
			s.radius = 0.07
			s.height = 0.14
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("#fde047")
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			s.material = mat
			m.mesh = s
			var ang := TAU * i / 5.0
			m.position = Vector3(cos(ang) * 0.5, sin(i * 2.0) * 0.05, sin(ang) * 0.5)
			_dizzy.add_child(m)
		add_child(_dizzy)
	_dizzy.rotation = Vector3(-rotation.x, _dizzy.rotation.y + 0.18, 0.0)   # stay level while the body lies down

# planted (partner acts): the torso bends at the hips and the legs do not turn with it
func _apply_frame(frame: Array, planted := false) -> void:
	# every part turns with the torso, the head around the neck (same maths as the web game)
	var torso_turn: Quaternion = frame[0][0]
	var torso_move: Vector3 = frame[0][1]
	var origin: Vector3 = rest["Torso"]
	if planted:
		var hip := Vector3(0, (rest["LegL"] as Vector3).y - origin.y, 0)
		torso_move += hip - torso_turn * hip
	var torso := model.get_node("Torso") as Node3D
	torso.position = origin + torso_move
	torso.quaternion = torso_turn
	for n in range(1, Emotes.PARTS.size()):
		var turn: Quaternion = frame[n][0]
		var at: Vector3 = rest[Emotes.PARTS[n]]
		var joint := Vector3(0, 3.72, 0) if Emotes.PARTS[n] == "Head" else at
		var node := model.get_node(Emotes.PARTS[n]) as Node3D
		node.position = torso_turn * (turn * (at - joint) + joint + frame[n][1] - origin) + origin + torso_move
		node.quaternion = torso_turn * turn
		if planted and n >= 4:   # legs
			node.position = at + frame[n][1]
			node.quaternion = turn

# The .glb skins face the same way; their "L" bones are on +x (our "r" side).
# Bones: hips > spine > head/armL/armR, hips > legL/legR. Emotes drive the hips (Torso) and head too.
func _pose_bones(frame: Array = [], planted := false) -> void:
	var down := 1.45 if skin_id == "furry" else 0.0
	# emote offsets are in blocky units; bone positions are in model units (before model.scale)
	var unit := (HEIGHT / Blocky.UNITS_TALL) / maxf(model.scale.x, 0.0001)
	var twist: float = (float(pose["arm_r"]) - float(pose["arm_l"])) * 0.14   # walking: shoulders swing against the hips
	for s in model.find_children("*", "Skeleton3D", true, false):
		var skeleton := s as Skeleton3D
		var hips := skeleton.find_bone("hips")
		if hips >= 0:
			var rest_pose := skeleton.get_bone_rest(hips)
			var turn := Quaternion.IDENTITY
			var move := Vector3.ZERO
			if not frame.is_empty():
				turn = frame[0][0]
				move = frame[0][1] * unit
			skeleton.set_bone_pose_rotation(hips, rest_pose.basis.get_rotation_quaternion() * turn)
			skeleton.set_bone_pose_position(hips, rest_pose.origin + move)
		var spine := skeleton.find_bone("spine")
		if spine >= 0:
			var base := skeleton.get_bone_rest(spine).basis.get_rotation_quaternion()
			skeleton.set_bone_pose_rotation(spine, base * Quaternion(Vector3.UP, twist if frame.is_empty() else 0.0))
		var head := skeleton.find_bone("head")
		if head >= 0:
			var rest_pose := skeleton.get_bone_rest(head)
			var turn := Quaternion(Vector3.UP, -twist * 0.8)
			var move := Vector3.ZERO
			if not frame.is_empty():
				turn = frame[1][0]
				move = frame[1][1] * unit
			skeleton.set_bone_pose_rotation(head, rest_pose.basis.get_rotation_quaternion() * turn)
			skeleton.set_bone_pose_position(head, rest_pose.origin + move)
		# bone, walk pose, emote part, T-pose correction
		for item in [["armL", "arm_r", 3, -down], ["armR", "arm_l", 2, down], ["legL", "leg_r", 5, 0.0], ["legR", "leg_l", 4, 0.0]]:
			var bone := skeleton.find_bone(item[0])
			if bone >= 0:
				var rest_pose := skeleton.get_bone_rest(bone)
				var base := rest_pose.basis.get_rotation_quaternion()
				var turn: Quaternion = Quaternion(Vector3.RIGHT, pose[item[1]]) if frame.is_empty() else frame[item[2]][0]
				var posed := base * turn * Quaternion(Vector3.BACK, item[3])
				var move := Vector3.ZERO if frame.is_empty() else (frame[item[2]][1] as Vector3) * unit
				if planted and item[2] >= 4:   # undo the hips, the feet stay
					var back: Quaternion = (frame[0][0] as Quaternion).inverse()
					posed = back * posed
					move -= back * ((frame[0][1] as Vector3) * unit)
				skeleton.set_bone_pose_rotation(bone, posed)
				skeleton.set_bone_pose_position(bone, rest_pose.origin + move)
		var tail := skeleton.find_bone("tail")
		if tail >= 0:
			var base := skeleton.get_bone_rest(tail).basis.get_rotation_quaternion()
			skeleton.set_bone_pose_rotation(tail, base * Quaternion(Vector3.UP, 0.22 * sin(clock * 2.6)))

func _rebuild() -> void:
	stop_emote()
	_face = null
	if model:
		remove_child(model)
		model.queue_free()
		model = null
	if skin_id == "default":
		model = Blocky.build(look)
		rest.clear()
		for part in Emotes.PARTS:
			rest[part] = (model.get_node(part) as Node3D).position
		var tall := clampf(float(look.get("body", {}).get("height", 1.0)), 0.9, 1.1)
		model.scale = Vector3.ONE * (tall * HEIGHT / Blocky.UNITS_TALL)
		add_child(model)
		_sk_base = model.transform
		var cface := Face.new()
		if cface.setup_classic(model.get_node_or_null("Head") as Node3D):
			_face = cface
		else:
			cface.free()
		return
	var scene := load(SKINS[skin_id]["path"]) as PackedScene
	if scene == null:
		return
	model = scene.instantiate() as Node3D
	add_child(model)
	_fit()
	if skin_id == "furry":
		_lower_arms(1.45)
	_sk_base = model.transform
	var face := Face.new()
	if face.setup(model, skin_id):
		_face = face
	else:
		face.free()

# Step 16 - mood of the face from what the character is doing (emote, partner act, jump, skate / dragon).
func _update_face(airborne: bool, delta: float) -> void:
	if _face == null:
		return
	_air_time = _air_time + delta if airborne else 0.0
	var mood := Face.mood_for(emote_id, act_type, _air_time)
	if mood == "neutral" and (skating or seated or sit_mode != ""):
		mood = "smile"
	_face.set_mood(mood)

func _fit() -> void:
	var box := AABB()
	var first := true
	var to_local := global_transform.affine_inverse()
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = to_local * m.global_transform * m.get_aabb()
		box = a if first else box.merge(a)
		first = false
	if box.size.y > 0.001:
		var k := HEIGHT / box.size.y
		model.scale = Vector3.ONE * k
		model.position.y = -box.position.y * k

# The furry model is made in a T-pose; bring its arms down like the web version does.
func _lower_arms(angle: float) -> void:
	for s in model.find_children("*", "Skeleton3D", true, false):
		var skeleton := s as Skeleton3D
		for pair in [["armL", -angle], ["armR", angle]]:
			var bone := skeleton.find_bone(pair[0])
			if bone >= 0:
				var base := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
				skeleton.set_bone_pose_rotation(bone, base * Quaternion(Vector3.BACK, pair[1]))
