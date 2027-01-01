extends Node
# Step 8.2 - glue between the world and Live (scripts/autoload/live.gd): sends my state, shows everybody else.
# world.gd adds one of these to every map; it does nothing while there is no live connection.

const RemotePlayer := preload("res://scripts/remote_player.gd")
const Character := preload("res://scripts/character.gd")
const Graphics := preload("res://scripts/graphics.gd")
const LOOK_EVERY := 3.0         # skin + look are repeated this often so late joiners see them
# 11.4 - interest radius (horizontal metres). The room is the whole world and the server relays to
# everyone, so each phone does the filtering: far players are not drawn, and while nobody is near I
# only send a slow heartbeat.
const DRAW_MARGIN := 10.0       # hide this far beyond draw_radius (stops flicker)
const SEND_MARGIN := 25.0       # full send rate this far beyond draw_radius (before they can see me)
const FAR_EVERY := 1.0          # heartbeat while nobody is near
var draw_radius := 45.0 if Graphics.is_low() else 90.0
var _since_send := 99.0

var player: CharacterBody3D
var remotes: Dictionary = {}    # id -> RemotePlayer
var sitting: Node               # 9.5 - scripts/sitting.gd (my seat number)
var _since_look := 99.0

func _ready() -> void:
	Live.player_joined.connect(_on_joined)
	Live.player_left.connect(_on_left)
	Live.state_received.connect(_on_state)
	Live.closed.connect(func(_c, _r): _clear())
	Live.welcomed.connect(func(_id, _p): _since_look = 99.0)

func _exit_tree() -> void:
	if Live.player_joined.is_connected(_on_joined):
		Live.player_joined.disconnect(_on_joined)
	if Live.player_left.is_connected(_on_left):
		Live.player_left.disconnect(_on_left)
	if Live.state_received.is_connected(_on_state):
		Live.state_received.disconnect(_on_state)

func _physics_process(delta: float) -> void:
	if player == null or not Live.connected:
		return
	_since_look += delta
	_since_send += delta
	_update_interest()
	if _since_send < FAR_EVERY and not _anyone_near():
		return
	var ch: Node3D = player.character
	var st := {
		"v": 2,
		"x": snappedf(player.position.x, 0.01), "y": snappedf(player.position.y, 0.01), "z": snappedf(player.position.z, 0.01),
		"ry": snappedf(ch.rotation.y, 0.01),
		"air": not player.is_on_floor() and not ch.seated and not player.sitting,
		"sd": ch.seated,
		"sm": ch.sit_mode,   # 9.5 seat pose, seat number, stool legs, head turn
		"si": sitting.seat if sitting else -1,
		"st": ch.sit_stool,
		"hy": snappedf(ch.head_yaw, 0.01),
		"em": ch.emote_id,
		"fl": ch.flying,   # 16.1 flying (superman pose + lean)
		"ac": ch.act_type,   # 9.4 partner act (kiss/shy/kick/fall), so the others play the same pose
	}
	if player.board_mode > 0:   # 12.4 skateboard: 1 carried, 2 riding (+ speed, push, deck pitch)
		st["bd"] = player.board_mode
		st["bc"] = player.board_color
		if player.board_mode == 2:
			st["bs"] = snappedf(player.skate_speed, 0.1)
			st["bp"] = ch.skate_push
			st["bt"] = snappedf(ch.skate_pitch, 0.01)
	if player.in_car != null:   # 21.2 car / bicycle: vh 1 = car, 2 = bicycle (+ colour, speed, pedal angle)
		st["vh"] = 1
		st["vs"] = snappedf(float(player.in_car.get("speed")), 0.1)
		# Optional car model and front-wheel angle. Keep vh = 1 so
		# older clients still display a car with the correct seat pose.
		if int(player.in_car.get("model_index")) == 1:
			st["vm"] = 1
			st["va"] = snappedf(float(player.in_car.get("steer_angle")), 0.01)
	elif player.on_bike != null:
		st["vh"] = 2
		st["vc"] = player.on_bike.color_index
		st["vs"] = snappedf(player.on_bike.speed, 0.1)
		st["vp"] = snappedf(ch.bike_phase, 0.1)
	var dragon = get_parent().get("dragon_node")   # online dragon: the rider sends its pose every time
	if dragon != null and is_instance_valid(dragon) and dragon.seq > 0.0 and (dragon.riding or _since_look >= LOOK_EVERY):
		st["dg"] = {"p": dragon.net_pose(), "r": 1 if dragon.riding else 0, "q": dragon.seq}   # others: where it rests
	var with_look := _since_look >= LOOK_EVERY
	if with_look:
		var user: Dictionary = Save.get_value("user", {})
		st["sk"] = ch.skin_id
		st["lk"] = Character.to_avatar(str(user.get("username", "")), ch.look)
	if Live.send_state(st):   # false = rate limited: keep the look for the next one
		_since_send = 0.0
		if with_look:
			_since_look = 0.0

