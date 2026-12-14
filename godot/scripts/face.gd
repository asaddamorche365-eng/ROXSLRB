extends Node3D
# Step 16 - animated face for the .glb skins (boy / girl / furry). Their faces are painted into the
# model and never move, so this adds small overlay shapes that follow the head bone:
#   - eyelids (skin coloured) that blink every few seconds and close for happy / calm / shy moods,
#   - closed-eye lines, "x" eyes, brows, and mouth shapes (smile, grin, frown, "o", pucker).
# Every shape is laid on the real face surface using assets/avatar/face_depth.json, a depth grid and the
# eye / mouth positions baked from the .glb files by tools/face/bake.py (same numbers as the preview).
# Character.animate() picks the mood from the emote / partner act / jump (Face.mood_for).
# Nothing here can break the character: if the data or the head bone is missing, setup() returns false.

# mood -> [eyes, brows, mouth]
#   eyes : open | half | closed | happy | cross      brows : "" | angry | sad | up
#   mouth: "" | smile | grin | frown | flat | o | pucker
const MOODS := {
	"neutral": ["open", "", ""],
	"happy": ["happy", "", "grin"],
	"smile": ["open", "", "smile"],
	"calm": ["closed", "", "smile"],
	"shy": ["half", "", "smile"],
	"angry": ["open", "angry", "frown"],
	"sad": ["open", "sad", "frown"],
	"surprise": ["open", "up", "o"],
	"kiss": ["happy", "", "pucker"],
	"dizzy": ["cross", "", "o"],
}
# emote id -> mood (an emote that is not listed smiles)
const EMOTE_MOOD := {
	"take_l": "sad", "threaten": "angry", "zombie": "dizzy",
	"sunbath": "calm", "float": "calm", "blossom": "calm", "bow": "calm",
	"kazotsky": "happy", "boogie": "happy", "surfer": "happy", "parrot": "happy", "break": "happy",
	"star": "happy", "neko": "happy", "beatbox": "happy", "candy": "happy", "dapgo": "happy",
}
# partner act -> mood
const ACT_MOOD := {"kiss": "kiss", "shy": "shy", "kick": "angry", "fall": "dizzy"}

# Classic head: simple texture swap (assets/avatar/faces). Moods not listed keep the normal face.
const CLASSIC_FACE := {"happy": "happy", "calm": "happy", "shy": "shy", "kiss": "shy", "angry": "angry",
	"smile": "smirk", "surprise": "grin"}
static var _ctex := {}   # face name -> Texture2D

const OFFSET := 0.006    # m in front of the face surface (layer 0)
const LAYER := 0.004     # m per extra layer (line over lid, ...)
const CLASSIC_R := 0.636 # radius of Classic's face patch (blocky.gd _face)
const FAR := 30.0        # m - farther than this the face is hidden (saves draw calls)

static var _loaded := false
static var _grids := {}   # skin id -> {rig, x0, y0, step, w, h, depth}
static var _meshes := {}  # skin id -> {key -> ArrayMesh}
static var _mats := {}    # skin id -> [lid, ink, inner] materials

var skin := ""
var _classic := false      # Classic (blocky.gd) head: analytic cylinder face, head-local units, unshaded
var _k := 1.0              # length unit scale (1 = metres; Classic head units are about 7x bigger)
var _rig := {}
var _depth := PackedFloat32Array()
var _x0 := 0.0
var _y0 := 0.0
var _step := 0.003
var _w := 1
var _h := 1
var _ex := 0.0
var _ey := 0.0
var _erx := 0.03
var _ery := 0.03
var _hw := 0.004
var _mx := 0.0
var _my := 0.0
var _mw := 0.05
var _prx := 0.04
var _pry := 0.02
var _inv := Transform3D.IDENTITY   # head bone rest, inverted: skeleton space -> bone space
var _holder: Node3D
var _lid := []     # [left, right] MeshInstance3D (left = +x)
var _line := []
var _brow := []
var _patch: MeshInstance3D
var _fill: MeshInstance3D
var _mline: MeshInstance3D
var _mood := ""
var _eyes := "open"
var _brows := ""
var _mouth := ""
var _close := 0.0          # lid closing of the mood (0 open .. 1 shut), smoothed
var _blink := -1.0         # seconds into a blink, -1 = not blinking
var _next_blink := 2.5
var _line_kind := "?"
var _check := 0.0
var _cbase := []           # Classic: normal face layers (blush, eyes, mouth)
var _cexpr: MeshInstance3D # Classic: expression decal

