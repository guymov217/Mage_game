class_name BotAim
extends RefCounted
## Accounts for the camera's offset and for the time the target has moved
## since this sighting. The aim error is drawn once per spell, never per tick.


## A teammate obscures a shooting lane even if the camera can see over
## their shoulder. Use the delayed, visible body position and allow for
## shots aimed high or down at the ground by testing the footprint.
static func blocked(origin: Vector3, target_point: Vector3, allies: PackedVector3Array, margin: float) -> bool:
	for ally in allies:
		if ally_in_lane(origin, target_point, ally, margin):
			return true
	return false


static func ally_in_lane(origin: Vector3, target_point: Vector3, ally: Vector3, margin: float) -> bool:
	if not ally.is_finite():
		return false
	var lane := Vector2(target_point.x - origin.x, target_point.z - origin.z)
	var friend := Vector2(ally.x - origin.x, ally.z - origin.z)
	if lane.dot(friend) <= 0.0:
		return false
	return Geometry2D.get_closest_point_to_segment(friend, Vector2.ZERO, lane).distance_to(friend) < margin


## Sweep down from a level view to the near edge of the wall footprint.
## Give the hand the same time to do that on each attempt, even when the
## moving camera happens to bring the marker into place a frame earlier.
static func place_s(wall_m: float, rate: float) -> float:
	var height := Tuning.f("camera.pivot_h_m") + Tuning.f("camera.height_m")
	return atan2(height, wall_m) / deg_to_rad(rate)


## No access to a hidden reading. A misshapen glyph, a badly timed charge
## or an unexpected size can fool this estimate just as they fool a player.
static func bolt_speed(school: String, drawing: Dictionary, own_pen: Stroke) -> float:
	# No flight time on a direct arc. Keep the delayed sighting and aim
	# error. A different colour at the wand invalidates our expectation.
	if school != "" and drawing.get("instant_subject", "") == school:
		return INF
	# Red Mist and Impale have known launch speeds. The leading colour
	# is visible. A wrong second glyph can still fool the estimate.
	if drawing.get("ending", "") == "bolt":
		var pair := String(drawing.get("ordered_bolt", ""))
		if school == "blood" and pair == "blood+air":
			return float(Tuning.value("lab.red_mist").dart_mps)
		if school == "ice" and pair == "ice+arcane":
			return float(Tuning.value("lab.impale").bolt_mps)
	var pace := float(drawing.speed)
	var size := float(drawing.size)
	var pause := float(drawing.charge_s)
	# Measure our own hand once at release. A late flick changes the
	# average speed and the actual hold can differ from the intended one.
	if own_pen != null and own_pen.size() >= 2:
		var motion := StrokeFeatures.new(own_pen)
		pace = motion.mean_speed(motion.first_k, motion.last_k)
		if pause > 0.0 and not motion.stops.is_empty():
			pause = float(motion.stops.back().dur)
	var band := 0 if pace < Tuning.f("casting.speed_slow_max") else (2 if pace >= Tuning.f("casting.speed_fast_min") else 1)
	var width := 0 if size < Tuning.f("casting.size_small_max") else (2 if size > Tuning.f("casting.size_medium_max") else 1)
	var hold := clampf(pause / Tuning.f("casting.full_charge_s"), 0.0, 1.0)
	var charge := lerpf(1.0, Tuning.f("casting.charge_power_max"), hold)
	var drag := 1.0 + float(Grammar.element(school).mass) * Tuning.f("spell.mass_speed_drag")
	var base := float(Tuning.arr("spell.bolt_speed_mps")[band]) * float(Tuning.arr("spell.size_speed")[width])
	return base * pow(charge, -Tuning.f("spell.charge_speed_exp")) / drag


static func target(me: Dictionary, foe: Dictionary, age: float, speed: float,
		lead: float, arm: bool, high: bool, form: String, wall_m: float) -> Vector3:
	var p: Vector3 = foe.arm if arm else (foe.head if high else foe.pos)
	if high and not arm and form in ["bolt","beam"] and foe.has("xray_point"):
		p = foe.xray_point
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
