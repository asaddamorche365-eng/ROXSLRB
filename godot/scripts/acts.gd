extends RefCounted
# Step 9.4 - partner acts (kiss, shy, kick, fall) as poses in the same frame format as emotes:
# one [Quaternion turn, Vector3 offset] per part in Emotes.PARTS order (Torso, Head, ArmL, ArmR, LegL, LegR);
# offsets are blocky units. Timing/ideas follow worker/public/index.html (ACT_MS, actPose, fallMotion).
# Character forward = +z, arm/leg rotation about x: negative = forward/up, head pitch positive = nods forward.

const MS := {"kiss": 4800.0, "shy": 2400.0, "kick": 1500.0, "fall": 4600.0}

static func duration(type: String) -> float:
	return float(MS.get(type, 2000.0)) / 1000.0

static func has(type: String) -> bool:
	return MS.has(type)

# 0 -> 1 between a and b (ms), smooth
static func seg(t: float, a: float, b: float) -> float:
	return smoothstep(a, b, t)

static func _q(axis: Vector3, angle: float) -> Quaternion:
	return Quaternion(axis, angle)

# metres the player slides back while falling (social.gd adds it along -facing)
static func slide(type: String, t_ms: float) -> float:
	return 2.2 * seg(t_ms, 500.0, 1150.0) if type == "fall" else 0.0

# -> {frame, flip (x rotation of the whole body, rad), lift (m), dizzy (bool), mood}
static func sample(type: String, t_ms: float) -> Dictionary:
	var torso := [Quaternion.IDENTITY, Vector3.ZERO]
	var head := [Quaternion.IDENTITY, Vector3.ZERO]
	var arm_l := [Quaternion.IDENTITY, Vector3.ZERO]
	var arm_r := [Quaternion.IDENTITY, Vector3.ZERO]
	var leg_l := [Quaternion.IDENTITY, Vector3.ZERO]
	var leg_r := [Quaternion.IDENTITY, Vector3.ZERO]
	var flip := 0.0
	var lift := 0.0
	var dizzy := false
	match type:
		"kiss":
			var arms := seg(t_ms, 100.0, 800.0) * (1.0 - seg(t_ms, 4000.0, 4700.0))
			var lean := seg(t_ms, 300.0, 1300.0) * (1.0 - seg(t_ms, 3500.0, 4400.0))
			head = [_q(Vector3.RIGHT, 0.28 * lean) * _q(Vector3.BACK, 0.12 * lean), Vector3(0, -0.12 * lean, 0.5 * lean)]
			arm_l = [_q(Vector3.UP, 0.55 * arms) * _q(Vector3.RIGHT, -1.25 * arms), Vector3(0, 0, 0.15 * arms)]
			arm_r = [_q(Vector3.UP, -0.55 * arms) * _q(Vector3.RIGHT, -1.25 * arms), Vector3(0, 0, 0.15 * arms)]
			# a little happy hop at the moment of the kiss
			lift = 0.06 * sin(PI * seg(t_ms, 1500.0, 2100.0))
		"shy":
			var hands := seg(t_ms, 100.0, 600.0) * (1.0 - seg(t_ms, 1900.0, 2300.0))
			var sway := sin(t_ms / 170.0) * 0.06 * hands
			head = [_q(Vector3.RIGHT, 0.4 * hands) * _q(Vector3.BACK, 0.2 * hands + sway), Vector3(0, -0.1 * hands, 0.15 * hands)]
			arm_l = [_q(Vector3.UP, 0.7 * hands) * _q(Vector3.RIGHT, -2.1 * hands), Vector3.ZERO]
			arm_r = [_q(Vector3.UP, -0.7 * hands) * _q(Vector3.RIGHT, -2.1 * hands), Vector3.ZERO]
		"kick":
			var back := seg(t_ms, 250.0, 500.0) * (1.0 - seg(t_ms, 500.0, 600.0))
			var out := seg(t_ms, 500.0, 650.0) * (1.0 - seg(t_ms, 900.0, 1200.0))
			leg_r = [_q(Vector3.RIGHT, 0.8 * back - 1.6 * out), Vector3.ZERO]
			arm_l = [_q(Vector3.RIGHT, 0.7 * out), Vector3.ZERO]
			arm_r = [_q(Vector3.RIGHT, -0.7 * out), Vector3.ZERO]
		"fall":
			# one spin in the air, flat on the back, a bit dizzy, then up again
			var air := seg(t_ms, 500.0, 1150.0)
			var up := seg(t_ms, 3900.0, 4500.0)
			var lying := -PI / 2.0
			flip = (-TAU + lying) * air if t_ms < 1150.0 else lying * (1.0 - up)
			lift = (sin(air * PI) * 3.2 * 0.34 if t_ms > 500.0 and t_ms < 1150.0 else 0.0) + 0.1 * air * (1.0 - up)
			dizzy = t_ms > 1150.0 and t_ms < 3900.0
			var kick := sin(t_ms / 110.0) * 0.35 if dizzy else 0.0
			var down := 1.0 if dizzy else 0.0
			leg_l = [_q(Vector3.RIGHT, down * (-0.8 + kick)), Vector3.ZERO]
			leg_r = [_q(Vector3.RIGHT, down * (-0.8 - kick)), Vector3.ZERO]
	return {"frame": [torso, head, arm_l, arm_r, leg_l, leg_r], "flip": flip, "lift": lift, "dizzy": dizzy}