# ---- mood choice (called by Character) ------------------------------------------------------------
static func mood_for(emote: String, act: String, air: float) -> String:
	if act != "":
		return str(ACT_MOOD.get(act, "smile"))
	if emote != "":
		return str(EMOTE_MOOD.get(emote, "smile"))
	if air > 0.35:
		return "surprise"
	return "neutral"

# ---- data ----------------------------------------------------------------------------------------
static func _grid(id: String) -> Dictionary:
	if not _loaded:
		_loaded = true
		var all: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/avatar/face_depth.json"))
		if typeof(all) == TYPE_DICTIONARY:
			for key in all:
				var g: Dictionary = all[key]
				var w := int(g["w"])
				var h := int(g["h"])
				var raw := Marshalls.base64_to_raw(str(g["z"]))
				var depth := PackedFloat32Array()
				depth.resize(w * h)
				if raw.size() >= w * h * 2:
					for k in w * h:
						depth[k] = float(raw.decode_s16(k * 2)) / 10000.0
				_grids[key] = {"rig": g["rig"], "x0": float(g["x0"]), "y0": float(g["y0"]), "step": float(g["step"]),
					"w": w, "h": h, "depth": depth}
	if _grids.has(id):
		return _grids[id]
	return {}

# Face surface depth (z, metres, model space) at x / y - bilinear over the baked grid.
func _z(x: float, y: float) -> float:
	if _classic:
		return sqrt(maxf(CLASSIC_R * CLASSIC_R - x * x, 0.0))
	var fx := clampf((x - _x0) / _step - 0.5, 0.0, float(_w) - 1.001)
	var fy := clampf((y - _y0) / _step - 0.5, 0.0, float(_h) - 1.001)
	var i := int(fy)
	var j := int(fx)
	var tx := fx - float(j)
	var ty := fy - float(i)
	var a := lerpf(_depth[i * _w + j], _depth[i * _w + j + 1], tx)
	var b := lerpf(_depth[(i + 1) * _w + j], _depth[(i + 1) * _w + j + 1], tx)
	return lerpf(a, b, ty)

func _normal(x: float, y: float) -> Vector3:
	var d := 0.004 * _k
	var dzdx := (_z(x + d, y) - _z(x - d, y)) / (2.0 * d)
	var dzdy := (_z(x, y + d) - _z(x, y - d)) / (2.0 * d)
	return Vector3(-dzdx, -dzdy, 1.0).normalized()

func _color(key: String) -> Color:
	var c: Array = _rig[key]
	return Color(float(c[0]), float(c[1]), float(c[2]))

# ---- setup ---------------------------------------------------------------------------------------
# Adds this node under the model's head bone. false = nothing was added (the caller frees this node).
func setup(model: Node3D, id: String) -> bool:
	var g := _grid(id)
	if g.is_empty() or model == null:
		return false
	var skeleton: Skeleton3D = null
	for s in model.find_children("*", "Skeleton3D", true, false):
		skeleton = s as Skeleton3D
		break
	if skeleton == null:
		return false
	var head := skeleton.find_bone("head")
	if head < 0:
		return false
	skin = id
	_rig = g["rig"]
	_depth = g["depth"]
	_x0 = g["x0"]
	_y0 = g["y0"]
	_step = g["step"]
	_w = g["w"]
	_h = g["h"]
	var e: Array = _rig["eye"]
	_ex = float(e[0])
	_ey = float(e[1])
	_erx = float(_rig["erx"])
	_ery = float(_rig["ery"])
	_hw = float(_rig["hw"])
	var m: Array = _rig["mouth"]
	_mx = float(m[0])
	_my = float(m[1])
	_mw = float(_rig["mw"])
	var p: Array = _rig["patch"]
	_prx = float(p[0])
	_pry = float(p[1])
	_inv = skeleton.get_bone_global_rest(head).affine_inverse()
	if not _mats.has(id):
		_mats[id] = [_material(_color("lid")), _material(_color("ink")), _material(_color("inner"))]
	if not _meshes.has(id):
		_meshes[id] = {}

	var attachment := BoneAttachment3D.new()
	attachment.bone_name = "head"
	skeleton.add_child(attachment)
	attachment.add_child(self)
	_make_nodes(_mats[id])
	return true

