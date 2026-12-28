extends "res://scripts/duel/pairs/gravity_cast.gd"
## The marker is fixed on first placement. A crossing after the drop
## can only encounter the stationary hazard left by that form.


func _point(at: Vector3, r: float, k: float, wait := 0.0, single := 0) -> void:
	var old := marks.size()
	super(at, r, k, wait, single)
	if marks.size() > old:
		var q: Dictionary = marks.back()
		q["axis"] = flat_aim()
		warning(q)


func warning(_q: Dictionary) -> void: pass


func _clear(q: Dictionary, p: Vector3) -> bool:
	var at: Vector3 = q.at
	return absf(p.y - at.y) < float(cfg.drop_m) and sees(at + UP * 0.14, p) and sees(p, Vector3(p.x, at.y + float(cfg.drop_m), p.z))


func _open(q: Dictionary) -> void:
	var at: Vector3 = q.at
	if q.lifted:
		note("lifted", at)
		return
	var support := ground(at)
	if not support.is_finite() or absf(at.y - support.y) > 0.16 or not sees(at + UP * 0.08, at + UP * float(cfg.drop_m)):
		note("roof", at)
		return
	q.t = age
	q["end"] = age + (float(cfg.span_s) if spec.form in ["wall", "raise"] else 0.29)
	fields.append(q)
	_crossing(q, false)
	cue("impact_floor", at)
	note("landed", at)


func _crossing(q: Dictionary, late: bool) -> void:
	for f: Fighter in others():
		if not eligible(f, q.single) or struck.has(f.get_instance_id()) or q.seen.has(f.get_instance_id()):
			continue
		var r := float(q.r) if not late else float(cfg.wall_m) * 0.73
		if flat_gap(f, q.at) > r:
			continue
		if sees(q.at + UP * 0.27, f.torso.global_position):
			contact(q, f, late)


func contact(_q: Dictionary, _f: Fighter, _late: bool) -> void: pass


func refresh(q: Dictionary, _dt: float, read: bool) -> void:
	if read and spec.form in ["wall", "raise"] and age - float(q.t) > 0.16:
		_crossing(q, true)


func hazard(at: Vector3) -> Vector3:
	var spot := super(at)
	if spot.is_finite() or spec.form not in ["wall", "raise"]:
		return spot
	for q: Dictionary in fields:
		if near_flat(q.at, at, float(cfg.wall_m) * 0.73):
			return q.at
	return Vector3.INF
