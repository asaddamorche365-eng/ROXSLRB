extends Node
func stat() -> Array:
	var rs := RenderingServer
	return [rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000]
func settle() -> void:
	for i in 12: await get_tree().process_frame
func _ready() -> void:
	var prof: String = OS.get_cmdline_user_args()[0]
	var at := Vector3(float(OS.get_cmdline_user_args()[1]), 0.5, float(OS.get_cmdline_user_args()[2]))
	Save.set_value("solo_map", "meadow"); Save.set_value("graphics", prof)
	var w: Node = load("res://scenes/solo.tscn").instantiate(); add_child(w)
	for i in 60: await get_tree().process_frame
	await get_tree().create_timer(4.0).timeout
	if w.get("sky_cycle") != null: w.sky_cycle.override_time = 0.5
	w.player.global_position = at
	await get_tree().create_timer(5.0).timeout
	await settle()
	var base := stat()
	print("PERF ", prof, " at ", at, " TOTAL dc=", base[0], " tris=", base[1], "k")
	var rows := []
	for c in w.get_children():
		if c is Node3D and c.has_meta("chunk"):
			var was: bool = c.visible
			c.visible = false
			await settle()
			var s := stat()
			c.visible = was
			rows.append([c.name, base[0] - s[0], base[1] - s[1]])
	rows.sort_custom(func(a, b): return a[1] > b[1])
	for r in rows: print("PERF   ", r[0], " dc ", r[1], " tris ", r[2], "k")
	get_tree().quit()
