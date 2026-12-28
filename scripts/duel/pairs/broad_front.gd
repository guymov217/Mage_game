extends "res://scripts/duel/pairs/caliper_wind.gd"
## Size then Air. Same finite packet at all ranges. Spend only what the
## intercepted strip of the front could deliver. A jet can spend all of it.
var impulse_left := -1.0
var passed_m := 0.0


func spread(_push: float, k: float, f: Fighter, flat: Vector3) -> float:
	if impulse_left < 0.0:
		impulse_left = minf(Tuning.f("combo.max_push"), float(cfg.push_mps)) * clampf(sqrt(spec.power), 0.44, 1.0)
	var u := inverse_lerp(Tuning.f("size.min_scale"), Tuning.f("size.max_scale"), k)
	var share_k := lerpf(1.0, float(cfg.air_share), clampf(u, 0.0, 1.0))
	var give := minf(impulse_left, float(cfg.push_mps) * share_k)
	impulse_left -= give
	if Brace.braced(f, flat, 0.48):
		note("braced", f.get_instance_id())
		return give * 0.09
	return give


func _impact(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, frac: float, frozen: bool) -> bool:
	if impulse_left >= 0.0 and impulse_left < 0.05:
		return false
	return super(f, p, at, way, frac, frozen)


func received(f: Fighter, _p: VoxelPart, at: Vector3, flat: Vector3, k: float) -> void:
	if spec.form in ["raise", "rune"] and mobile(f) and not Brace.braced(f, flat, 0.48):
		var up := minf(float(told.drive) * 0.62, float(cfg.up_mps))
		if up > 0.09 and control(f, 0.22) > 0.0:
			for p: VoxelPart in f.parts:
				if is_instance_valid(p) and not p.severed and not p.missing and not p.freeze:
					p.apply_central_impulse(UP * up * p.mass)
			note("updraft")
	flare(at, k)


func _clear_clouds(at: Vector3, r: float) -> void:
	for other in home._alive():
		if other != self and not other.retired:
			other.gust(at, r)
	note("cloud_lane", at)


func on_width(origin: Vector3, way: Vector3, _near: float, far: float, arc: float, ray: bool) -> void:
	if ray:
		if age < shape_next:
			return
		shape_next = age + 0.19
		passed_m = 0.0
	while passed_m + 0.57 <= far:
		passed_m += 0.57
		var at := origin + way * passed_m
		if sees(origin, at):
			_clear_clouds(at, clampf(width(passed_m, arc, ray), 0.34, 2.15))


func setup_site(q: Dictionary) -> void:
	_clear_clouds(q.at + UP * 0.42, float(q.r))


func _stage(q: Dictionary) -> void:
	super(q)
	if q.get("narrow", false):
		q.measure = Tuning.f("size.min_scale")
	if spec.form in ["wall","raise","rune","nova"]:
		q.r = float(q.peak) * clampf(float(q.measure) * 0.65, 0.43, 1.0)
		q.radius = q.r


func _sweep(q: Dictionary) -> void:
	if not q.get("narrow", false) or spec.form not in ["nova", "rune", "wall", "raise"]:
		super(q)
		return
	# A pinched front uses its new footprint immediately. The delay for
	# outward growth never runs on a front that can no longer grow.
	var original := reverse
	reverse = true
	super(q)
	reverse = original


func update_site(q: Dictionary, _dt: float) -> void:
	if age >= float(q.get("gust_due", 0.0)):
		q["gust_due"] = age + 0.25
		_clear_clouds(q.at + UP * (0.32 + float(q.measure) * 0.45), float(q.r))


func reverse_at(at: Vector3, r: float) -> void:
	for q: Dictionary in fields:
		if q.at.distance_to(at) < float(q.r) + r:
			q["narrow"] = true
			note("narrowed", q.at)
	for g: Dictionary in airwave.gusts:
		var front: Vector3 = g.from + g.dir * airwave.head(g)
		if front.distance_to(at) < r + width(airwave.head(g), g.half, false):
			section = Tuning.f("size.min_scale")
			g["pinch"] = true
			note("narrowed", front)


func at_range(m: float) -> float:
	if airwave != null and not airwave.gusts.is_empty() and airwave.gusts[0].get("pinch", false):
		return Tuning.f("size.min_scale")
	return super(m)
