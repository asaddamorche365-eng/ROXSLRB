extends Node3D
# Step 2.3 - shows a skin .glb on a turntable; buttons switch skin. Replaced by the real lobby in Step 3.

const SKINS := {
	"Boy": "res://assets/models/skin_boy.glb",
	"Girl": "res://assets/models/skin_girl.glb",
	"Furry": "res://assets/models/skin_furry.glb",
}

var holder: Node3D
var current: Node3D
var info: Label

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#6cb8f5")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 0.5
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -30, 0)
	add_child(sun)

	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.0, 3.2)
	cam.rotation_degrees = Vector3(-6, 0, 0)
	add_child(cam)

	holder = Node3D.new()
	add_child(holder)

	var layer := CanvasLayer.new()
	add_child(layer)
	var box := HBoxContainer.new()
	box.position = Vector2(24, 20)
	box.add_theme_constant_override("separation", 16)
	layer.add_child(box)
	for n in SKINS.keys():
		var b := Button.new()
		b.text = n
		b.custom_minimum_size = Vector2(150, 70)
		b.add_theme_font_size_override("font_size", 28)
		b.pressed.connect(show_skin.bind(n))
		box.add_child(b)
	info = Label.new()
	info.position = Vector2(24, 110)
	info.add_theme_font_size_override("font_size", 24)
	layer.add_child(info)

	add_child(preload("res://scripts/updater.gd").new())
	show_skin("Boy")

func show_skin(skin: String) -> void:
	if current:
		current.queue_free()
	var scene := load(SKINS[skin]) as PackedScene
	if scene == null:
		info.text = "failed to load " + skin
		return
	current = scene.instantiate()
	holder.add_child(current)
	# fit the model to ~1.8 m tall and stand it on y=0
	var box := _bounds(current)
	if box.size.y > 0.001:
		var k := 1.8 / box.size.y
		current.scale = Vector3.ONE * k
		current.position.y = -box.position.y * k
	info.text = "%s  (%.2f m tall before scaling)" % [skin, box.size.y]

func _bounds(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var a := mi.global_transform * mi.get_aabb()
		out = a if first else out.merge(a)
		first = false
	return out

func _process(delta: float) -> void:
	holder.rotate_y(delta * 0.8)
