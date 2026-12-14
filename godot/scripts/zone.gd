extends Node3D
# Step 14 - the web game zones in the open world. One script; the chunk's name (= maps.gd id) picks
# the builder. Each zone is one merged mesh (builder.gd), so it stays cheap on a phone.
const Builder := preload("res://scripts/builder.gd")
const SPAWN := Vector3(0, 0.2, 0)
# paved / water parts (local x, z): the world grass keeps off them (landscape.gd)
const PAVED := {
	"downtown": [Rect2(-30, -30, 60, 60)], "stadium": [Rect2(-26, -20, 52, 40)],
	"hoops": [Rect2(-11, -14, 22, 28)], "carnival": [Rect2(-20, -16, 40, 32)],
	"beach": [Rect2(-200, -14, 400, 82)], "couple": [Rect2(-5, -5, 10, 10)],
	"campground": [Rect2(-6, -6, 12, 12)], "sakura": [Rect2(-19, -15, 14, 14)],
	"suburbs": [Rect2(-22, -19, 9, 10), Rect2(-4.5, -19, 9, 10), Rect2(13, -19, 9, 10),
		Rect2(-22, 9, 9, 10), Rect2(-4.5, 9, 9, 10), Rect2(13, 9, 9, 10)],
}
const SLAB := -0.01    # flat ground paint: top at y = 0, under the roads

var spin: Node3D
var cabins: Array = []
var angle := 0.0

func _ready() -> void:
	var b := Builder.new()
	call("_" + str(name), b)
	b.commit(self)

func flat(b, x: float, z: float, w: float, d: float, color: String, lift := 0.0) -> void:
	b.box(Vector3(x, SLAB + lift, z), Vector3(w, 0.02, d), color)

func _sakura(b) -> void:
	flat(b, -12, -8, 14, 14, "#4aa3df")                       # pond
	for i in 22:
		var a := i * TAU / 22.0
		b.tree(Vector3(cos(a) * 25.0, 0, sin(a) * 25.0), 1.0 + (i % 3) * 0.15, "#f9a8d4" if i % 2 == 0 else "#fbcfe8")
	for p in [Vector2(8, -10), Vector2(12, 8), Vector2(-9, 11)]:
		b.tree(Vector3(p.x, 0, p.y), 1.3, "#f472b6")
		b.bench(Vector3(p.x, 0, p.y + 3.0), PI)
	for x in [-3.0, 3.0]:                                     # torii gate at the entrance
		b.cyl(Vector3(x, 0, 20), 0.35, 5.0, "#dc2626", true)
	b.box(Vector3(0, 5.1, 20), Vector3(8.4, 0.45, 0.6), "#dc2626")
	b.box(Vector3(0, 4.3, 20), Vector3(7.0, 0.3, 0.4), "#b91c1c")

func _couple(b) -> void:
	flat(b, 0, 0, 10, 10, "#e7d3c1")
	for i in 40:                                              # heart of flowers
		var t := i * TAU / 40.0
		var p := Vector2(16.0 * pow(sin(t), 3), -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))) * 0.75
		b.ball(Vector3(p.x, 0.25, p.y), 0.45, "#e11d48" if i % 2 == 0 else "#fb7185")
	for i in 6:                                               # gazebo
		var a := i * TAU / 6.0
		b.cyl(Vector3(cos(a) * 3.6, 0, sin(a) * 3.6), 0.14, 3.2, "#f8fafc", true)
	b.cyl(Vector3(0, 3.2, 0), 4.6, 1.8, "#f43f5e", false, 0.0, 6)
	b.bench(Vector3(0, 0, -1.2))
	for p in [Vector2(-17, -8), Vector2(17, -8), Vector2(-15, 13), Vector2(15, 13)]:
		b.tree(Vector3(p.x, 0, p.y), 1.2, "#f9a8d4")
		b.bench(Vector3(p.x * 0.75, 0, p.y * 0.75), atan2(-p.x, -p.y))
		b.lamp(Vector3(p.x * 0.55, 0, p.y * 0.55))

func _downtown(b) -> void:
	flat(b, 0, 0, 60, 60, "#6b7280")
	var colors := ["#94a3b8", "#60a5fa", "#f59e0b", "#a78bfa", "#cbd5e1", "#34d399", "#f87171", "#38bdf8"]
	var i := 0
	for x in [-22.0, -8.0, 8.0, 22.0]:
		for z in [-21.0, 0.0, 21.0]:
			if z == 0.0 and (absf(x) < 10.0 or x > 20.0):
				continue                                      # open square in the middle, way in from the east
			var h := 9.0 + float((i * 7) % 16)
			b.box(Vector3(x, h / 2.0, z), Vector3(9, h, 10), colors[i % colors.size()], true)
			for f in int(h / 3.0):
				b.box(Vector3(x, 2.0 + f * 3.0, z), Vector3(9.1, 1.1, 10.1), "#1e293b")
			b.box(Vector3(x, h + 0.3, z), Vector3(5, 0.6, 5), "#475569")
			i += 1
	for x in [-4.0, 4.0]:
		b.lamp(Vector3(x, 0, -4))
		b.lamp(Vector3(x, 0, 4))

