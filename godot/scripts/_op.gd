extends Node
func ray(w: Node, a: Vector3, b: Vector3) -> String:
	var r: Dictionary = w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b))
	return "hit " + str(r["position"]) if not r.is_empty() else "none"
func shot(w: Node, cam: Camera3D, name: String, p: Vector3, c: Vector3, look: Vector3) -> void:
	w.player.global_position = p
	cam.global_position = c; cam.look_at(look)
	await get_tree().create_timer(1.5).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/op_%s.png" % name)
func _ready() -> void:
	Save.set_value("solo_map", "meadow"); Save.set_value("graphics", "high")
	var w: Node = load("res://scenes/solo.tscn").instantiate(); add_child(w)
	for i in 60: await get_tree().process_frame
	await get_tree().create_timer(4.0).timeout
	for t in [["old west edge (-210,-100)", Vector3(-205, 5, -100)], ["east of the world (600,100)", Vector3(600, 5, 100)], ["north of base (-250,-2000)", Vector3(-250, 5, -2000)], ["near far edge (2400,-1500)", Vector3(2400, 5, -1500)], ["beach (0,170)", Vector3(0, 5, 170)]]:
		print("GROUND ", t[0], " ", ray(w, t[1], t[1] + Vector3(0, -10, 0)))
	print("WALL far east   ", ray(w, Vector3(2400, 1, -1500), Vector3(2600, 1, -1500)))
	print("WALL far north  ", ray(w, Vector3(0, 1, -2900), Vector3(0, 1, -3100)))
	print("WALL south shore", ray(w, Vector3(300, 1, 170), Vector3(300, 1, 200)))
	print("OPEN old west   ", ray(w, Vector3(-190, 1, -100), Vector3(-260, 1, -100)))
	if w.get("sky_cycle") != null: w.sky_cycle.override_time = 0.5
	var cam := Camera3D.new(); cam.fov = 70; cam.far = 4000; w.add_child(cam); cam.make_current()
	await shot(w, cam, "west", Vector3(-150, 2, -100), Vector3(-185, 4, -100), Vector3(-900, 3, -100))
	await shot(w, cam, "boulevard", Vector3(300, 2, 48), Vector3(280, 3, 48), Vector3(1500, 3, 48))
	await shot(w, cam, "shore", Vector3(100, 2, 150), Vector3(100, 4, 140), Vector3(100, 2, 600))
	get_tree().quit()
