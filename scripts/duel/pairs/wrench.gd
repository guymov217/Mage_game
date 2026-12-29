extends "res://scripts/duel/pairs/waxing_flight.gd"
## The ball owns the magnet. Its receiver never acquires an intrinsic field.
const WrenchArt := preload("res://scripts/duel/pairs/wrench_art.gd")
const Fixtures := preload("res://scripts/duel/pairs/wrench_fixtures.gd")
const Plate := preload("res://scripts/duel/pairs/forge_contact.gd")
var fixtures := Fixtures.new()
var tugs := []
var scrambled := false
var _next_pulse := {}
var _claimed := false
var _site := Vector3.INF
var _surface_due := 0.0


func start() -> void:
	super()
	cue("brand_out", ev.tip)


func release_look() -> Dictionary:
	return WrenchArt.release(spec.subject, spec.payload)


func _picture(t: float, _v: float, lens: Dictionary) -> Array:
	return WrenchArt.flight(lens.k, 0.0 if quiet else t, scrambled)


func paint(out: Array) -> void:
	WrenchArt.show(self, out)


func glows() -> Array:
	return WrenchArt.glows(self)


func _impact(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, frac: float, _frozen: bool) -> bool:
	if not eligible(f) or f.is_queued_for_deletion() or not is_instance_valid(p) or p.fighter != f or p.severed or p.missing or p.is_queued_for_deletion():
		return false
	var id := f.get_instance_id()
	var pulse := struck.has(id)
	if pulse and (spec.form != "beam" or age < float(_next_pulse.get(id, INF))):
		return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f, d, at, "metal"):
		return false
	var weight := frac * load_k(level)
	var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id <= 0 else 0
	var share_j := budget * weight * (0.12 if pulse else float(cfg.impact))
	var h := blow(f, p, at, d, share_j, "metal", "blunt")
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * maxf(0.52, sqrt(weight)) * (0.42 if pulse else 1.0))
	var tile := {} if pulse else Plate.pick(f, p, h.point, float(cfg.plate_m))
	# Capture the actual tile before resolution. Never substitute newly fitted armour.
	_watch_section(h, f, p, cells, {"tile":tile, "d":d, "k":level, "weight":weight,
		"pulse":pulse, "anchor":_site, "point":h.point, "at":h.point, "lp":p.to_local(h.point)})
	_next_pulse.erase(id)  # Only a receipt can reopen the stream on this body.
	return true


