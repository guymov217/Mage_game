class_name BotAim
extends RefCounted
## Accounts for the camera's offset and for the time the target has moved
## since this sighting. The aim error is drawn once per spell, never per tick.


## Sweep down from a level view to the near edge of the wall footprint.
## Give the hand the same time to do that on each attempt, even when the
## moving camera happens to bring the marker into place a frame earlier.
static func place_s(wall_m: float, rate: float) -> float:
	var height := Tuning.f("camera.pivot_h_m") + Tuning.f("camera.height_m")
	return atan2(height, wall_m) / deg_to_rad(rate)


static func target(me: Dictionary, foe: Dictionary, age: float, speed: float,
		lead: float, arm: bool, high: bool, form: String, wall_m: float) -> Vector3:
	var p: Vector3 = foe.arm if arm else (foe.head if high else foe.pos)
	var offset := p - (me.pos as Vector3)
	if form == "wall":
		p = me.pos + offset.limit_length(wall_m)
	else:
		var flight := offset.length() / speed if form == "bolt" else 0.0
		p += (foe.vel as Vector3) * (age + flight) * lead
	if form in ["wall", "rune"]:
		p.y = float(me.floor_y)
	return p


static func turn(ci: CasterInput, p: Vector3, error: Vector2, rate: float, dt: float) -> bool:
	var cam := ci.cam
	if ci.drawing or cam.frozen or ci.held_from("turn"):
		return false
	var rel := p - cam.global_position
	var yaw := atan2(rel.x, rel.z) + error.x
	var pitch := atan2(rel.y, Vector2(rel.x, rel.z).length()) + error.y
	pitch = clampf(pitch, deg_to_rad(Tuning.f("camera.pitch_min_deg")), deg_to_rad(Tuning.f("camera.pitch_max_deg")))
	var delta := Vector2(wrapf(yaw - cam.yaw, -PI, PI), pitch - cam.pitch)
	var limit := deg_to_rad(rate) * dt
	ci.look(-delta.limit_length(limit) / deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px")))
	return delta.length() <= limit
