extends Node
func shot(name: String) -> void:
	await get_tree().create_timer(0.4).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/vh_%s.png" % name)
func _ready() -> void:
	Save.set_value("solo_map", "meadow"); Save.set_value("graphics", "high")
	var w: Node = load("res://scenes/solo.tscn").instantiate(); add_child(w)
	for i in 40: await get_tree().process_frame
	if w.get("sky_cycle") != null: w.sky_cycle.override_time = 0.5
	var cam := Camera3D.new(); cam.fov = 60; cam.far = 1500; w.add_child(cam); cam.make_current()
	# Meadow start
	var sp: Vector3 = w.spawn
	var n := 0
	for c in w.get_children():
		if c.get("riding") != null or c.get("driving") != null: n += 1
	print("VEH meadow vehicles ", n)
	cam.global_position = sp + Vector3(16, 2.5, 4); cam.look_at(sp + Vector3(9, 0.5, -4))
	await shot("meadow")
	# Snow base entrance
	w.player.global_position = Vector3(-250, 2, -838)
	await get_tree().create_timer(6.0).timeout
	var sb = w.get_node("snow_base")
	var m := 0
	for c in sb.get_children():
		if c.get("riding") != null or c.get("driving") != null: m += 1
	print("VEH base vehicles ", m)
	cam.global_position = Vector3(-250, 3.0, -815); cam.look_at(Vector3(-250, 0.6, -853))
	await shot("base")
	# ride a base bike north along the entrance and test collisions with the world
	var bk = null
	for c in sb.get_children():
		if c.get("riding") != null and bk == null: bk = c
	var b: Node3D = bk
	print("VEH base bike at ", b.global_position, " floor ", b.is_on_floor())
	w.player.global_position = b.global_position + Vector3(1.4, 0.3, 0)
	for i in 8: await get_tree().process_frame
	b.toggle()
	w.controls.move = Vector2(0, 1)
	var p0 := b.global_position
	for i in 160: await get_tree().physics_frame
	print("VEH bike on the base ground: speed ", snappedf(b.speed, 0.1), " moved ", snappedf(b.global_position.distance_to(p0), 0.1))
	get_tree().quit()
