extends "res://scripts/duel/pairs/pressure_gauge.gd"
## The foremost voxel of the front must get to a body. No instant hit at
## the far end of a lane. A real wall blocks a side lane independently.
const Wind := preload("res://scripts/duel/pairs/gale.gd")
var airwave: Wind
var shape_next := 0.0
var section := 1.0


func start() -> void:
	airwave = Wind.new(self, float(cfg.speed_mps))
	super()


func bolt() -> void:
	_launch(float(cfg.range_m), 0.0 if distance_body else float(cfg.angle_deg))


func burst() -> void:
	_launch(float(cfg.burst_m), float(cfg.burst_deg if distance_body else cfg.fan_deg))


func _launch(reach: float, angle: float) -> void:
	airwave.blow(ev.tip, ev.aim_dir, angle, reach, float(cfg.wind_s))
	note("launched", reach)


func width(dist: float, arc: float, ray: bool) -> float:
	if ray:
		return at_range(dist) * float(cfg.beam_width)
	var base := at_range(dist) * float(cfg.jet_m) * 0.5 if distance_body else 0.06
	return base + tan(arc) * dist


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or age < sample_due:
		return
	sample_due = age + float(cfg.read_s)
	var end: float = jet.from.distance_to(jet.to)
	if is_instance_valid(jet.hit.get("fighter")):
		level = at_range(end)
		_impact(jet.hit.fighter, jet.hit.part, jet.to, jet.dir, 0.9, false)
	_read(jet.from, jet.dir, 0.0, end, 0.0, true)


func _read(origin: Vector3, way: Vector3, near: float, far: float, arc: float, ray: bool) -> void:
	var candidates := []
	for f: Fighter in others():
		if not eligible(f) or struck.has(f.get_instance_id()):
			continue
		for a: Vector3 in meets_at(f, origin, way, far):
			var metres := (a - origin).dot(way)
			if metres < near - 0.09 or metres > far + 0.07:
				continue
			var lateral := a.distance_to(origin + way * metres)
			if lateral > width(metres, arc, ray) + 0.13 or not sees(origin, a):
				continue
			var p := brushes(f, a, 0.57) if f is Creature else f.torso
			if distance_body:
				var first := SpellPhysics.beam_contact(origin, a, source)
				if first.has("at") and origin.distance_to(first.at) < origin.distance_to(a) and first.get("fighter") != f:
					continue
			candidates.append({"f":f, "p":p, "at":a, "m":metres})
			break
	candidates.sort_custom(func(a, b): return a.m < b.m)
	for row_: Dictionary in candidates:
		level = at_range(row_.m)
		var k := clampf(1.0 - float(row_.m) / float(cfg.range_m) * 0.31, 0.54, 1.0)
		if distance_body:
			k = minf(1.0, load_k(level) * 1.41) / maxf(1.0, level * 0.8)
		_impact(row_.f, row_.p, row_.at, origin.direction_to(row_.at), k, false)
	on_width(origin, way, near, far, arc, ray)


func on_width(_origin: Vector3, _way: Vector3, _near: float, _far: float, _arc: float, _ray: bool) -> void:
	pass


func upkeep(dt: float) -> void:
	airwave.step(dt)
	if age >= sample_due:
		for g: Dictionary in airwave.gusts:
			sample_due = age + float(cfg.read_s) * 0.74
			_read(g.from, g.dir, airwave.tail(g), airwave.head(g), g.half, false)


func extra() -> bool:
	return airwave != null and not airwave.gusts.is_empty()


func stop_all() -> void:
	if airwave != null:
		airwave.gusts.clear()


func details(out: Array) -> void:
	for g: Dictionary in airwave.gusts:
		var a := airwave.tail(g)
		var b := airwave.head(g)
		for i in 4:
			var m := lerpf(a, b, (i + 1) * 0.25)
			DrawGauge.feather(out, g.from + g.dir * m, g.dir, width(m, g.half, false), i, distance_body, quiet)
	for q: Dictionary in loans:
		if Loose.valid(q):
			DrawGauge.clamps(out, q.body.global_position + UP * (0.37 if q.body is Breakable else 0.03), 0.33 * float(q.k), DrawGauge.ROSE)
