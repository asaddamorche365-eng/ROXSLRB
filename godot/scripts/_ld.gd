extends Node
func dc() -> Array:
	var rs := RenderingServer
	return [rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000]
func _ready() -> void:
	Save.set_value("solo_map", "meadow"); Save.set_value("graphics", "high")
	var w: Node = load("res://scenes/solo.tscn").instantiate(); add_child(w)
	for i in 30: await get_tree().process_frame
	await get_tree().create_timer(10.0).timeout
	for i in 6: await get_tree().process_frame
	var a := dc()
	print("SH shadows as is: dc=", a[0], " tris=", a[1], "k")
	var lights := w.find_children("*", "DirectionalLight3D", true, false)
	var states := []
	for l in lights: states.append([l, l.shadow_enabled]); l.shadow_enabled = false
	for i in 6: await get_tree().process_frame
	var b := dc()
	print("SH ", lights.size(), " directional lights, shadows off: dc=", b[0], " tris=", b[1], "k  (were: ", states.map(func(s): return s[1]), ")")
	for s in states: s[0].shadow_enabled = s[1]
	var sky = w.get("sky_cycle")
	get_tree().quit()
