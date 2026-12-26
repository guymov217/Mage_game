extends "res://scripts/duel/pairs/pair_forms.gd"
const Arc := preload("res://scripts/duel/pairs/arc_path.gd")
const Art := preload("res://scripts/duel/pairs/scatter_art.gd")
var poles := []
var arcs := []
var _pending := false
var _counter := {}
var _next := 0.0
var _beats := {}


func release_look() -> Dictionary:
	return {"chunks":[Art.GOLD, Art.INK], "sparks":[Art.WHITE, Art.GOLD], "light":Art.INK, "n":14}


func bolt() -> void:
	_pending = true
	cue("prism_ray", ev.tip)


func burst() -> void:
	_pending = true
	cue("prism_split", ev.tip)


func nova() -> void:
	_pending = true
	cue("charge_hum_rise", feet_point())


func wall() -> void:
	poles = row(int(cfg.wall_n), float(cfg.wall_half_m))
	if not poles.is_empty():
		lasting = true
		_next = float(cfg.arm_s)
		cue("charge_hum_rise", poles[poles.size() / 2])


func raise() -> void:
	var base := spot_ahead()
	if base.is_finite():
		poles.append(base)
		lasting = true
		_next = float(cfg.arm_s)
		cue("fuse_light", base)


func rune() -> void:
	var base := spot_ahead()
	if base.is_finite():
		set_trap(base, float(cfg.rune_m))
		cue("rune_carve", base)


func imbue() -> void:
	set_coat(_shed)
	cue("fuse_light", ev.tip)


func _shed(h: HitEvent, part: VoxelPart) -> void:
	if retired or not is_instance_valid(part):
		return
	coat = 0.0
	_counter = {"at":part.global_position, "slot":h.caster_id}
	note("shed")


func hazard(at: Vector3) -> Vector3:
	for foot: Vector3 in poles:
		if at.distance_to(foot) <= (float(cfg.rod_m) if spec.form == "raise" else 1.6):
			return foot
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if not arcs.is_empty():
		return [{"at":arcs.back().b, "c":Art.GOLD, "e":2.15, "r":2.45}]
	if not poles.is_empty():
		return [{"at":poles[poles.size() / 2] + UP, "c":Art.INK, "e":1.75, "r":2.8}]
	return []


var pops := []


func busy() -> bool:
	return _pending or not _counter.is_empty() or not pops.is_empty() or not arcs.is_empty() or not poles.is_empty()


func _burst_at(at: Vector3, way: Vector3, k: float) -> void:
	# An air touch here, never along the arc. Steam in the gap survives.
	home.touch("air", "blunt", at, 0.0, at - way, self, source.slot)
	pops.append({"at":at, "d":way, "born":age, "scale":maxf(0.48, sqrt(k))})
	splash(at, way, 9, 3.8, 0.055, [Art.INK, Art.WHITE], 0.75)
	cue("fuse_spit", at)
	note("pop", at)


func _landing(h: Dictionary, push_from := Vector3.INF) -> void:
	arcs.append({"a":h.a, "b":h.at, "born":age})
	var a: Vector3 = push_from if push_from.is_finite() else h.a
	var way := a.direction_to(h.at)
	var k := float(h.k)
	if h.f == null:
		if h.kind in ["metal", "pool"]:
			home.touch("lightning", "burn", h.at, 0.0, h.a, self, source.slot)
			_burst_at(h.at, way, k)
			note("relay", h.kind)
		elif h.kind == "grounded":
			cue("impact_earth", h.at)
		return
	var f: Fighter = h.f
	var p: VoxelPart = h.part
	if not is_instance_valid(p) or p.severed or p.missing or DuelDodge.passing(f):
		return
	var id := f.get_instance_id()
	var beats := int(cfg.beam_beats) if spec.form == "beam" else 1
	var count := int(_beats.get(id, 0))
	if count >= beats:
		return
	var flat := way.slide(UP).normalized()
	if flat.is_zero_approx():
		flat = flat_aim()
	var axis := (flat + UP * clampf(way.y, 0.12, 0.45)).normalized()
	var impact := blow(f, p, h.at, axis, budget * k * float(cfg.body_k) / beats, "lightning", "burn", float(cfg.heat) * k / beats)
	if impact == null:
		return
	impact.set_meta(&"school_trial", true)
	impact.set_meta(&"bone_safe", true)
	impact.charge_e = float(cfg.charge) * k / beats
	eats(impact, float(cfg.pit_m) * sqrt(k))
	_beats[id] = count + 1
	_burst_at(h.at, axis, k)
	var share_k := Tuning.f("combo.payload_share") if k >= 1.0 else k
	var speed := float(cfg.recoil_mps) * share_k * clampf(spec.power, 0.62, 1.25)
	# Front-load the first shove. Each new pulse must find its own link.
	var portion := (0.49 if count == 0 else 0.51 / (beats - 1)) if beats > 1 else 1.0
	pay_off(f, axis, speed * portion, {"kind":"smoulder", "top":0.43, "climb_s":0.22, "burn_s":0.37, "linger_s":0.58}, "air")
	note("blast", axis)
	note("origin", a)
	note("pulses", count + 1)


