extends Node
func stat(tag: String) -> void:
	var rs := RenderingServer
	print("STAT ", tag, " dc=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, "k")
func go(w: Node, cam: Camera3D, name: String, ppos: Vector3, cpos: Vector3, look: Vector3, wait := 7.0) -> void:
	w.player.global_position = ppos
	await get_tree().create_timer(wait).timeout
	cam.global_position = cpos
	cam.look_at(look)
	for i in 5: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/sb_%s.png" % name)
	var sb = w.get_node_or_null("snow_base")
	print("SHOT ", name, " live cells=", sb.live.size() if sb else -1, " jobs=", sb._jobs.size() if sb else -1)
	stat(name)
func _ready() -> void:
	var prof: String = OS.get_cmdline_user_args()[0]
	Save.set_value("solo_map", "meadow"); Save.set_value("graphics", prof)
	var w: Node = load("res://scenes/solo.tscn").instantiate(); add_child(w)
	for i in 40: await get_tree().process_frame
	if w.get("sky_cycle") != null: w.sky_cycle.override_time = 0.5
	var cam := Camera3D.new(); cam.fov = 65; cam.far = 900; w.add_child(cam); cam.make_current()
	var B := Vector3(-250, 0, -1100)
	await go(w, cam, "centre", B + Vector3(-120, 2, 120), B + Vector3(-120, 45, 190), B + Vector3(-120, 0, 90))
	await go(w, cam, "street", B + Vector3(-120, 2, 120), B + Vector3(-110, 2.5, 140), B + Vector3(-125, 5, 100), 1.0)
	await go(w, cam, "east", B + Vector3(120, 2, -40), B + Vector3(120, 60, 40), B + Vector3(120, 0, -40))
	get_tree().quit()
