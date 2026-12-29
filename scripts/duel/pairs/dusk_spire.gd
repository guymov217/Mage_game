extends "res://scripts/duel/pairs/waxing_flight.gd"
## Swelling darkness. The travelling body has mass. Its wake is optical
## only and shares one zone slot, one damage ledger and one control claim.
const Smoke := preload("res://scripts/duel/pairs/dusk_spire_art.gd")
var plumes := []
var _beam_tip := Vector3.INF
var _beam_next := 0.0
var _beam_target := 0


func start() -> void:
	add_to_group(&"pair_conceals_trace")
	super()


func release_look() -> Dictionary:
	return {"chunks":Smoke.INK, "sparks":[Smoke.AMBER, Smoke.EDGE], "light":Smoke.AMBER, "n":12}


func _picture(t: float, _v: float, lens: Dictionary) -> Array:
	return Smoke.seedling(lens.k, 0.0 if quiet else t)


func glows() -> Array:
	return []


func paint(out: Array) -> void:
	Smoke.draw(self, out)


func _impact(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, frac: float, frozen: bool) -> bool:
	if not is_instance_valid(f) or f.is_queued_for_deletion() or not is_instance_valid(p) or p.is_queued_for_deletion():
		return false
	return super(f, p, at, way, frac * load_k(level), frozen)


func _drive_pressure(f: Fighter, p: VoxelPart, at: Vector3, flat: Vector3, k: float, push: float) -> void:
	# PressureGauge has matched the exact HitQueue or creature receipt.
	if retired or not home.live() or not eligible(f):
		return
	if source.is_queued_for_deletion() or f.is_queued_for_deletion() or p.is_queued_for_deletion():
		return
	var span := control(f, float(cfg.beast_s if f is Creature else cfg.check_s))
	if span > 0.0:
		f.stagger = maxf(f.stagger, span)
		note("checked", f.get_instance_id())
	note("pressure", f.get_instance_id())
	note("scale_hit", k)
	match spec.form:
		"bolt", "burst":
			_bloom(at, k)
		"beam":
			_beam_target = f.get_instance_id()
			_seam(ev.caster.tip(), at)
		"imbue":
			note("returned", f.get_instance_id())
	var look := DrawGauge.pay("size")
	look.colors = Smoke.INK
	look.cold = [Smoke.EDGE, Smoke.AMBER]
	pay_off(f, flat, push / maxf(0.1, Tuning.f("knockback.gain_hit")), look, "shadow")


func flare(at: Vector3, _k: float) -> void:
	splash(at, UP, 7, 1.65, 0.052, Smoke.INK, 0.44)


func on_surface(hit: Dictionary, k: float) -> void:
	_bloom(hit.at + hit.normal * 0.08, k)


func _bloom(at: Vector3, k: float) -> void:
	var foot := ground(at)
	if not foot.is_finite() or not sees(at, foot + UP * 0.08):
		return
	if spec.form == "burst":
		if plumes.is_empty():
			for base: Vector3 in ring(int(cfg.burst_n), float(cfg.burst_ring_m), foot):
				_plant(base, k, float(cfg.zone_s))
	else:
		_plant(foot, k, float(cfg.zone_s))


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or retired:
		return
	var f: Fighter = jet.hit.get("fighter")
	reached_m = jet.from.distance_to(jet.to)
	level = at_range(reached_m)
	if is_instance_valid(f):
		_impact(f, jet.hit.part, jet.to, jet.dir, 0.86, false)
		if not eligible(f) or _beam_target != f.get_instance_id() or DuelWard.covers(f, jet.dir):
			return
	elif jet.hit.get("ward", false) or jet.hit.get("curtain", false):
		return
	if age >= _beam_next:
		_seam(jet.from, jet.to)


func _seam(a: Vector3, b: Vector3) -> void:
	_beam_next = age + float(cfg.read_s)
	if plumes.size() >= int(cfg.cap) or b.distance_to(_beam_tip) < float(cfg.width_m):
		return
	_beam_tip = b
	var n := clampi(ceili(a.distance_to(b) / float(cfg.jet_step_m)), 1, int(cfg.cap))
	for i in range(1, n+1):
		var sample := a.lerp(b, i/float(n))
		var foot := ground(sample)
		if foot.is_finite() and sees(sample, foot + UP * 0.08):
			_plant(foot, at_range(a.distance_to(sample)), float(cfg.zone_s))


func imbue() -> void:
	super()
	var base := _behind()
	if base.is_finite():
		_plant(base, mantle_k, coat)


func mantle_facing() -> Vector3:
	return Vector3(sin(ev.caster.face_yaw), 0, cos(ev.caster.face_yaw))


func _behind() -> Vector3:
	var shoulder := source.torso.global_position
	var base := ground(shoulder - mantle_facing()*float(cfg.back_m))
	if base.is_finite() and sees(shoulder, base + UP*0.6):
		return base
	return Vector3.INF


func setup_site(q: Dictionary) -> void:
	if spec.form == "imbue":
		return
	if spec.form == "raise":
		q.end = age + float(cfg.raise_s)
	_plant(q.at, q.measure, q.end-age, q)


