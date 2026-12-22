extends RefCounted
## One deterministic physical vocabulary for the two phases of a mixed
## contact. Coordinates are lateral, up, along cast. The incoming velocity
## is measured again on the second beat, after the first has acted.
const U := Vector3.UP
const NATIVE := ["fire","water","earth","air","ice","telekinesis","blades"]


static func mixed(a: String, b: String) -> bool:
	return not a.is_empty() and not b.is_empty() and a != b and (a not in NATIVE or b not in NATIVE)


static func definition(id: String) -> Array:
	return (Tuning.value("lab.contact").schools as Dictionary)[id]


static func response(id: String, axis: Vector3, v: Vector3, wet: float, debt: float, lever: float) -> Vector3:
	var row := definition(id)
	var strength := float(Tuning.value("party.lab").dv_mps)
	var step := v.slide(U).limit_length(strength) / strength
	var rise := clampf(v.y / strength, -1.0, 1.0)
	var side := axis.cross(U)
	var wish := side * float(row[3]) + U * float(row[4]) + axis * float(row[5])
	match id:
		"fire": wish *= 1.0 - wet * 0.7
		"water": wish += step * 0.35
		"earth": wish -= step + U * maxf(0.0, rise)
		"air": wish += U * maxf(0.0, -rise) * 0.5
		"ice":
			# Preserve a sliding foot's heading instead of braking it.
			if step.length_squared() > 0.01:
				wish = step.normalized() * (0.58 + wet * 0.4) - U * 0.12
		"lightning": wish *= 0.35 + wet * 1.5
		"telekinesis": wish -= side * step.dot(side)
		"levitation": wish *= 1.0 - maxf(0.0, rise) * 0.8
		"metal": wish -= U * lever * 0.4
		"psychic": wish -= side * step.dot(side)
		"shadow": wish -= step * 0.45
		"necromancy": wish -= U * minf(0.0, rise) * 0.55
		"life": wish += U * maxf(-rise, debt) * 0.42
		"blood": wish *= 0.38 + debt * 1.6
		"arcane": wish -= step * 0.25
		"time":
			if not v.is_zero_approx():
				wish = wish * 0.25 - v.limit_length(strength) / strength
		"blades":
			if step.dot(side) < 0.0:
				wish = wish.bounce(side)
		"gravity":
			# A grounded target feels the well towards the source. A falling
			# target is accelerated down instead of dragged along the floor.
			wish -= step * 0.4 + axis * float(Tuning.value("lab.contact").well_pull) * (1.0 - absf(rise))
		"space":
			if step.length_squared() > 0.01:
				wish = step.rotated(U, PI * 0.5) - step
		"alchemy":
			if wet > 0.1:
				wish = wish.slide(U) - U * (0.3 + wet * 0.6)
		"size": wish *= 0.45 + lever * 0.7
		"illusion": wish += side * absf(step.dot(axis)) * 0.4
		"sound": wish += U * maxf(rise, 0.0)
		"nature": wish -= step
		"light": wish += axis * (1.0 - wet) * 0.22
		"animation": wish += step.rotated(U, -PI * 0.5) * 0.5
		"beasts": wish += step * 0.48
		"chaos":
			if step.dot(axis) < 0.0:
				wish = wish.bounce(axis)
	return wish.limit_length(1.0)


static func current(lab, f: Fighter, part: VoxelPart, axis: Vector3, id: String) -> Vector3:
	if not is_instance_valid(part) or part.severed or part.missing:
		part = f.torso
	var caster: Fighter = lab.duel.wizard(0).f
	var debt := clampf(1.0 - caster.blood / 100.0, 0.0, 1.0)
	var wet := clampf(lab.duel.court.matter.read(part).wet, 0.0, 1.0)
	var lever := clampf(1.0 - part.mass / maxf(f.torso.mass, 0.01), 0.0, 1.0)
	return response(id, axis, Knockback.com_velocity(f), wet, debt, lever)


# The projectile's native material and the ordered motion share the same
# portion, including when an upward velocity or an opposing step is large.
static func combine(wish: Vector3, native_request: Vector3, portion: float) -> Vector3:
	if portion <= 0.0:
		return Vector3.ZERO
	var sample := wish.limit_length(1.0) * portion
	if native_request.is_zero_approx():
		return sample
	return native_request.limit_length(portion).lerp(sample, float(Tuning.value("lab.contact").turn_blend))


# Authored polylines, each with a safe open side. Both the telegraph and
# foot test read these exact segments in caster coordinates.
static func path(id: String, axis: Vector3, span: float) -> Array:
	var forward := axis * span
	var right := axis.cross(U) * span
	var o := Vector3.ZERO
	match String(definition(id)[0]):
		"channel": return [[-forward, forward * 2.5]]
		"gate": return [[-right * 2.0, right * 2.0]]
		"fork": return [[-forward, o], [o, 1.6 * forward + right * 1.45], [o, 1.6 * forward - right * 1.45]]
		"elbow": return [[-forward * 1.5, o], [o, right * 2.0]]
		"teeth":
			var strokes := [[-right * 1.5, right * 1.5]]
			for i in [-1, 0, 1]:
				var foot := right * (float(i) * 1.5)
				strokes.append([foot, foot + forward * 1.35])
			return strokes
		"cross": return [[-forward * 1.6, forward * 1.6], [-right * 1.6, right * 1.6]]
		"flare": return [[-right * 1.7 + forward * 1.45, o], [o, right * 1.7 + forward * 1.45]]
		"arc":
			var left := -right + forward * 0.28
			var end := right + forward * 0.28
			return [[-right * 1.75 + forward, left], [left, o], [o, end], [end, right * 1.75 + forward]]
	return []


static func inside(lines: Array, relative: Vector3, width: float) -> bool:
	var p := relative.slide(U)
	for segment: Array in lines:
		var closest := Geometry3D.get_closest_point_to_segment(p, segment[0], segment[1])
		if closest.distance_squared_to(p) <= width * width:
			return true
	return false
