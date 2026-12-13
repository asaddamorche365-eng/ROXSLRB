extends RefCounted
# Step 5.4 - low-end phone profile. "low" draws the 3D world at 70% resolution and caps the
# frame rate at 45; the screen buttons and text stay sharp. Phones with under ~4.5 GB RAM
# start in "low"; Settings in the lobby can change it.

static func is_low() -> bool:
	var chosen := str(Save.get_value("graphics", ""))
	if chosen != "":
		return chosen == "low"
	var ram := int(OS.get_memory_info().get("physical", -1))
	return ram > 0 and ram < 4_500_000_000

static func apply(viewport: Viewport) -> void:
	var low := is_low()
	viewport.scaling_3d_scale = 0.7 if low else 1.0
	Engine.max_fps = 45 if low else 60
