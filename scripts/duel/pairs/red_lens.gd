extends "res://scripts/duel/pairs/waxing_flight.gd"
## Size then Blood. Reserve the visible cuts before the physical hit can
## open another. Only a receipt can attach a thread to a surviving cut.
const Glass := preload("res://scripts/duel/pairs/red_lens_art.gd")
const OWNER := &"ar_red_lens"
var threads := {}
var next_pulse := {}


func release_look() -> Dictionary:
	return {"chunks":Glass.RUBY, "sparks":[Glass.AMBER, Glass.ROSE], "light":Glass.ROSE, "n":14}


func _picture(t: float, _speed: float, lens: Dictionary) -> Array:
	var out := []
	Glass.lens(out, Vector3.ZERO, Vector3.FORWARD, lens.k, 0.0 if quiet else t)
	return out


func bolt() -> void:
	super()
	cue("orb_seat", ev.tip)


func burst() -> void:
	super()
	cue("rain_blown", ev.tip)


func _available(p: VoxelPart) -> bool:
	if p.is_queued_for_deletion() or p.severed or p.missing or p.stone or p.freeze or SpellHits.cauterized(p):
		return false
	for key: StringName in [&"rime_stump", &"cocoon_dry", &"chilblain_hold", &"blood_finger", &"edge_flow", &"deep_bruise", &"scented_cut"]:
		if p.has_meta(key):
			return false
	return float(p.get_meta(&"razor_wet_until", 0.0)) <= VoxelPart.clock()


func _exposure(f: Fighter, at: Vector3, k: float) -> Dictionary:
	var cuts := []
	var clean := true
	var eye := source.torso.global_position
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or p.bleed + p.artery <= 0.0:
			continue
		clean = false
		var cut: Dictionary = p.get_meta(&"wind_cut", {})
		if cut.is_empty() or not _available(p) or p.has_meta(OWNER) or cut.rank != p.get_meta(&"life_cut_order", 0):
			continue
		var pos := p.to_global(cut.lp)
		var normal := (p.global_basis * (cut.normal as Vector3)).normalized()
		if normal.dot(pos.direction_to(eye)) <= 0.0 or not sees(eye, pos):
			continue
		cuts.append({"p":p, "lp":cut.lp, "rank":cut.rank, "gap":at.distance_to(pos), "normal":cut.normal})
	cuts.sort_custom(func(a: Dictionary, b: Dictionary): return a.gap < b.gap)
	if cuts.size() > 1:
		var u := inverse_lerp(float(cfg.focus_scale), Tuning.f("size.max_scale"), k)
		while cuts.size() > 1 and (u <= 0.0 or (u < 1.0 and cuts.back().gap > u * float(cfg.spread_m))):
			cuts.pop_back()
	return {"clean":clean, "cuts":cuts}


func _impact(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, frac: float, _frozen: bool) -> bool:
	if not eligible(f) or f.is_queued_for_deletion() or not is_instance_valid(p) or p.is_queued_for_deletion():
		return false
	if p.fighter != f or p.missing or p.severed or p.freeze or p.stone:
		return false
	var id := f.get_instance_id()
	var pulse := struck.has(id)
	if pulse and (spec.form != "beam" or age < float(next_pulse.get(id, INF))):
		return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f, d, at, "size"):
		return false
	var k := level if live_edge else at_range(ev.tip.distance_to(at))
	var weight := frac * load_k(k)
	var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id <= 0 else 0
	var impulse_share := float(cfg.beam_share) if pulse else float(cfg.impact) * weight
	var q := {} if pulse or f is Creature else _exposure(f, at, k)
	var h := blow(f, p, at, d, budget * impulse_share, "size")
	if h == null:
		return false
	# The shallow wound or its partition is the only external flow.
	h.set_meta(&"closed_contact", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(Tuning.arr("blades.cut_depth_cm")[0]) * 0.01 * (sqrt(impulse_share) if pulse else 1.0))
	if pulse:
		next_pulse[id] = INF
	q.merge({"pulse":pulse, "dir":d, "k":k, "weight":weight})
	_watch_section(h, f, p, cells, q)
	return true


