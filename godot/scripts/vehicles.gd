extends RefCounted
# Step 21.3 - parked cars and bicycles. spawn(world, parent, list): list items are
# [kind, position in the parent's space, heading (rad, 0 = +Z, PI = north), colour index]; kind 0 = car, 1 = bicycle.
# Each vehicle gets its own Ride / Drive button (only the near one shows).
const Car := preload("res://scripts/car.gd")
const Bike := preload("res://scripts/bike.gd")

static func spawn(world: Node, parent: Node3D, list: Array) -> void:
	var player = world.get("player")
	var camera = world.get("camera")
	var ui = world.get("ui_layer")
	if player == null or camera == null or ui == null:
		return
	for item in list:
		var pos: Vector3 = item[1]
		var yaw: float = item[2]
		if int(item[0]) == 0:
			var car := Car.new()
			car.player = player
			car.camera = camera
			car.position = pos
			car.rotation.y = yaw
			parent.add_child(car)
			car.make_button(ui)
		else:
			var bike := Bike.new()
			bike.player = player
			bike.camera = camera
			bike.color_index = int(item[3])
			bike.position = pos
			bike.rotation.y = yaw
			bike.heading = yaw
			parent.add_child(bike)
			bike.make_button(ui)