func _stadium(b) -> void:
	flat(b, 0, 0, 52, 40, "#9ca3af")
	flat(b, 0, 0, 36, 22, "#2f9e44", 0.004)
	for r in [[0.0, 0.0, 0.2, 22.0], [-18.0, 0.0, 0.2, 22.0], [18.0, 0.0, 0.2, 22.0], [0.0, -11.0, 36.0, 0.2], [0.0, 11.0, 36.0, 0.2]]:
		flat(b, r[0], r[1], r[2], r[3], "#ffffff", 0.008)
	for side in [-1.0, 1.0]:
		for z in [-3.5, 3.5]:
			b.cyl(Vector3(side * 17.6, 0, z), 0.12, 2.6, "#ffffff", true)
		b.box(Vector3(side * 17.6, 2.6, 0), Vector3(0.2, 0.2, 7.2), "#ffffff")
		for s in 4:                                           # stands
			var h := 0.7 * (s + 1)
			b.box(Vector3(0, h / 2.0, side * (12.8 + s * 1.5)), Vector3(36, h, 1.5), "#ef4444" if side < 0 else "#3b82f6", true)
		for x in [-23.0, 23.0]:
			b.cyl(Vector3(x, 0, side * 17.0), 0.25, 11.0, "#475569", true)
			b.box(Vector3(x, 11.3, side * 17.0), Vector3(2.4, 1.0, 0.5), "#fef9c3")
	b.ball(Vector3(0, 0.35, 0), 0.35, "#f8fafc")

func _hoops(b) -> void:
	flat(b, 0, 0, 22, 28, "#c2703d")
	flat(b, 0, 0, 22, 0.2, "#ffffff", 0.006)
	for side in [-1.0, 1.0]:
		b.cyl(Vector3(0, 0, side * 13.0), 0.18, 3.4, "#374151", true)
		b.box(Vector3(0, 3.6, side * 12.6), Vector3(2.2, 1.4, 0.15), "#f8fafc", true)
		for s in [[0.0, -0.45, 0.9, 0.08], [0.0, 0.45, 0.9, 0.08], [-0.45, 0.0, 0.08, 0.9], [0.45, 0.0, 0.08, 0.9]]:
			b.box(Vector3(s[0], 3.15, side * 12.0 + s[1]), Vector3(s[2], 0.08, s[3]), "#f97316")
	b.ball(Vector3(2, 0.4, 3), 0.4, "#ea580c")
	for x in [-13.0, 13.0]:
		b.bench(Vector3(x, 0, 0), -signf(x) * PI / 2.0)

func _carnival(b) -> void:
	flat(b, 0, 0, 40, 32, "#d6b98c")
	for x in [-4.6, 4.6]:                                     # ferris wheel legs
		b.box(Vector3(x, 6.0, -10), Vector3(0.6, 12.4, 0.6), "#64748b", true)
	b.box(Vector3(0, 12.0, -10), Vector3(9.8, 0.4, 0.4), "#334155")
	var colors := ["#ef4444", "#3b82f6", "#f59e0b", "#22c55e"]
	for i in 4:                                               # tents
		var p := Vector3(-14.0 + i * 9.5, 0, 9)
		b.cyl(p, 2.6, 2.4, "#f8fafc", true)
		b.cyl(p + Vector3(0, 2.4, 0), 3.2, 2.2, colors[i], false, 0.0)
	for x in [-16.0, 16.0]:
		b.box(Vector3(x, 0.6, -2), Vector3(3, 1.2, 2), "#b45309", true)
		b.box(Vector3(x, 2.8, -2), Vector3(3.6, 0.3, 2.6), "#e11d48")
		for k in [-1.4, 1.4]:
			b.cyl(Vector3(x + k, 0, -2), 0.08, 2.8, "#e5e7eb")
	spin = Node3D.new()
	spin.position = Vector3(0, 12.0, -10)
	add_child(spin)
	var w := Builder.new()
	for i in 24:
		var a := i * TAU / 24.0
		w.box(Vector3(cos(a), sin(a), 0) * 9.0, Vector3(0.35, 0.35, 0.35), "#f8fafc")
		w.box(Vector3(cos(a), sin(a), 0) * 8.4, Vector3(0.3, 0.3, 0.3), "#facc15")
	for i in 8:
		var a := i * TAU / 8.0
		for r in 12:
			w.box(Vector3(cos(a), sin(a), 0) * (r * 0.75), Vector3(0.22, 0.22, 0.22), "#94a3b8")
	w.commit(spin)
	for i in 8:
		var cab := Node3D.new()
		var k := Builder.new()
		k.box(Vector3(0, -0.9, 0), Vector3(1.5, 1.0, 1.2), colors[i % 4])
		k.box(Vector3(0, -0.2, 0), Vector3(1.7, 0.15, 1.4), "#f8fafc")
		k.commit(cab)
		add_child(cab)
		cabins.append(cab)