func _measure_reply(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if result.get("deflected", false):
		_measure_hits.waiting.erase(h)
		return
	super(h, f, p, result)


func _finish_measures() -> void:
	for q: Dictionary in _measure_hits.take(self):
		var p := _accepted_section(q)
		if p == null or p.is_queued_for_deletion() or q.f.is_queued_for_deletion() or q.f.untouchable:
			continue
		if spec.form == "beam":
			_next_pulse[q.f.get_instance_id()] = age + float(cfg.beam_tick)
		if q.pulse:
			note("pulses", int(told.get("pulses", 0)) + 1)
			continue
		var f: Fighter = q.f
		var flat := (q.d as Vector3).slide(UP).normalized()
		if flat.is_zero_approx():
			flat = flat_aim()
		var push := minf(Tuning.f("combo.max_push"), float(cfg.push_mps) * sqrt(float(q.weight)))
		q.point = q.at if q.has("arrival") else p.to_global(q.lp)
		pay_off_at(f, flat, push / maxf(0.1, Tuning.f("knockback.gain_hit")), WrenchArt.pay(), "metal", p, q.point)
		note("pressure", f.get_instance_id())
		note("scale_hit", q.k)
		note("drive", push)
		if spec.form == "imbue":
			note("returned", f.get_instance_id())
		if pops.size() < 6:
			pops.append({"at":q.point, "k":q.k, "born":age})
		cue("brand_clang", q.point)
		if scrambled:
			continue
		if not q.anchor.is_finite():
			_gather(q.point, q.k)
		if q.tile.is_empty():
			note("bare", f.get_instance_id())
			continue
		if _claimed or not mobile(f) or not Plate.take(self, q.tile, true):
			continue
		var anchor: Vector3 = q.anchor
		if not anchor.is_finite():
			# The iron lodges off the struck face, on the incoming side.
			anchor = q.point - flat * float(cfg.anchor_m) + flat.cross(UP) * 0.38
		var span := control(f, float(cfg.pull_s)) if sees(p.global_position, anchor) else 0.0
		if span <= 0.0:
			Plate.release(self, q.tile)
			continue
		_claimed = true
		tugs.append({"part":p, "tile":q.tile, "at":anchor, "k":q.k, "until":age + span, "spent":0.0})
		note("plate", p.get_instance_id())
		cue("tether_strain", q.point)


func _drop(q: Dictionary) -> void:
	Plate.release(self, q.tile)
	tugs.erase(q)


func upkeep(dt: float) -> void:
	fixtures.busy(self)
	for q: Dictionary in tugs.duplicate():
		if age >= q.until or not Plate.live(self, q.tile):
			_drop(q)
			continue
		var p: VoxelPart = q.part
		var f: Fighter = p.fighter
		var face := p.to_global(q.tile.lp)
		if not eligible(f) or f.is_queued_for_deletion() or not mobile(f) or p.is_queued_for_deletion() \
				or p.freeze or p.stone or face.distance_to(q.at) > float(cfg.break_m) or not sees(face, q.at):
			_drop(q)
			continue
		var delta: Vector3 = q.at - face
		var cap := minf(float(cfg.pull_mps) * load_k(q.k), minf(Tuning.f("combo.max_push"), float(home.room.limits().dv_mps)))
		var dv := minf(cap - float(q.spent), minf(delta.length() * 12.0, cap / float(cfg.pull_s)) * dt)
		if dv > 0.0:
			p.apply_impulse(delta.normalized() * dv * p.mass, face - p.global_position)
			q.spent += dv
			note("tug", q.spent)


func _gather(at: Vector3, k: float) -> void:
	if not scrambled and home.live() and k >= float(cfg.fixture_scale) and fixtures.pull(self, at, k) > 0:
		cue("brand_rack", at)


func on_surface(hit: Dictionary, k: float) -> void:
	_gather(hit.at + hit.normal * 0.08, k)


func _lane(dt: float) -> void:
	super(dt)
	if not jet.is_empty() and not jet.hit.is_empty() and not is_instance_valid(jet.hit.get("fighter")) and age >= _surface_due:
		_surface_due = age + float(cfg.beam_tick)
		_gather(jet.to - jet.dir * 0.08, at_range(jet.from.distance_to(jet.to)))


func _sweep(q: Dictionary) -> void:
	_site = q.at + UP * (0.19 if spec.form == "rune" else 0.86)
	super(q)
	_site = Vector3.INF


func update_site(q: Dictionary, _dt: float) -> void:
	if spec.form == "imbue" or q.measure < float(cfg.fixture_scale) or q.measure <= q.get("sampled_k", 0.0):
		return
	# Check at the first strong phase and once more at peak, never every frame.
	q["sampled_k"] = INF if q.measure >= Tuning.f("size.max_scale") else Tuning.f("size.max_scale") - 0.001
	_gather(q.at + UP * (0.19 if spec.form == "rune" else 0.86), q.measure)
	if is_instance_valid(home.scar):
		home.scar.mark(q.at, 0.31, "soil")


func spark(at: Vector3, r: float) -> void:
	if retired or scrambled:
		return
	for q: Dictionary in tugs + fields + marks:
		if at.distance_to(q.at) <= r + float(q.get("r", 0.24)) or (q.has("part") and is_instance_valid(q.part) and at.distance_to(q.part.global_position) <= r + 0.24):
			_scramble(at)
			return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and _original_body(p) and p.pos.distance_to(at) <= r + p.radius:
			_scramble(at)
			return
	if (not jet.is_empty() and Geometry3D.get_closest_point_to_segment(at, jet.from, jet.to).distance_to(at) <= r) \
			or (not trap.is_empty() and at.distance_to(trap.at) <= r + trap.r) \
			or (coat > 0.0 and at.distance_to(source.torso.global_position) <= r + 0.45):
		_scramble(at)


func _scramble(at: Vector3) -> void:
	scrambled = true
	for q: Dictionary in tugs.duplicate():
		_drop(q)
	note("scrambled", at)
	cue("tether_snap", at)


func extra() -> bool:
	return not tugs.is_empty() or fixtures.busy(self)


func stop_all() -> void:
	for q: Dictionary in tugs.duplicate():
		_drop(q)
	fixtures.clear(self)