# Classic: no overlay shapes - the head already has the face layers + an expression decal (blocky.gd _face);
# set_mood() only swaps the decal texture.
func setup_classic(head: Node3D) -> bool:
	if head == null:
		return false
	_cexpr = head.get_node_or_null("FaceExpr") as MeshInstance3D
	if _cexpr == null:
		return false
	_classic = true
	skin = "classic"
	for c in head.get_children():
		if str(c.name).begins_with("FaceBase"):
			_cbase.append(c)
	head.add_child(self)
	name = "Face"
	set_mood("neutral")
	return true

func _classic_mood(mood: String) -> void:
	var key := str(CLASSIC_FACE.get(mood, ""))
	if key != "" and not _ctex.has(key):
		_ctex[key] = load("res://assets/avatar/faces/face_%s.png" % key)
	var tex: Texture2D = _ctex.get(key) if key != "" else null
	if tex != null:
		(_cexpr.material_override as StandardMaterial3D).albedo_texture = tex
	_cexpr.visible = tex != null
	for l in _cbase:
		(l as MeshInstance3D).visible = tex == null

func _make_nodes(mats: Array) -> void:
	name = "Face"
	_holder = Node3D.new()
	add_child(_holder)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var lid := _node("Lid%d" % i, mats[0])
		lid.position = _inv * Vector3(_ex * side, _ey + _ery * 1.12, 0.0)
		lid.mesh = _mesh("lid", side)
		_lid.append(lid)
		var line := _node("Line%d" % i, mats[1])
		line.position = _inv * Vector3.ZERO
		_line.append(line)
		var brow := _node("Brow%d" % i, mats[1])
		brow.position = _inv * Vector3.ZERO
		_brow.append(brow)
	_patch = _node("MouthPatch", mats[0])
	_patch.position = _inv * Vector3.ZERO
	_patch.mesh = _mesh("patch", 0.0)
	_fill = _node("MouthFill", mats[2])
	_fill.position = _inv * Vector3.ZERO
	_mline = _node("MouthLine", mats[1])
	_mline.position = _inv * Vector3.ZERO
	_next_blink = randf_range(0.8, 4.0)
	set_mood("neutral")

