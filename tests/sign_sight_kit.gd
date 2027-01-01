extends RefCounted
## Whether a hanging sign stands between a wizard's own camera and a map's special thing (test_hanging_signs, shots_boiler_seats).
const ACROSS := 1.1           # half the boiler's width, m
const TALL := 3.6             # its foot to the top of its chimney
const CLIMB := 6.0            # so far up it is followed as it goes
const ART := 0.08             # the drawn board's brass stands out so far from its solid


## The camera of somebody who stands at `at` and looks at `spot` (magister_cam.gd's own numbers; nothing pulls it in).
static func eyes(c: MagisterCam, at: Vector3, spot: Vector3) -> Transform3D:
	var was := Vector2(c.yaw, c.pitch)
	var pivot := Vector3(at.x, Tuning.f("camera.pivot_h_m"), at.z)
	var eye := pivot
	for i in 8:
		var d := (spot - eye).normalized()
		c.yaw = atan2(d.x, d.z)
		c.pitch = clampf(asin(d.y), deg_to_rad(Tuning.f("camera.pitch_min_deg")), deg_to_rad(Tuning.f("camera.pitch_max_deg")))
		eye = c.wanted(pivot)
	var out := Transform3D(Basis.looking_at(c._free_direction(), Vector3.UP), eye)
	c.yaw = was.x
	c.pitch = was.y
	return out


static func _behind(signs: Array, eye: Vector3, to: Vector3) -> bool:
	for s: Node3D in signs:
		for shape: Node in s.body.get_children():
			var cs := shape as CollisionShape3D
			if cs == null or cs.disabled:
				continue
			var inv := cs.global_transform.affine_inverse()
			var size: Vector3 = (cs.shape as BoxShape3D).size + Vector3.ONE * ART * 2.0
			if AABB(-size * 0.5, size).intersects_segment(inv * eye, inv * to):
				return true
	return false


## {stands, climbs}: the share of the thing (0 to 1) that signs hide from him, as it stands and on its first metres up.
static func hidden(m: DuelMatch, b: Node3D, at: Vector3, c: MagisterCam) -> Dictionary:
	var out := {}
	for part: String in ["stands", "climbs"]:
		var n := 0
		var bad := 0
		for up: float in ([0.0] if part == "stands" else [1.0, 2.0, 3.0, 4.0, 5.0, CLIMB]):
			var eye := eyes(c, at, b.position + Vector3.UP * (up + 1.5)).origin
			var across := (b.position - eye).slide(Vector3.UP).normalized().cross(Vector3.UP)
			for i in 9:
				for j in 9:
					n += 1
					bad += int(_behind(m.court.relics.signs, eye, b.position + across * ACROSS * (i / 4.0 - 1.0) + Vector3.UP * (up + TALL * j / 8.0)))
		out[part] = snappedf(float(bad) / n, 0.01)
	return out