func _arc(a: Vector3, dir: Vector3) -> void:
	for h: Dictionary in Arc.shoot(self, a, dir, float(cfg.beam_m)):
		_landing(h)


func _to(a: Vector3, f: Fighter, p: VoxelPart, push_from := Vector3.INF) -> void:
	var b := p.global_position
	if a.distance_to(b) < 0.46:
		a = b - flat_aim() * 0.55
	_landing(Arc.segment(self, a, b, {}, {"f":f}, true), push_from)


func _wave() -> void:
	var radial := spec.form == "nova"
	var centre := source.torso.global_position if radial else ev.tip
	var r := float(cfg.nova_m) if radial else float(cfg.burst_m)
	for item: Array in near(centre, r):
		var p: VoxelPart = item[2]
		var dir := centre.direction_to(p.global_position)
		if radial or flat_aim().angle_to(dir.slide(UP)) < deg_to_rad(float(cfg.fan_deg)):
			_to(centre, item[0], p)
	for o: Dictionary in Arc.conductors(self, centre):
		if o.has("f") or centre.distance_to(o.at) > r:
			continue
		if radial or flat_aim().angle_to(centre.direction_to(o.at).slide(UP)) < deg_to_rad(float(cfg.fan_deg)):
			_landing(Arc.segment(self, centre, o.at, {}, o, true))


func _gate() -> void:
	var rod := spec.form == "raise"
	var reach := float(cfg.rod_m) if rod else float(cfg.gate_m)
	for foot: Vector3 in poles:
		var top := foot + UP * (float(cfg.rod_height_m) if rod else 1.81)
		for item: Array in near(foot + UP * 0.81, reach):
			var f: Fighter = item[0]
			if _beats.has(f.get_instance_id()):
				continue
			if rod and float(item[1]) > 2.1 and not Arc.Pulse.conductive(self, f):
				continue
			if sees(top, item[2].global_position):
				_to(top, f, item[2], foot + UP * 0.87)


func work(dt: float) -> void:
	arcs = arcs.filter(func(q): return age - q.born < float(cfg.flash_s))
	pops = pops.filter(func(q): return age - q.born < float(cfg.pop_s))
	if age >= spec.duration_s:
		poles.clear()
	if retired or not home.live():
		poles.clear()
		_pending = false
		_counter.clear()
		held = -1.0
		return
	if _pending:
		_pending = false
		if spec.form == "bolt":
			_arc(ev.tip, ev.aim_dir)
		else:
			_wave()
	if not _counter.is_empty():
		for item: Array in near(_counter.at, float(cfg.grab_m)):
			var f: Fighter = item[0]
			if f is Creature or f.slot == _counter.slot:
				_to(_counter.at, f, item[2])
				break
		_counter.clear()
	if held >= 0.0:
		var q := stream(dt)
		if not q.is_empty() and age >= _next:
			_next = age + float(cfg.beam_step_s)
			_arc(q.from, q.dir)
	if not poles.is_empty() and age >= _next:
		_next = age + float(cfg.gate_step_s)
		_gate()
	var victim := sprung(true)
	if victim != null:
		var at: Vector3 = trap.at + UP * 0.065
		trap.clear()
		var iron := Arc.conductors(self, at).filter(func(o): return o.kind == "metal" and not o.has("f"))
		var anchor := Arc.nearest(self, iron, at, Tuning.f("lightning.chain_range_m"))
		var origin: Vector3 = anchor.get("at", at)
		if not anchor.is_empty():
			arcs.append({"a":origin, "b":at, "born":age})
		_to(at, victim, victim.torso, origin)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "earth":
		return
	poles = poles.filter(func(p): return at.distance_to(Geometry3D.get_closest_point_to_segment(at, p, p + UP * float(cfg.rod_height_m))) > r + 0.19)
	if not trap.is_empty() and at.distance_to(trap.at) <= r + float(trap.r):
		trap.clear()