func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _node(node_name: String, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	_holder.add_child(mi)
	return mi

# ---- shapes (anchor-local 2D, metres; the same as tools/face/shapes.py) ----------------------------
static func _ellipse(cx: float, cy: float, rx: float, ry: float, n: int, rings: int) -> Array:
	var v := PackedVector2Array()
	var idx := PackedInt32Array()
	v.push_back(Vector2(cx, cy))
	for k in range(1, rings + 1):
		var f := float(k) / float(rings)
		for i in n:
			var a := TAU * float(i) / float(n)
			v.push_back(Vector2(cx + rx * f * cos(a), cy + ry * f * sin(a)))
	for i in n:
		idx.push_back(0)
		idx.push_back(1 + i)
		idx.push_back(1 + (i + 1) % n)
	for k in range(1, rings):
		var a0 := 1 + (k - 1) * n
		var b0 := 1 + k * n
		for i in n:
			var i2 := (i + 1) % n
			idx.push_back(a0 + i)
			idx.push_back(b0 + i)
			idx.push_back(b0 + i2)
			idx.push_back(a0 + i)
			idx.push_back(b0 + i2)
			idx.push_back(a0 + i2)
	return [v, idx]

static func _stroke(pts: PackedVector2Array, hw: float) -> Array:
	var v := PackedVector2Array()
	var idx := PackedInt32Array()
	var count := pts.size()
	for i in count:
		var p0: Vector2 = pts[maxi(i - 1, 0)]
		var p1: Vector2 = pts[mini(i + 1, count - 1)]
		var d := p1 - p0
		var l := maxf(d.length(), 0.00001)
		var nrm := Vector2(-d.y, d.x) / l
		v.push_back(pts[i] + nrm * hw)
		v.push_back(pts[i] - nrm * hw)
	for i in count - 1:
		var b := 2 * i
		idx.push_back(b)
		idx.push_back(b + 1)
		idx.push_back(b + 2)
		idx.push_back(b + 1)
		idx.push_back(b + 3)
		idx.push_back(b + 2)
	return [v, idx]

# a > 0 curves like a smile (ends up), a < 0 like a frown / eyebrow arch
static func _curve(cx: float, cy: float, w: float, a: float) -> PackedVector2Array:
	var n := 13
	var pts := PackedVector2Array()
	for i in n:
		var u := float(i) / float(n - 1)
		var t := 2.0 * u - 1.0
		pts.push_back(Vector2(cx + (-w / 2.0 + w * u), cy + a * (t * t - 0.5)))
	return pts

static func _seg(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.push_back(Vector2(x0, y0))
	pts.push_back(Vector2(x1, y1))
	return pts

static func _merge(a: Array, b: Array) -> Array:
	var v: PackedVector2Array = (a[0] as PackedVector2Array).duplicate()
	var idx: PackedInt32Array = (a[1] as PackedInt32Array).duplicate()
	var offset := v.size()
	v.append_array(b[0])
	var bi: PackedInt32Array = b[1]
	for k in bi.size():
		idx.push_back(bi[k] + offset)
	return [v, idx]

func _grin_fill() -> Array:
	var v := PackedVector2Array()
	var idx := PackedInt32Array()
	v.push_back(Vector2.ZERO)
	var n := 14
	for i in n + 1:
		var a := PI * float(i) / float(n)
		v.push_back(Vector2(_mw * 0.5 * cos(a), -_mw * 0.42 * sin(a)))
	for i in n:
		idx.push_back(0)
		idx.push_back(1 + i)
		idx.push_back(2 + i)
	return [v, idx]

# One overlay mesh, cached per skin. kind: lid closed happy cross lidline brow_angry brow_sad brow_up
# (side +1 = the eye on +x, -1 = the other; shapes are mirrored) and patch smile frown flat grin_fill
# grin_line o pucker (side 0). Vertices sit on the face surface, relative to the node (see setup()).
func _mesh(kind: String, side: float) -> ArrayMesh:
	var key := "%s:%d" % [kind, int(side)]
	var store: Dictionary = _meshes[skin]
	if store.has(key):
		return store[key]
	var shape: Array
	var ax := _ex * side
	var ay := _ey
	var layer := 1
	var pivot := Vector3.ZERO
	var sx := side if side != 0.0 else 1.0
	match kind:
		"lid":
			shape = _ellipse(0.0, 0.0, _erx * 1.1, _ery * 1.12, 24, 4)
			layer = 0
			pivot = Vector3(ax, _ey + _ery * 1.12, 0.0)
		"closed":
			shape = _stroke(_curve(0.0, -0.2 * _ery, _erx * 1.7, 0.55 * _ery), _hw)
		"happy":
			shape = _stroke(_curve(0.0, 0.1 * _ery, _erx * 1.7, -0.9 * _ery), _hw * 1.2)
		"cross":
			shape = _merge(_stroke(_seg(-_erx * 0.7, -_ery * 0.7, _erx * 0.7, _ery * 0.7), _hw),
				_stroke(_seg(-_erx * 0.7, _ery * 0.7, _erx * 0.7, -_ery * 0.7), _hw))
		"lidline":
			shape = _stroke(_seg(-_erx * 0.95, 0.0, _erx * 0.95, 0.0), _hw)
			ay = _ey + _ery * 1.12 - 2.0 * _ery * 1.12 * 0.55
		"brow_angry":
			shape = _stroke(_seg(-_erx, _ery * 1.45, _erx * 1.1, _ery * 1.95), _hw * 1.3)
		"brow_sad":
			shape = _stroke(_seg(-_erx, _ery * 1.95, _erx * 1.1, _ery * 1.45), _hw * 1.3)
		"brow_up":
			shape = _stroke(_curve(0.0, _ery * 2.0, _erx * 1.6, -0.4 * _ery), _hw * 1.3)
		"patch":
			shape = _ellipse(0.0, 0.0, _prx, _pry, 20, 4)
			ax = _mx
			ay = _my
			layer = 0
		"smile":
			shape = _stroke(_curve(0.0, 0.0, _mw, 0.35 * _mw), _hw)
			ax = _mx
			ay = _my
		"frown":
			shape = _stroke(_curve(0.0, -0.02 * _mw, _mw * 0.8, -0.3 * _mw), _hw)
			ax = _mx
			ay = _my
		"flat":
			shape = _stroke(_seg(-_mw * 0.4, 0.0, _mw * 0.4, 0.0), _hw)
			ax = _mx
			ay = _my
		"grin_fill":
			shape = _grin_fill()
			ax = _mx
			ay = _my + 0.012
		"grin_line":
			shape = _stroke(_seg(-_mw * 0.5, 0.0, _mw * 0.5, 0.0), _hw)
			ax = _mx
			ay = _my + 0.012
			layer = 2
		"o":
			shape = _ellipse(0.0, 0.0, _mw * 0.17, _mw * 0.24, 16, 3)
			ax = _mx
			ay = _my
		"pucker":
			shape = _ellipse(0.0, 0.0, _mw * 0.12, _mw * 0.14, 14, 3)
			ax = _mx
			ay = _my
		_:
			return null
	var mesh := _build(shape, ax, ay, sx, layer, pivot)
	store[key] = mesh
	return mesh

func _build(shape: Array, ax: float, ay: float, sx: float, layer: int, pivot: Vector3) -> ArrayMesh:
	var v: PackedVector2Array = shape[0]
	var idx: PackedInt32Array = shape[1]
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var origin := _inv * pivot
	for k in v.size():
		var p: Vector2 = v[k]
		var x := ax + sx * p.x
		var y := ay + p.y
		var z := _z(x, y) + (OFFSET + LAYER * float(layer)) * _k
		pos.push_back(_inv * Vector3(x, y, z) - origin)
		nor.push_back((_inv.basis * _normal(x, y)).normalized())
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nor
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

# ---- mood ----------------------------------------------------------------------------------------
func set_mood(mood: String) -> void:
	if _classic:
		if mood != _mood and MOODS.has(mood):
			_mood = mood
			_classic_mood(mood)
		return
	if mood == _mood or not MOODS.has(mood) or _holder == null:
		return
	_mood = mood
	var m: Array = MOODS[mood]
	_eyes = str(m[0])
	_brows = str(m[1])
	_mouth = str(m[2])
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var brow := _brow[i] as MeshInstance3D
		if _brows == "":
			brow.visible = false
		else:
			brow.mesh = _mesh("brow_" + _brows, side)
			brow.visible = true
	_patch.visible = _mouth != ""
	_fill.visible = false
	_mline.visible = false
	match _mouth:
		"smile", "frown", "flat":
			_mline.mesh = _mesh(_mouth, 0.0)
			_mline.visible = true
		"grin":
			_fill.mesh = _mesh("grin_fill", 0.0)
			_fill.visible = true
			_mline.mesh = _mesh("grin_line", 0.0)
			_mline.visible = true
		"o", "pucker":
			_fill.mesh = _mesh(_mouth, 0.0)
			_fill.visible = true
	_line_kind = "?"   # force the eye line to be chosen again

func _process(delta: float) -> void:
	if _holder == null or not is_visible_in_tree():
		return
	_check -= delta
	if _check <= 0.0:
		_check = 0.4
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			_holder.visible = cam.global_position.distance_to(global_position) < FAR
	if not _holder.visible:
		return
	# blink: close 0.06 s, shut 0.04 s, open 0.09 s, then wait 2-5 s (now and then a double blink)
	var blink := 0.0
	if _blink >= 0.0:
		_blink += delta
		if _blink < 0.06:
			blink = _blink / 0.06
		elif _blink < 0.10:
			blink = 1.0
		elif _blink < 0.19:
			blink = 1.0 - (_blink - 0.10) / 0.09
		else:
			_blink = -1.0
			_next_blink = 0.25 if randf() < 0.18 else randf_range(2.2, 5.5)
	else:
		_next_blink -= delta
		if _next_blink <= 0.0:
			_blink = 0.0
	var want := 0.0
	match _eyes:
		"half":
			want = 0.55
		"closed", "happy", "cross":
			want = 1.0
	_close = move_toward(_close, want, delta * 12.0)
	var lid := maxf(_close, blink)
	var line := ""
	if _eyes == "happy" and _close > 0.9:
		line = "happy"
	elif _eyes == "cross" and _close > 0.9:
		line = "cross"
	elif lid > 0.88:
		line = "closed"
	elif _eyes == "half" and _close > 0.5:
		line = "lidline"
	for i in 2:
		var node := _lid[i] as MeshInstance3D
		node.visible = lid > 0.03
		node.scale = Vector3(1.0, maxf(lid, 0.03), 1.0)
	if line != _line_kind:
		_line_kind = line
		for i in 2:
			var ln := _line[i] as MeshInstance3D
			ln.visible = line != ""
			if line != "":
				ln.mesh = _mesh(line, 1.0 if i == 0 else -1.0)
