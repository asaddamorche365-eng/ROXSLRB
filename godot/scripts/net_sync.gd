extends Node
# Step 8.2 - glue between the world and Live (scripts/autoload/live.gd): sends my state, shows everybody else.
# world.gd adds one of these to every map; it does nothing while there is no live connection.

const RemotePlayer := preload("res://scripts/remote_player.gd")
const Character := preload("res://scripts/character.gd")
const LOOK_EVERY := 3.0         # skin + look are repeated this often so late joiners see them

var player: CharacterBody3D
var remotes: Dictionary = {}    # id -> RemotePlayer
var sitting: Node               # 9.5 - scripts/sitting.gd (my seat number)
var _since_look := 99.0

func _ready() -> void:
	Live.player_left.connect(_on_left)
	Live.state_received.connect(_on_state)
	Live.closed.connect(func(_c, _r): _clear())
	Live.welcomed.connect(func(_id, _p): _since_look = 99.0)

func _exit_tree() -> void:
	if Live.player_left.is_connected(_on_left):
		Live.player_left.disconnect(_on_left)
	if Live.state_received.is_connected(_on_state):
		Live.state_received.disconnect(_on_state)

func _physics_process(delta: float) -> void:
	if player == null or not Live.connected:
		return
	_since_look += delta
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
		"ac": ch.act_type,   # 9.4 partner act (kiss/shy/kick/fall), so the others play the same pose
	}
	if _since_look >= LOOK_EVERY:
		var user: Dictionary = Save.get_value("user", {})
		st["sk"] = ch.skin_id
		st["lk"] = Character.to_avatar(str(user.get("username", "")), ch.look)
		_since_look = 0.0
	Live.send_state(st)

func _on_state(id: String, st: Dictionary) -> void:
	if id == Live.my_id:
		return
	var r = remotes.get(id)
	if r == null or not is_instance_valid(r):
		r = RemotePlayer.new()
		get_parent().add_child(r)
		r.setup(id, str(Live.players.get(id, "?")))
		r.viewer = player
		remotes[id] = r
	(r as Node3D).call("apply_state", st)

# 9.4 - someone's chat line: speech bubble over their head
func say(id: String, text: String) -> void:
	var r = remotes.get(id)
	if r and is_instance_valid(r):
		r.call("say", text)

func _on_left(id: String) -> void:
	var r = remotes.get(id)
	if r and is_instance_valid(r):
		(r as Node).queue_free()
	remotes.erase(id)

func _clear() -> void:
	for id in remotes.keys():
		_on_left(id)
