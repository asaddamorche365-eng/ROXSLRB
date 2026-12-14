extends RefCounted
# Step 9.4 - partner acts (kiss, shy, kick, fall) as poses in the same frame format as emotes:
# one [Quaternion turn, Vector3 offset] per part in Emotes.PARTS order (Torso, Head, ArmL, ArmR, LegL, LegR);
# offsets are blocky units. Timing/ideas follow worker/public/index.html (ACT_MS, actPose, fallMotion).
# Character forward = +z, arm/leg rotation about x: negative = forward/up, head pitch positive = nods forward.

const MS := {"kiss": 4800.0, "shy": 2400.0, "kick": 1500.0, "fall": 4600.0, "pan": 750.0}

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

# keyframes [[ms, value], ...]: eased from key to key, held before the first and after the last
static func key(t: float, keys: Array) -> float:
	if t <= keys[0][0]:
		return keys[0][1]
	for i in range(1, keys.size()):
		if t <= keys[i][0]:
			return lerpf(keys[i - 1][1], keys[i][1], smoothstep(keys[i - 1][0], keys[i][0], t))
	return keys[-1][1]

# arm: swing about x (negative = forward / up), then turn inward (yaw), then spread sideways
static func _arm(side: float, swing: float, inward := 0.0, spread := 0.0) -> Quaternion:
	return _q(Vector3.UP, side * inward) * _q(Vector3.BACK, -side * spread) * _q(Vector3.RIGHT, swing)