func _campground(b) -> void:
	flat(b, 0, 0, 12, 12, "#8a6a45")
	b.cyl(Vector3.ZERO, 0.9, 0.3, "#57534e", true)
	b.cyl(Vector3(0, 0.3, 0), 0.6, 1.3, "#f97316", false, 0.0)
	b.cyl(Vector3(0, 0.3, 0), 0.32, 0.9, "#fde047", false, 0.0)
	for i in 4:
		var a := i * TAU / 4.0 + 0.4
		b.box(Vector3(cos(a) * 3.2, 0.25, sin(a) * 3.2), Vector3(2.2, 0.5, 0.5), "#6b4a2b", true, -a + PI / 2.0)
	var colors := ["#0ea5e9", "#f97316", "#84cc16", "#a855f7"]
	var spots := [Vector2(-10, -6), Vector2(10, -7), Vector2(-9, 9), Vector2(11, 8)]
	for i in 4:
		b.roof(Vector3(spots[i].x, 0, spots[i].y), Vector3(4.2, 2.4, 3.6), colors[i])
	for i in 40:
		var a := i * 2.4
		var r := 17.0 + float(i % 5) * 2.6
		if not (cos(a) < -0.85):                              # keep the way in open
			b.pine(Vector3(cos(a) * r, 0, sin(a) * r), 1.0 + (i % 3) * 0.3)

func _suburbs(b) -> void:
	var walls := ["#fde68a", "#bfdbfe", "#fecaca", "#bbf7d0", "#e9d5ff", "#fed7aa"]
	var i := 0
	for z in [-14.0, 14.0]:
		var face := -signf(z)
		for x in [-17.5, 0.0, 17.5]:
			flat(b, x, z, 9, 10, "#b9b2a6")
			b.box(Vector3(x, 2.0, z), Vector3(7, 4, 6), walls[i], true)
			b.roof(Vector3(x, 4.0, z), Vector3(8, 2.4, 7), "#9f3a2d")
			b.box(Vector3(x, 1.2, z + face * 3.05), Vector3(1.3, 2.4, 0.1), "#7c4a21")
			for k in [-2.2, 2.2]:
				b.box(Vector3(x + k, 2.3, z + face * 3.05), Vector3(1.4, 1.2, 0.1), "#7dd3fc")
			for k in [-4.5, 4.5]:
				b.box(Vector3(x + k, 0.45, z - face * 1.0), Vector3(0.15, 0.9, 8), "#f8fafc", true)
			b.tree(Vector3(x + 6.5, 0, z - face * 4.0), 0.8, "#3f9b46")
			i += 1
	for x in [-20.0, -7.0, 7.0, 20.0]:
		b.lamp(Vector3(x, 0, 3.2))

func _beach(b) -> void:
	flat(b, 0, 11, 400, 50, "#ecd9a0")
	flat(b, 0, 52, 400, 32, "#2f8fd0", 0.004)
	flat(b, 0, 36.6, 400, 1.2, "#e8f6ff", 0.008)
	var colors := ["#ef4444", "#3b82f6", "#f59e0b", "#a855f7", "#14b8a6"]
	for i in 10:
		var x := -58.0 + i * 12.5 + (5.0 if i > 4 else 0.0)
		var z := 8.0 + float(i % 3) * 6.0
		b.cyl(Vector3(x, 0, z), 0.08, 2.4, "#e5e7eb", true)
		b.cyl(Vector3(x, 2.2, z), 1.8, 0.7, colors[i % 5], false, 0.0)
		b.box(Vector3(x + 1.6, 0.12, z), Vector3(1.0, 0.2, 2.2), colors[(i + 2) % 5])
	for i in 14:                                              # palms
		var p := Vector3(-91.0 + i * 14.0, 0, -8.0 if i % 2 == 0 else -3.0)
		if absf(p.x) > 6.0:
			b.cyl(p, 0.3, 5.0, "#8b6b3f", true, 0.18)
			for k in 5:
				var a := k * TAU / 5.0
				b.box(p + Vector3(cos(a) * 1.3, 4.95, sin(a) * 1.3), Vector3(2.6, 0.12, 0.7), "#2f9e44", false, -a)
	var at := Vector3(55, 0, 24)                              # lighthouse
	b.cyl(at, 4.0, 1.2, "#78716c", true)
	for s in 6:
		b.cyl(at + Vector3(0, 1.2 + s * 2.6, 0), 2.6 - s * 0.22, 2.6, "#dc2626" if s % 2 == 0 else "#f8fafc", true, 2.6 - (s + 1) * 0.22, 12)
	b.cyl(at + Vector3(0, 16.8, 0), 1.7, 1.6, "#fef08a", false, -1.0, 12)
	b.cyl(at + Vector3(0, 18.4, 0), 2.0, 1.4, "#991b1b", false, 0.0, 12)

func _process(delta: float) -> void:
	if spin == null:
		return
	angle += delta * 0.18
	spin.rotation.z = angle
	for i in cabins.size():
		var a := angle + i * TAU / 8.0
		cabins[i].position = spin.position + Vector3(cos(a), sin(a), 0) * 9.0