func _plant(at: Vector3, k: float, span: float, site := {}) -> void:
	if retired or not at.is_finite() or plumes.size() >= int(cfg.cap):
		return
	var radius := float(cfg.width_m)
	for old: Dictionary in plumes:
		if old.at.distance_to(at) < radius:
			return
	var cap := _ceiling(at)
	if spec.form == "burst":
		cap = minf(cap, float(cfg.burst_peak_m))
	plumes.append({"at":at, "born":age, "end":age+span, "k":k, "cap":cap, "site":site, "thin":false})
	if not told.has("bloom"):
		cue("steam_burst", at)
	note("bloom", plumes.size())


func _ceiling(at: Vector3) -> float:
	var cap := Tuning.f("combo.dark_column.height_m")
	var roof := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+UP*0.08, at+UP*cap, MASK))
	if not roof.is_empty():
		cap = minf(cap, roof.position.y-at.y)
	return cap


func height(q: Dictionary) -> float:
	var k := float(q.k)
	if not q.site.is_empty():
		k = q.site.measure
	elif spec.form == "imbue":
		k = mantle_k
	var u := inverse_lerp(Tuning.f("size.min_scale"), Tuning.f("size.max_scale"), k)
	var top := lerpf(float(cfg.puff_m), Tuning.f("combo.dark_column.height_m"), u*u)
	if q.thin:
		top = float(cfg.puff_m)
	var rise := float(cfg.wall_rise_s if spec.form == "wall" else cfg.rise_s)
	return minf(q.cap, top) * smoothstep(0.0, rise, age-q.born) * smoothstep(0.0, float(cfg.fade_s), q.end-age)


# Clip to the vertical slab first. The closest point in XZ must lie in
# that same interval, including for a vertical gaze or a point contact.
func _cuts(q: Dictionary, a: Vector3, b: Vector3, margin := 0.0) -> bool:
	var h := height(q)
	if h <= 0.0:
		return false
	var low: float = q.at.y-margin
	var high: float = q.at.y+h+margin
	if maxf(a.y, b.y)<low or minf(a.y, b.y)>high:
		return false
	var lo := 0.0
	var hi := 1.0
	var d := b-a
	if not is_zero_approx(d.y):
		var t0 := (low-a.y)/d.y
		var t1 := (high-a.y)/d.y
		lo = maxf(lo, minf(t0, t1))
		hi = minf(hi, maxf(t0, t1))
	var start := (a-Vector3(q.at)).slide(UP)
	var run := d.slide(UP)
	var t := clampf(-start.dot(run)/run.length_squared(), lo, hi) if not run.is_zero_approx() else lo
	return (start+run*t).length() <= float(cfg.width_m)+margin


func obscures(a: Vector3, b: Vector3) -> bool:
	if retired or not a.is_finite() or not b.is_finite():
		return false
	for q: Dictionary in plumes:
		if _cuts(q, a, b):
			return true
	return false


func hides_trace(viewer: Wizard, author: Wizard) -> bool:
	if retired or plumes.is_empty() or not is_instance_valid(viewer) or not is_instance_valid(author) or viewer == author:
		return false
	if not is_instance_valid(viewer.f) or not is_instance_valid(viewer.f.head) or not is_instance_valid(author.f):
		return false
	var hand: Caster = home.room.hand(author.slot)
	var point := author.tip()
	if is_instance_valid(hand) and hand.wizard == author and is_instance_valid(hand.input):
		var trace := hand.input.trace
		if is_instance_valid(trace) and trace.is_inside_tree() and not trace.released:
			point = trace.global_position
	return obscures(viewer.f.head.global_position, point)


func _clear(q: Dictionary) -> void:
	plumes.erase(q)
	if not q.site.is_empty() and fields.has(q.site):
		finish(q.site)


func lit_segment(a: Vector3, b: Vector3, width: float, _skin: Fighter = null) -> void:
	_counter(a, b, width, "lit")


func gust(at: Vector3, r: float) -> void:
	_counter(at, at, r, "scattered")


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "light":
		lit_segment(at, at, r)
	elif school == "size":
		reverse_at(at, r)
		_counter(at, at, r, "shrunk")


func _counter(a: Vector3, b: Vector3, r: float, why: String) -> void:
	if retired or not a.is_finite() or not b.is_finite():
		return
	var changed := false
	for q: Dictionary in plumes.duplicate():
		if _cuts(q, a, b, r):
			if why == "shrunk":
				q.thin = true
			else:
				_clear(q)
			changed = true
	if changed:
		_beam_next = age + float(cfg.counter_s)
		cue("prism_split" if why == "lit" else "sand_blown", a)
		note(why)


func upkeep(_dt: float) -> void:
	for q: Dictionary in plumes.duplicate():
		if age >= float(q.end) or (spec.form == "imbue" and coat <= 0.0):
			_clear(q)
		elif spec.form == "imbue":
			# Move a single mantle, without leaving a trail or crossing cover.
			var base := _behind()
			if not base.is_finite():
				_clear(q)
			elif base.distance_squared_to(q.at) > 0.0025:
				q.at = base
				q.cap = _ceiling(base)


func extra() -> bool:
	return not plumes.is_empty()


func stop_all() -> void:
	plumes.clear()
	if is_in_group(&"pair_conceals_trace"):
		remove_from_group(&"pair_conceals_trace")