# -> {frame, flip (x rotation of the whole body, rad), lift (m), dizzy (bool)}
# The torso bends at the hips and the legs do not follow it (character.gd "planted"), so the feet stay.
# side: +1 = ArmL / LegL (x < 0), -1 = ArmR / LegR.
static func sample(type: String, t_ms: float) -> Dictionary:
	var t := t_ms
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
			# arms open, then wrap around; lean in with a tilted head, two pecks, one foot pops back
			var open := key(t, [[150, 0.0], [650, 1.0], [1150, 0.0]])
			var hug := key(t, [[600, 0.0], [1300, 1.0], [3700, 1.0], [4400, 0.0]])
			var lean := key(t, [[500, 0.0], [950, -0.25], [1650, 1.0], [2250, 0.8], [2900, 1.08], [3600, 0.95], [4200, 0.0]])
			var peck := key(t, [[1500, 0.0], [1750, 1.0], [2000, 0.0], [2700, 0.0], [2950, 1.0], [3200, 0.0]])
			var pop := key(t, [[1500, 0.0], [1900, 1.15], [2100, 1.0], [3300, 1.0], [3800, 0.0]])
			torso = [_q(Vector3.RIGHT, 0.15 * lean), Vector3.ZERO]
			head = [_q(Vector3.RIGHT, 0.2 * lean) * _q(Vector3.BACK, 0.3 * lean), Vector3(0, -0.08 * lean, 0.18 * lean + 0.08 * peck)]
			for a in [[arm_l, 1.0], [arm_r, -1.0]]:
				var sd: float = a[1]
				a[0][0] = _arm(sd, -0.5 * open - (1.5 + 0.1 * sd) * hug, 0.55 * hug, 0.85 * open + 0.12 * hug)
				a[0][1] = Vector3(0, 0, 0.18 * hug)
			leg_l = [_q(Vector3.RIGHT, 0.65 * pop), Vector3.ZERO]
			# up on tiptoe for the kiss, a happy little bounce afterwards
			lift = 0.07 * key(t, [[1200, 0.0], [1700, 1.0], [3400, 1.0], [3900, 0.0]]) + 0.1 * sin(PI * seg(t, 4300, 4650))
		"shy":
			# hands on the cheeks, looks down and away, twists left and right, peeks once
			var hide := key(t, [[0, 0.0], [380, 1.12], [520, 1.0], [1900, 1.0], [2300, 0.0]])
			var peek := key(t, [[1150, 0.0], [1350, 1.0], [1550, 1.0], [1750, 0.0]])
			var sway := sin(t / 150.0) * hide
			torso = [_q(Vector3.UP, 0.28 * sway) * _q(Vector3.RIGHT, 0.1 * hide), Vector3(0, -0.06 * hide, 0)]
			head = [_q(Vector3.UP, (0.45 - 0.65 * peek) * hide) * _q(Vector3.RIGHT, (0.42 - 0.3 * peek) * hide) * _q(Vector3.BACK, 0.2 * hide + 0.08 * sway), Vector3(0, -0.08 * hide, 0.12 * hide)]
			arm_l = [_arm(1.0, -1.7 * hide, 0.62 * hide), Vector3(0, 0, 0.12 * hide)]
			arm_r = [_arm(-1.0, -1.7 * hide, 0.62 * hide), Vector3(0, 0, 0.12 * hide)]
			# knees together, the toe of one foot drawing on the ground
			leg_l = [_q(Vector3.BACK, 0.13 * hide), Vector3.ZERO]
			leg_r = [_q(Vector3.BACK, -0.13 * hide) * _q(Vector3.RIGHT, (0.22 + 0.14 * sin(t / 110.0)) * hide), Vector3.ZERO]
			lift = 0.05 * absf(sway)
		"kick":
			# wind up (leg back, arms back), snap kick while leaning back, recoil, hands on hips
			var leg := key(t, [[150, 0.0], [430, 1.0], [580, -2.0], [820, -1.85], [1020, 0.25], [1250, 0.0]])
			var lean := key(t, [[150, 0.0], [430, 0.3], [580, -0.42], [820, -0.36], [1100, 0.05], [1300, 0.0]])
			var swing := key(t, [[150, 0.0], [430, 1.0], [580, -1.0], [820, -0.9], [1100, 0.0]])
			var out := key(t, [[250, 0.0], [580, 0.8], [850, 0.7], [1100, 0.0]])
			var proud := key(t, [[900, 0.0], [1120, 1.0], [1350, 1.0], [1500, 0.0]])
			torso = [_q(Vector3.UP, 0.3 * swing) * _q(Vector3.RIGHT, lean), Vector3.ZERO]
			head = [_q(Vector3.UP, -0.2 * swing) * _q(Vector3.RIGHT, -0.6 * lean - 0.15 * proud), Vector3.ZERO]
			arm_l = [_arm(1.0, 1.1 * minf(swing, 0.0) + 0.7 * maxf(swing, 0.0), 0.0, out + 0.55 * proud), Vector3.ZERO]
			arm_r = [_arm(-1.0, -0.9 * swing, 0.0, out + 0.55 * proud), Vector3.ZERO]
			leg_r = [_q(Vector3.RIGHT, leg), Vector3.ZERO]
			lift = 0.12 * key(t, [[430, 0.0], [580, 1.0], [800, 0.6], [1000, 0.0]])
		"pan":
			# car/pan 1.2: right arm up over the head, then smash down in front; body leans into it
			var up := key(t, [[0, 0.0], [250, -2.9], [400, -0.45], [520, -0.9], [750, 0.0]])
			var lean_p := key(t, [[0, 0.0], [250, -0.18], [400, 0.38], [560, 0.2], [750, 0.0]])
			torso = [_q(Vector3.RIGHT, lean_p), Vector3.ZERO]
			head = [_q(Vector3.RIGHT, -0.5 * lean_p), Vector3.ZERO]
			arm_r = [_arm(-1.0, up), Vector3.ZERO]
			arm_l = [_arm(1.0, -0.3 * lean_p, 0.0, 0.25 * lean_p), Vector3.ZERO]
		"fall":
			# hit, a back flip through the air, a bounce, dizzy on the ground, sits up, shakes the head, stands
			var air := seg(t, 500.0, 1150.0)
			var lying := -PI / 2.0
			flip = lerpf(0.0, -TAU + lying, air) if t < 1150.0 else lying * key(t, [[3650, 1.0], [4350, 0.0]])
			var bounce := sin(PI * clampf((t - 1150.0) / 280.0, 0.0, 1.0))
			lift = (sin(air * PI) * 1.1 if t > 500.0 and t < 1150.0 else 0.0) + 0.25 * bounce + 0.16 * air * key(t, [[3650, 1.0], [4300, 0.0]])
			dizzy = t > 1150.0 and t < 3900.0
			var hit := key(t, [[380, 0.0], [520, 1.0], [800, 0.0]])
			var fly := key(t, [[500, 0.0], [700, 1.0], [1050, 1.0], [1150, 0.0]])
			var flat := key(t, [[1100, 0.0], [1250, 1.0], [2500, 1.0], [2950, 0.0]])
			var sit := key(t, [[2500, 0.0], [3050, 1.0], [3650, 1.0], [4350, 0.0]])
			var wobble := sin(t / 190.0)
			var shake := sin(t / 70.0) * key(t, [[3100, 0.0], [3250, 1.0], [3550, 0.0]])
			var up := key(t, [[3650, 0.0], [4000, 1.0], [4450, 0.0]])   # crouch while getting up
			torso = [_q(Vector3.RIGHT, -0.55 * hit + 1.25 * sit + 0.45 * up), Vector3.ZERO]
			head = [_q(Vector3.UP, 0.55 * wobble * flat + 0.6 * shake) * _q(Vector3.RIGHT, -0.5 * hit + 0.45 * fly - 0.25 * sit), Vector3.ZERO]
			var mill := t / 55.0
			# flung back by the hit, windmill in the air, spread on the ground, one hand to the head
			arm_l = [_arm(1.0, -1.7 * hit + sin(mill) * 1.4 * fly - 2.7 * fly - 0.3 * sit, 0.0, 0.9 * hit + 1.5 * flat + 0.35 * sit), Vector3.ZERO]
			arm_r = [_arm(-1.0, -1.7 * hit - sin(mill) * 1.4 * fly - 2.7 * fly - 2.55 * sit, 0.45 * sit, 0.9 * hit + 1.5 * flat), Vector3.ZERO]
			var twitch := sin(t / 120.0) * 0.45 * flat * key(t, [[1500, 1.0], [2500, 0.2]])
			leg_l = [_q(Vector3.BACK, -0.28 * flat - 0.2 * sit) * _q(Vector3.RIGHT, -1.0 * fly - 0.9 * bounce + minf(twitch, 0.0) - 0.7 * up), Vector3.ZERO]
			leg_r = [_q(Vector3.BACK, 0.28 * flat + 0.2 * sit) * _q(Vector3.RIGHT, 0.5 * fly - 0.9 * bounce + minf(-twitch, 0.0) - 0.7 * up), Vector3.ZERO]
	return {"frame": [torso, head, arm_l, arm_r, leg_l, leg_r], "flip": flip, "lift": lift, "dizzy": dizzy}
