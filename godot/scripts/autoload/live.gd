extends Node
# Step 8.1 - live map connection (WebSocket to the Durable Object). Protocol: godot-plan/API.md.
#   var r = await Live.join("ABC234")      # POST /api/rooms/:id/join (ticket) then connect; -> {"ok", "error"}
#   Live.send_state({...}) / Live.send_event(player_id, {...}) / Live.send_chat("hi")   # no-ops when not connected
#   Live.leave()
# Signals: welcomed, player_joined, player_left, state_received, event_received, chat_received, closed.
# Rate limits of the server (~40 msgs/s, 4096 bytes, chat 1 per 700 ms) are respected here: state is capped to 15/s.

signal welcomed(my_id: String, players: Array)
signal player_joined(id: String, name: String)
signal player_left(id: String)
signal state_received(id: String, st: Dictionary)
signal event_received(ev: Dictionary)          # ev has "from" = sender id
signal chat_received(id: String, name: String, text: String)
signal closed(code: int, reason: String)
# 17.1 test character: in loopback nothing goes to a server, what I send goes to scripts/test_bot.gd
signal bot_event(to_id: String, ev: Dictionary)
signal bot_chat(text: String)

const STATE_INTERVAL := 1.0 / 15.0
const PING_EVERY := 20.0
const MAX_BYTES := 4096

var ws_base := ""            # empty = Config.WS_SERVER (tests point it at a local server)
var room_id := ""
var room_info: Dictionary = {}   # {id,name,zone,max,visibility,...} from the join answer (the world picks its map from zone)
var my_id := ""
var max_players := 0
var players: Dictionary = {}  # id -> name (everyone in the map except me)
var loopback := false        # 17.1 - Solo Play with the test character (fake player "bot")
var connected := false       # true after "welcome"

var _ws: WebSocketPeer
var _open := false           # the socket is open (before welcome)
var _since_state := 0.0
var _since_ping := 0.0
var _last_chat := 0.0

func is_active() -> bool:
	return _ws != null

# Ask the server for a one-use ticket and open the socket. Returns when the socket is open or failed.
func join(id: String) -> Dictionary:
	leave()
	var r: Dictionary = await Net.request("POST", "/api/rooms/%s/join" % id.to_upper())
	if not r["ok"]:
		var msg := "Could not join (%d)" % int(r["code"])
		if r["data"] is Dictionary and r["data"].has("error"):
			msg = str(r["data"]["error"])
		elif int(r["code"]) == 409:
			msg = "Map is full"
		return {"ok": false, "error": msg}
	var ticket := str(r["data"].get("ticket", "")) if r["data"] is Dictionary else ""
	if ticket == "":
		return {"ok": false, "error": "No ticket from the server"}
	var res := connect_with_ticket(id.to_upper(), ticket)
	if res["ok"]:
		room_info = (r["data"].get("room", {}) as Dictionary) if r["data"].get("room") is Dictionary else {}
	return res

func connect_with_ticket(id: String, ticket: String) -> Dictionary:
	leave()
	room_id = id
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 17
	_ws.outbound_buffer_size = 1 << 17
	var base := ws_base if ws_base != "" else Config.WS_SERVER
	var err := _ws.connect_to_url("%s/ws/%s?ticket=%s" % [base, id, ticket.uri_encode()])
	if err != OK:
		_ws = null
		return {"ok": false, "error": "Could not start the connection (%d)" % err}
	_since_state = 0.0
	_since_ping = 0.0
	set_process(true)
	return {"ok": true, "error": ""}

# 17.1 - pretend to be in a 2-player map with a fake player "bot"
func start_loopback() -> void:
	leave()
	loopback = true
	my_id = "me"
	max_players = 2
	players = {"bot": "Test Bot"}
	connected = true
	welcomed.emit(my_id, [])

func stop_loopback() -> void:
	if not loopback:
		return
	loopback = false
	connected = false
	my_id = ""
	max_players = 0
	players.clear()
	player_left.emit("bot")

func leave() -> void:
	if loopback:
		stop_loopback()
	var was_active := _ws != null
	if _ws:
		_ws.close(1000, "bye")
	_reset()
	if was_active:
		closed.emit(1000, "bye")   # screens drop the other players

func _reset() -> void:
	_ws = null
	_open = false
	connected = false
	my_id = ""
	room_id = ""
	room_info = {}
	players.clear()
	set_process(false)

func _ready() -> void:
	set_process(false)

func _process(delta: float) -> void:
	if _ws == null:
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			_open = true
			while _ws.get_available_packet_count() > 0:
				_on_text(_ws.get_packet().get_string_from_utf8())
			_since_state += delta
			_since_ping += delta
			if _since_ping >= PING_EVERY:
				_since_ping = 0.0
				_send({"t": "ping"})
		WebSocketPeer.STATE_CLOSED:
			var code := _ws.get_close_code()
			var reason := _ws.get_close_reason()
			_reset()
			closed.emit(code, reason)

func _on_text(text: String) -> void:
	var m = JSON.parse_string(text)
	if typeof(m) != TYPE_DICTIONARY:
		return
	match str(m.get("t", "")):
		"welcome":
			my_id = str(m.get("id", ""))
			max_players = int(m.get("max", 0))
			players.clear()
			var list: Array = m.get("players", []) if m.get("players") is Array else []
			for p in list:
				if p is Dictionary and str(p.get("id", "")) != my_id:
					players[str(p["id"])] = str(p.get("name", "?"))
			connected = true
			welcomed.emit(my_id, list)
		"join":
			var id := str(m.get("id", ""))
			if id != my_id:
				players[id] = str(m.get("name", "?"))
				player_joined.emit(id, players[id])
		"left":
			var lid := str(m.get("id", ""))
			players.erase(lid)
			player_left.emit(lid)
		"s":
			if m.get("st") is Dictionary:
				state_received.emit(str(m.get("id", "")), m["st"])
		"e":
			if m.get("ev") is Dictionary:
				event_received.emit(m["ev"])
		"c":
			chat_received.emit(str(m.get("id", "")), str(m.get("name", "")), str(m.get("text", "")))
		_:
			pass   # pong and unknown types

func _send(msg: Dictionary) -> bool:
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return false
	var s := JSON.stringify(msg)
	if s.length() > MAX_BYTES:
		return false
	return _ws.send_text(s) == OK

# My state (position, rotation, animation, skin...). Call as often as you like; it is limited to 15/s.
func send_state(st: Dictionary) -> bool:
	if loopback or not connected or _since_state < STATE_INTERVAL:
		return false
	if not _send({"t": "s", "st": st}):
		return false
	_since_state = 0.0
	return true

func send_event(to_id: String, ev: Dictionary) -> void:
	if loopback:
		bot_event.emit(to_id, ev)
		return
	if connected:
		_send({"t": "e", "to": to_id, "ev": ev})

func send_chat(text: String) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if not connected or text.strip_edges() == "" or now - _last_chat < 0.75:
		return false
	_last_chat = now
	if loopback:
		bot_chat.emit(text)
		return true
	return _send({"t": "c", "text": text.substr(0, 200)})
