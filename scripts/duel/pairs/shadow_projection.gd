extends RefCounted
## Sample gameplay sources, not the render budget's travelling FX lamps.
## Same smoke, burning material and robe fronts as Light + Levitation.
const Drift := preload("res://scripts/duel/pairs/sunmote_drift.gd")
const UP := Vector3.UP


static func fixtures(court: Courtyard) -> Array:
	var list := []
	for lamp: OmniLight3D in Drift.fixtures(court):
		var label := String(lamp.name)
		if not label.begins_with("WizardKey") and not label.begins_with("LessonFill"):
			list.append(lamp)
	for lamp: SpotLight3D in court.find_children("GateSpill*", "SpotLight3D", true, false):
		list.append(lamp)
	for sun: DirectionalLight3D in court.find_children("*", "DirectionalLight3D", true, false):
		if sun.name == &"Moon" or sun.shadow_enabled:
			list.append(sun)
	return list


static func _offer(c: Node, best: Dictionary, point: Vector3, at: Vector3, score: float, key: int, sky := false) -> void:
	if score <= float(best.get("score", 0.004)) or point.distance_squared_to(at) < 0.0001:
		return
	# The arena boundary is a clear enclosure. Its lid stops a missile,
	# but only real cover or smoke should shade the ground below it.
	if sky and is_instance_valid(c.court.ward):
		var ray := PhysicsRayQueryParameters3D.create(point, at, c.MASK, [c.court.ward.get_rid()])
		if not c.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return
	elif not c.sees(point, at):
		return
	if Drift._smoke(c, at, point):
		return
	best.merge({"at": at, "key": key, "score": score}, true)


static func _lamps(c: Node, best: Dictionary, point: Vector3) -> void:
	for obj: Variant in c.lamps:
		if not is_instance_valid(obj):
			continue
		var l := obj as Light3D
		if not l.is_visible_in_tree() or l.light_negative or l.light_energy <= 0.0:
			continue
		if l is DirectionalLight3D:
			_offer(c, best, point, point + l.global_basis.z * 18.0, l.light_energy * float(c.cfg.moon_k), l.get_instance_id(), true)
		else:
			var r := (l as OmniLight3D).omni_range if l is OmniLight3D else (l as SpotLight3D).spot_range
			var dist := point.distance_to(l.global_position)
			if r <= dist or dist < 0.04:
				continue
			if l is SpotLight3D and rad_to_deg((-l.global_basis.z).angle_to(point - l.global_position)) > (l as SpotLight3D).spot_angle:
				continue
			var score := l.light_energy * pow(1.0 - dist / r, 2.0)
			_offer(c, best, point, l.global_position, score, l.get_instance_id())


static func _spells(c: Node, best: Dictionary, point: Vector3) -> void:
	var flames := {"at":point, "from":[], "force":Vector3.ZERO}
	Drift._fires(c, flames)
	for f: Dictionary in flames.from:
		_offer(c, best, point, f.at, float(f.k), -1)
	for other: Node in c.home._alive():
		if other.retired or other.spec.subject not in ["light", "fire"] or not other.has_method(&"glows"):
			continue
		for glow: Dictionary in other.glows():
			var k := 1.0 - point.distance_to(glow.at) / maxf(0.01, float(glow.r))
			if k > 0.0:
				_offer(c, best, point, glow.at, float(glow.e) * k * k, other.get_instance_id())
	if is_instance_valid(c.court.solid):
		for p: SolidPieces.Piece in c.court.solid.live():
			if p.school in ["light", "fire"] and p.in_flight():
				var k := 1.0 - point.distance_to(p.pos) / float(c.cfg.range_m)
				if k > 0.0:
					_offer(c, best, point, p.pos, float(c.cfg.spell_lux) * k * k, p.get_instance_id())
	# At equal power the latest flash resolves the direction.
	for i in range(c.flares.size() - 1, -1, -1):
		var flash: Dictionary = c.flares[i]
		if point.distance_to(flash.at) <= float(flash.r):
			_offer(c, best, point, flash.light, float(flash.k), -2)


static func sample(c: Node, foot: Vector3, height: float, receiver := Vector3.INF) -> Dictionary:
	if not foot.is_finite():
		return {}
	var point := receiver if receiver.is_finite() else foot + UP * minf(1.06, height * 0.62)
	if Drift._smoke(c, point, point + UP * 0.06):
		return {}
	for area: Dictionary in c.dark:
		if point.distance_to(area.at) <= float(area.r):
			return {}
	var best := {}
	_lamps(c, best, point)
	_spells(c, best, point)
	if best.is_empty():
		return {}
	var v: Vector3 = foot - best.at
	var planar := v.slide(UP)
	var axis := planar.normalized() if planar.length() >= 0.1 else Vector3.ZERO
	var length := height * planar.length() / maxf(0.2, -v.y - height)
	var limit := clampf(length, float(c.cfg.min_m), float(c.cfg.max_m))
	var off := axis * minf(length, limit)
	# The projection cannot cross a parapet or land over a drop.
	var end: Vector3 = c.ground(foot + off + UP * 0.21, 0.75)
	if not end.is_finite() or absf(end.y - foot.y) > 0.42 or not c.sees(foot + UP * 0.17, end + UP * 0.17):
		end = foot
		limit = float(c.cfg.min_m)
	best.merge({"foot":foot, "dir":axis, "limit":limit, "tip":end, "sky":v.normalized()})
	return best


static func swings(c: Node, old: Dictionary, fresh: Dictionary) -> bool:
	var a: Vector3 = old.dir
	var b: Vector3 = fresh.dir
	# Walking under a stationary lamp varies slack, not the attachment.
	# Moving the lamp itself or replacing it can lift a pin.
	if old.key == fresh.key and int(old.key) > 0 and (old.at as Vector3).distance_to(fresh.at) < 0.24:
		return false
	if a.is_zero_approx() or b.is_zero_approx():
		return a.is_zero_approx() != b.is_zero_approx()
	return rad_to_deg(a.angle_to(b)) > float(c.cfg.turn_deg)