func _distance(at: Vector3) -> float:
	return Vector2(at.x - player.position.x, at.z - player.position.z).length()

# a player I have not heard from yet counts as near
func _anyone_near() -> bool:
	for id in Live.players:
		var r = remotes.get(id)
		if r == null or not is_instance_valid(r) or _distance(r.latest) < draw_radius + SEND_MARGIN:
			return true
	return false

func _update_interest() -> void:
	for r in remotes.values():
		if is_instance_valid(r):
			var d := _distance(r.latest)
			if r.near and d > draw_radius + DRAW_MARGIN:
				r.set_near(false)
			elif not r.near and d < draw_radius:
				r.set_near(true)

func _on_joined(_id: String, _name: String) -> void:
	_since_look = 99.0   # the newcomer gets my look at once

func _on_state(id: String, st: Dictionary) -> void:
	if id == Live.my_id:
		return
	if st.get("dg") is Dictionary:
		_dragon_state(id, st["dg"])
	var r = remotes.get(id)
	if r == null or not is_instance_valid(r):
		r = RemotePlayer.new()
		get_parent().add_child(r)
		r.setup(id, str(Live.players.get(id, "?")))
		r.viewer = player
		remotes[id] = r
		r.apply_state(st)
		if _distance(r.latest) > draw_radius:
			r.set_near(false)
		return
	r.apply_state(st)

# online dragon (see dragon.gd): state "dg" = {p: [x y z yaw speed vy], r: 1 while ridden, q: seq}. The rider
# drives it on every phone; with nobody on it the highest seq decides where it rests.
func _dragon_state(id: String, dg: Dictionary) -> void:
	var world := get_parent()
	var pose = dg.get("p")
	if not (pose is Array) or pose.size() < 6:
		return
	var net: Dictionary = world.dragon_net
	var q := float(dg.get("q", 0.0))
	var now := Time.get_ticks_msec()
	if int(dg.get("r", 0)) == 1:
		world.dragon_net = {"rider": true, "pose": pose, "seq": q, "at": now, "id": id, "applied": q}
	elif net.is_empty() or q > float(net["seq"]) or (net["rider"] and net["id"] == id):
		var applied := float(net.get("applied", 0.0)) if not net.is_empty() and q <= float(net["seq"]) else 0.0
		world.dragon_net = {"rider": false, "pose": pose, "seq": q, "at": now, "id": id, "applied": applied}

# 9.4 - someone's chat line: speech bubble over their head
func say(id: String, text: String) -> void:
	var r = remotes.get(id)
	if r and is_instance_valid(r):
		r.call("say", text)

func _on_left(id: String) -> void:
	var dn: Dictionary = get_parent().dragon_net
	if not dn.is_empty() and dn["id"] == id:
		dn["rider"] = false   # it stays where its rider left it
	var r = remotes.get(id)
	if r and is_instance_valid(r):
		(r as Node).queue_free()
	remotes.erase(id)

func _clear() -> void:
	for id in remotes.keys():
		_on_left(id)