func _finish_measures() -> void:
	for q: Dictionary in _measure_hits.take(self):
		var p := _accepted_section(q)
		if p == null or p.is_queued_for_deletion() or q.f.is_queued_for_deletion() or not BodyStep.hostile(self, q.f):
			continue
		var f: Fighter = q.f
		var id := f.get_instance_id()
		var at: Vector3 = q.h.point
		if spec.form == "beam":
			next_pulse[id] = age + float(cfg.beam_tick)
		if q.pulse:
			note("sustain", id)
			splash(at, -q.dir, 4, 1.3, 0.036, Glass.RUBY, 0.58)
			continue
		var flat := (q.dir as Vector3).slide(UP).normalized()
		var push := minf(Tuning.f("combo.max_push"), float(cfg.push_mps) * sqrt(q.weight))
		pay_off(f, flat_aim() if flat.is_zero_approx() else flat, push / Tuning.f("knockback.gain_hit"), Glass.pay(), "size")
		note("pressure", id)
		note("scale_hit", q.k)
		if spec.form == "imbue":
			note("returned", id)
		var span := control(f, float(cfg.control_s))
		if span > 0.0:
			f.stagger = maxf(f.stagger, span)
			note("flinch", id)
		cue("mud_splat", at)
		pops.append({"at":at, "born":age, "k":q.k})
		if not f is Creature:
			_bind(q, p, at)


func _bind(q: Dictionary, receiver: VoxelPart, at: Vector3) -> void:
	var shallow := float(Tuning.arr("blades.bleed")[0])
	if q.clean:
		# The engine can already have opened this very cut.
		if not _available(receiver):
			return
		if receiver.bleed + receiver.artery <= 0.0:
			receiver.bleed = shallow
			receiver.open_wound(receiver.to_local(at).clamp(-receiver.half_ext, receiver.half_ext), receiver.global_basis.inverse() * -q.dir, false, 0.0, shallow)
		note("shallow", receiver)
		return
	if q.cuts.is_empty():
		return
	var portion: float = shallow * (Tuning.f("blades.serrated_bleed_mult") - 1.0) / q.cuts.size()
	for cut: Dictionary in q.cuts:
		var p: VoxelPart = cut.p
		if not is_instance_valid(p) or p.fighter != q.f or p.has_meta(OWNER) or not _available(p):
			continue
		if p.get_meta(&"life_cut_order", 0) != cut.rank or p.bleed + p.artery <= 0.0:
			continue
		p.set_meta(OWNER, self)
		cut.merge({"f":q.f, "share":portion, "end":age + float(cfg.flow_s), "born":age, "focus":at - q.dir * 0.39, "count":q.cuts.size()})
		threads[p.get_instance_id()] = cut
		splash(p.to_global(cut.lp), p.global_basis * cut.normal, 5, 2.9 / sqrt(q.cuts.size()), 0.043, Glass.RUBY, 0.7)
	note("threads", threads.size())


func red_flow(p: VoxelPart) -> float:
	var row: Dictionary = threads.get(p.get_instance_id(), {})
	if row.is_empty() or retired or age >= row.end or p.fighter != row.f or not BodyStep.hostile(self, row.f):
		return 0.0
	if row.f.is_queued_for_deletion() or not home.can_hit(row.f):
		return 0.0
	if not _available(p) or p.get_meta(OWNER, null) != self or p.get_meta(&"life_cut_order", 0) != row.rank:
		return 0.0
	var flow := p.bleed + p.artery
	return maxf(0.0, minf(row.share, minf(flow, Tuning.f("blades.wound_bleed_cap") - flow)))


func _drop(id: int) -> void:
	var row: Dictionary = threads[id]
	if is_instance_valid(row.p) and row.p.get_meta(OWNER, null) == self:
		row.p.remove_meta(OWNER)
	threads.erase(id)


func upkeep(_dt: float) -> void:
	for id: int in threads.keys():
		var row: Dictionary = threads[id]
		if not is_instance_valid(row.p) or red_flow(row.p) <= 0.0:
			_drop(id)


func felt(school: String, at: Vector3, r: float, energy: float, origin: Vector3) -> void:
	if school == "life":
		for id: int in threads.keys():
			var row: Dictionary = threads[id]
			if is_instance_valid(row.p) and at.distance_to(row.p.to_global(row.lp)) <= r + row.p.half_ext.length():
				splash(row.p.to_global(row.lp), UP, 5, 0.9, 0.04, [Glass.AMBER], 0.5)
				_drop(id)
				note("released")
		return
	if school == "size":
		super(school, at, r, energy, origin)


func extra() -> bool:
	return not threads.is_empty()


func stop_all() -> void:
	for id: int in threads.keys():
		_drop(id)
	next_pulse.clear()


func glows() -> Array:
	var lamps := super()
	for lamp: Dictionary in lamps:
		lamp.c = Glass.ROSE
	return lamps


func paint(out: Array) -> void:
	Glass.show(self, out)
