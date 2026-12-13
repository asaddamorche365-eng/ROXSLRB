extends Node
# HTTP helper for the Cloudflare Worker. Usage:
#   var r = await Net.request("POST", "/api/login", {"name": "x"})   # -> {"ok": bool, "code": int, "data": Variant}
# The login token (if any) is sent as "Authorization: Bearer <token>". Endpoint names are listed in godot-plan/API.md (Step 3.1).

var token: String = ""

func _ready() -> void:
	token = str(Save.get_value("token", ""))
	# "Remember login" off (lobby settings): the login is dropped when the app starts again
	if not bool(Save.get_value("remember", true)):
		set_token("")

func set_token(t: String) -> void:
	token = t
	Save.set_value("token", t)

func request(method: String, path: String, body: Variant = null) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 15.0
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json"])
	if token != "":
		headers.append("Authorization: Bearer " + token)
	var m := HTTPClient.METHOD_GET
	match method.to_upper():
		"POST": m = HTTPClient.METHOD_POST
		"PUT": m = HTTPClient.METHOD_PUT
		"DELETE": m = HTTPClient.METHOD_DELETE
	var payload := "" if body == null else JSON.stringify(body)
	var err := http.request(Config.SERVER + path, headers, m, payload)
	if err != OK:
		http.queue_free()
		return {"ok": false, "code": 0, "data": null}
	var res: Array = await http.request_completed
	http.queue_free()
	var text: String = (res[3] as PackedByteArray).get_string_from_utf8()
	var data: Variant = JSON.parse_string(text) if text != "" else null
	var code: int = res[1]
	return {"ok": res[0] == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300, "code": code, "data": data}
