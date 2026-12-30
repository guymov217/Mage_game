extends "res://scripts/duel/pairs/gravity_cast.gd"
## Size first changes the travelling matter. Size last changes the receiver.
## Never redraw a second projectile or repay the victim at the field's rim.
const BodyStep := preload("res://scripts/duel/pairs/measure_body.gd")
const Dial := preload("res://scripts/duel/pairs/measure_art.gd")
var distance_body := false
var reverse := false
var quiet := false
var changes := {}
var pops := []
var level := 1.0
var mantle_start := 0.0
var mantle_k := 1.0
var _measure_hits := BodyStep.Contacts.new()
var _check_scales := false


func start() -> void:
	_check_scales = (spec.subject + "+" + spec.payload) in ["size+fire", "fire+size", "size+water", "water+size",
		"air+size", "size+air", "ice+size", "telekinesis+size", "size+telekinesis",
		"size+psychic", "size+metal", "size+blades", "lightning+size", "size+lightning", "levitation+size", "size+levitation", "size+blood", "size+shadow", "earth+size", "size+earth", "size+arcane", "time+size", "size+time", "size+gravity", "sound+size", "size+sound", "size+space", "illusion+size", "size+illusion", "size+light", "size+alchemy", "nature+size", "size+nature", "levitation+shadow", "metal+shadow", "shadow+metal", "lightning+shadow", "life+shadow", "illusion+shadow",
		"lightning+necromancy", "levitation+necromancy", "necromancy+levitation", "metal+necromancy", "necromancy+metal",
		"life+necromancy", "necromancy+blood", "blood+necromancy", "necromancy+arcane", "arcane+necromancy", "necromancy+time", "time+necromancy",
		"necromancy+alchemy", "necromancy+illusion", "illusion+necromancy", "necromancy+sound", "sound+necromancy", "necromancy+nature", "nature+necromancy", "necromancy+light", "necromancy+animation", "necromancy+beasts", "lightning+beasts", "metal+beasts", "time+beasts", "levitation+beasts", "life+beasts", "life+time", "levitation+time"]
	if _check_scales:
		court.hits.landed.connect(_measure_reply)
	distance_body = spec.subject == "size"
	var index := 0 if distance_body else 1
	if ev.result != null and ev.result.glyphs.size() > index:
		reverse = ev.result.glyphs[index].polarity == RecognitionResult.Polarity.REVERSED
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func release_look() -> Dictionary:
	return Dial.release(spec.subject == "water" or spec.payload == "water")


func eligible(f: Fighter, single := 0) -> bool:
	return super(f, single) and (not _check_scales or BodyStep.hostile(self, f))


# A hovering creature has no player jump timer. Only a foot can
# spend these runes. A wind front may still catch a flier after launch.
func others() -> Array:
	var bodies := super()
	if not trap.is_empty() and (spec.subject + "+" + spec.payload) in ["air+size", "size+air", "ice+size", "telekinesis+size", "size+telekinesis"]:
		return bodies.filter(func(f: Fighter): return afloat(f).is_empty())
	return bodies


func _original_body(p: SolidPieces.Piece) -> bool:
	return not _check_scales or (p.caster == source and p.cast == cast_id and not p.has_meta(&"catcher_hold"))


func step_k() -> float:
	return Tuning.f("size.payload_step_down" if reverse else "size.payload_step_up")


func ratio(u: float) -> float:
	return lerpf(Tuning.f("size.min_scale"), Tuning.f("size.max_scale"), clampf(1.0 - u if reverse else u, 0.0, 1.0))


func at_range(m: float) -> float:
	return ratio(m / Tuning.f("size.grow_range_m")) if distance_body else 1.0


func load_k(k: float) -> float:
	if not distance_body:
		return 1.0
	return minf(1.0, k / Tuning.f("size.min_scale") / Tuning.f("size.max_mass_mult"))


func _size(p: SolidPieces.Piece) -> void:
	var k := at_range(p.pos.distance_to(ev.tip))
	p.set_meta(&"lens_native", k)
	if p.has_meta(&"lens_factor"):
		k = clampf(k * float(p.get_meta(&"lens_factor")), Tuning.f("size.min_scale"), Tuning.f("size.max_scale"))
	if p.has_meta(&"measure_turn"):
		k = maxf(Tuning.f("size.min_scale"), float(p.get_meta(&"measure_turn")) - p.age * 1.54)
	var r := float(cfg.bolt_m) * k
	p.mass_kg = budget * float(p.get_meta(&"measure_share")) * load_k(k) / float(cfg.speed_mps)
	p.radius = r
	p.clash_r = r + 0.018
	p.size_m = r * 2.0
	p.half = Vector3.ZERO
	p.set_meta(&"measure_k", k)
	var lens: Dictionary = p.get_meta(&"measure_visual")
	lens.r = r


func _send(dir: Vector3, part: float) -> void:
	var lens := {"r":float(cfg.bolt_m) * at_range(0.0)}
	var p := throw_body("water" if wet else "fire", budget * part, _arrive, _fly.bind(lens), ev.tip, dir, float(cfg.speed_mps))
	if p == null:
		return
	p.hits = p.bounces + 1
	p.kind = "blunt"
	p.can_sever = false
	p.g = 0.0
	p.g_after = 0.0
	p.set_meta(&"measure_share", part)
	p.set_meta(&"measure_visual", lens)
	_size(p)
	note("launched", p.id)


func _fly(t: float, _speed: float, lens: Dictionary) -> Array:
	return Dial.flight(t, lens.r, wet, distance_body, quiet)


func bolt() -> void:
	_send(ev.aim_dir, 1.0)


func burst() -> void:
	for i: int in [0, -1, 1]:
		_send(ev.aim_dir.rotated(UP, i * deg_to_rad(float(cfg.burst_deg))), 1.0 / 3.0)


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false) or not _original_body(p):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	level = float(p.get_meta(&"measure_k", 1.0))
	var power := 0.58 if spec.form == "burst" else 1.0
	if is_instance_valid(hit.get("fighter")):
		var offered := _impact(hit.fighter, hit.part, hit.at, hit.dir, power, false)
		if _check_scales:
			if offered:
				for q: Dictionary in _measure_hits.waiting.values():
					if q.f == hit.fighter and q.p == hit.part:
						q["surface"] = {"at":hit.at + hit.normal * 0.08, "power":power}
						break
			return
		if blocked.has(hit.fighter.get_instance_id()):
			return
	var at: Vector3 = hit.at + hit.normal * 0.08
	flare(at, level)
	world_contact(at, SolidPieces.breakable_of(hit.get("collider")), level)
	var spot := ground(at)
	if not spot.is_finite() or not sees(at, spot + UP * 0.075):
		return
	if distance_body:
		var count := marks.size()
		_point(spot, float(cfg.span_m) * level, power * 0.82)
		if marks.size() > count:
			marks.back()["measure"] = level
	elif wet and not is_instance_valid(hit.get("fighter")):
		pool(spot, float(cfg.span_m))


func flare(at: Vector3, k: float) -> void:
	if pops.size() < 7:
		pops.append({"at":at, "k":k, "born":age})
	splash(at, UP, 7, 1.7, 0.046, Dial.colors(wet), 0.77)
	cue("impact_floor", at)


func pool(at: Vector3, r: float) -> void:
	if at.is_finite() and not home.water_floor.lay(at, r, float(cfg.water_s)).is_empty():
		note("pool", at)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	var length: float = jet.from.distance_to(jet.to)
	level = at_range(length)
	if is_instance_valid(jet.hit.get("fighter")):
		var offered := _impact(jet.hit.fighter, jet.hit.part, jet.to, jet.dir, 0.9, false)
		if _check_scales and not _sampled:
			# A direct line stops at the first body. Reserve the floor or
			# broad flare against that same hit, even on the next tick.
			_sampled = true
			if offered:
				for q: Dictionary in _measure_hits.waiting.values():
					if q.f == jet.hit.fighter and q.p == jet.hit.part:
						q["lane"] = {"from":jet.from, "at":jet.to}
						break
		if blocked.has(jet.hit.fighter.get_instance_id()):
			return
	if not _sampled:
		_sampled = true
		_sample_lane(jet.from, jet.to, SolidPieces.breakable_of(jet.hit.get("collider")), level)
	if not distance_body or age < float(get_meta(&"measure_read", 0.0)):
		return
	set_meta(&"measure_read", age + float(cfg.read_s))
	for f: Fighter in others():
		if not eligible(f) or struck.has(f.get_instance_id()):
			continue
		for spot: Vector3 in meets_at(f, jet.from, jet.dir, length):
			var d: float = (spot - jet.from).dot(jet.dir)
			if d < 0.0 or d > length + 0.09 or not sees(jet.from, spot):
				continue
			level = at_range(d)
			if (jet.from + jet.dir * d).distance_to(spot) > float(cfg.beam_width) * level:
				continue
			var limb := brushes(f, spot, 0.54) if f is Creature else f.torso
			_impact(f, limb, spot, jet.dir, 0.77, false)
			break


func _sample_lane(origin: Vector3, finish: Vector3, prop: Breakable, k: float) -> void:
	world_contact(finish, prop, k)
	if wet and not distance_body:
		var r := maxf(1.12, origin.distance_to(finish) * 0.103)
		for i in 6:
			var a := ground(origin.lerp(finish, (i + 1) / 6.0))
			if a.is_finite() and sees(origin, a + UP * 0.32):
				pool(a, r)


func nova() -> void:
	if distance_body:
		for a: Vector3 in ring(7, float(cfg.ring_m)):
			_point(a, 1.63, 0.85, 0.08)
	else:
		_point(feet_point(), float(cfg.nova_m), 0.84, 0.11)


func imbue() -> void:
	super()
	mantle_start = age
	mantle_k = ratio(0.0) if distance_body else measure(source, source.torso)
	if wet:
		soak(source, source.torso, source.torso.global_position, true)


func _open(q: Dictionary) -> void:
	q.t = age
	q["end"] = age + float(cfg.zone_s)
	q["measure"] = float(q.get("measure", 1.0))
	q["peak"] = float(q.r)
	q["wet"] = false
	q["lit"] = false
	fields.append(q)
	_stage(q)
	_sweep(q)
	setup_site(q)
	note("landed", q.at)


func _stage(q: Dictionary) -> void:
	if distance_body:
		match spec.form:
			"wall", "raise":
				q.measure = ratio((age - q.t) + (0.0 if reverse else float(cfg.arm_s)))
			"rune", "nova":
				q.measure = ratio((age - q.t) / 0.42)
			"imbue":
				q.measure = mantle_k
		q.r = float(q.peak) * (clampf(float(q.measure) * 0.64, 0.4, 1.0) if spec.form in ["nova","rune"] else 1.0)
	q.radius = q.r


func _sweep(q: Dictionary) -> void:
	for f: Fighter in others():
		if not eligible(f, q.single) or struck.has(f.get_instance_id()) or flat_gap(f, q.at) > float(q.r):
			continue
		if spec.form == "rune" and spec.subject in ["ice", "telekinesis"] and spec.payload == "size" and not afloat(f).is_empty():
			continue
		var eye: Vector3 = q.at + UP * (0.58 if spec.form != "raise" else 0.97)
		var p := brushes(f, eye, float(q.r) + 1.1) if f is Creature else (leg(f) if spec.form in ["rune", "wall"] else f.torso)
		if not is_instance_valid(p):
			continue
		var at := p.to_global(p.to_local(eye).clamp(-p.half_ext, p.half_ext)) if f is Creature else p.global_position
		if absf(at.y - q.at.y) > (3.1 if spec.form == "raise" else 2.28) or not sees(eye, at):
			continue
		level = q.measure
		if distance_body and spec.form in ["nova","rune","wall","raise"] and not reverse and level < 1.56:
			continue
		var d: Vector3 = at - (source.torso.global_position if spec.form != "nova" else q.at)
		_impact(f, p, at, d, q.k, false)


func refresh(q: Dictionary, dt: float, read: bool) -> void:
	_stage(q)
	if read:
		_sweep(q)
	update_site(q, dt)


func measured_stride(f: Creature) -> float:
	if retired or not _check_scales or distance_body or not BodyStep.hostile(self, f) or not mobile(f):
		return 1.0
	var q: Dictionary = changes.get(f.get_instance_id(), {})
	if q.is_empty() or q.f != f or q.get("finished", false) or age >= float(q.end) or f.get_meta(BodyStep.BUSY, 0) != get_instance_id():
		return 1.0
	return _stride_limit(q)


func _stride_limit(_q: Dictionary) -> float:
	return 1.0


func measure(f: Fighter, p: VoxelPart) -> float:
	if distance_body:
		return 1.0
	var span := minf(float(cfg.step_s) * Tuning.f("combo.payload_share"), spec.duration_s if spec.form == "imbue" else 4.0)
	var q := BodyStep.begin(self, f, p, step_k(), span)
	if q.is_empty():
		return 1.0
	changes[q.id] = q
	return q.k


func _impact(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, frac: float, _frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter != f or p.missing or p.severed:
		return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f, d, at, spec.subject):
		return false
	var strength := clampf(frac * load_k(level), 0.21, 1.0)
	var cells: int = (f as Creature).visual.cell_count() if _check_scales and trial_id <= 0 and f is Creature else 0
	var h := blow(f, p, at, d, budget * float(cfg.impact) * strength, spec.subject)
	if h == null:
		return false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"measured_cast", get_instance_id())
	eats(h, float(cfg.pit_m) * clampf(sqrt(spec.power * strength), 0.68, 1.0))
	# Both the director and the duel send wet hits through SpellHits.
	# On checked orders received() alone wets the accepted limb.
	if wet and not _check_scales:
		h.wet = 0.76
	if _check_scales:
		# Ask the story director for the section that actually lost cells.
		h.set_meta(&"gauge_body",true)
		_measure_hits.watch(h, f, p, cells, self, {"level":level, "strength":strength, "d":d, "lp":p.to_local(h.point)})
	else:
		_resolve_measure(f, p, h.point, strength, d, level)
	return true


# A proxy limb can lead to another section on a creature. Keep the
# current event and that exact receiver together for the follow-through.
func _watch_section(h: HitEvent, f: Fighter, p: VoxelPart, cells: int, data: Dictionary) -> void:
	h.set_meta(&"gauge_body",true)
	data["upon_receipt"] = true
	_measure_hits.watch(h,f,p,cells,self,data)


func _accepted_section(q: Dictionary) -> VoxelPart:
	if not eligible(q.f):
		return null
	var section: VoxelPart = q.p
	if q.has("arrival"):
		var stamp: Dictionary = q.h.get_meta(&"forge_arrival",{})
		section = stamp.get("receiver")
	if not is_instance_valid(section) or section.fighter != q.f or section.missing or section.severed or section.freeze or section.stone:
		return null
	return section


func _measure_reply(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if retired or not _measure_hits.waiting.has(h):
		return
	var receipt: Dictionary = _measure_hits.waiting[h]
	var instant: bool = receipt.get("upon_receipt", false)
	if receipt.has("lp") and receipt.p == p and receipt.f == f and result.has("contact_point"):
		receipt.lp = p.to_local(result.contact_point)
	# Hand grips and wind take effect on the actual queue result. The
	# director can rebuild the event and is checked in after() as usual.
	if _measure_hits.read(h, f, p, result) and instant and not f is Creature and is_instance_valid(source):
		_finish_measures()


func _finish_measures() -> void:
	for q: Dictionary in _measure_hits.take(self):
		if not BodyStep.hostile(self, q.f):
			continue
		var receiver: VoxelPart = _accepted_section(q) if q.has("arrival") else q.p
		if receiver == null:
			continue
		var face: Vector3 = q.h.point if q.has("arrival") else receiver.to_global(q.lp)
		_resolve_measure(q.f, receiver, face, q.strength, q.d, q.level)
		if q.has("lane") and not retired and sees(q.lane.from, q.lane.at):
			_sample_lane(q.lane.from, q.lane.at, null, q.level)
		if not q.has("surface") or retired:
			continue
		# Burst siblings can travel different distances. Preserve this
		# impact's own scale and world point until its receipt arrives.
		var at: Vector3 = q.surface.at
		flare(at, q.level)
		world_contact(at, null, q.level)
		if not distance_body:
			continue
		var spot := ground(at)
		if spot.is_finite() and sees(at, spot + UP * 0.075):
			var count := marks.size()
			_point(spot, float(cfg.span_m) * float(q.level), float(q.surface.power) * 0.82)
			if marks.size() > count:
				marks.back()["measure"] = q.level


func _resolve_measure(f: Fighter, p: VoxelPart, at: Vector3, strength: float, d: Vector3, amount: float) -> void:
	var before := Knockback.body_mass(f)
	var k := amount if distance_body else measure(f, p)
	var ratio_mass := clampf(before / maxf(0.1, Knockback.body_mass(f)), 0.7, 1.0 if wet else 1.12)
	var flat := d.slide(UP).normalized()
	if flat.is_zero_approx():
		flat = flat_aim()
	var push := minf(Tuning.f("combo.max_push"), float(cfg.push_mps) * sqrt(strength) * ratio_mass)
	note("pressure", f.get_instance_id())
	note("scale_hit", k)
	if spec.form == "imbue":
		note("returned", f.get_instance_id())
	received(f, p, at, flat, k)
	pay_off_at(f, flat, push / maxf(0.1, Tuning.f("knockback.gain_hit")), Dial.pay(wet), "water" if wet else "fire", p, at)


func soak(f: Fighter, p: VoxelPart, at: Vector3, whole: bool) -> void:
	for limb: VoxelPart in f.parts:
		if not is_instance_valid(limb) or limb.missing or limb.severed or (not whole and p != limb):
			continue
		if is_instance_valid(Matter.current):
			Matter.current.wet_part(limb, 0.88)
		else:
			Matter.douse_part(limb)
	if not f is Creature:
		ClothLayer.soak(f, p, at, 0.84)
	note("soaked", p)


func received(_f: Fighter, _p: VoxelPart, _at: Vector3, _d: Vector3, _k: float) -> void: pass
func world_contact(_at: Vector3, _prop: Breakable, _k: float) -> void: pass
func setup_site(_q: Dictionary) -> void: pass
func update_site(_q: Dictionary, _dt: float) -> void: pass
func _owns_change(q: Dictionary) -> bool:
	return q.f.get_meta(BodyStep.BUSY, 0) == get_instance_id()


func on_size(_q: Dictionary, _dt: float) -> void: pass
func upkeep(_dt: float) -> void: pass
func stop_all() -> void: pass
func reverse_at(_at: Vector3, _r: float) -> void: pass
func extra() -> bool: return false


func after(dt: float) -> void:
	if _check_scales:
		_finish_measures()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and _original_body(p):
			_size(p)
	for q: Dictionary in changes.values():
		if age >= float(q.end) or not is_instance_valid(q.f) or not q.f.alive or (q.f == source and coat <= 0.0) \
				or (_check_scales and (not _owns_change(q) or (q.f != source and not BodyStep.hostile(self, q.f)))):
			shrink_back(q)
		else:
			on_size(q, dt)
	if coat > 0.0 and distance_body:
		mantle_k = ratio((age - mantle_start) / 2.0)
	while not pops.is_empty() and age - float(pops[0].born) > 0.48:
		pops.pop_front()
	upkeep(dt)


func shrink_back(q: Dictionary) -> void:
	changes.erase(q.id)
	BodyStep.finish(self, q)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or school != "size":
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and _original_body(p) and p.pos.distance_to(at) <= r + p.radius and not p.has_meta(&"measure_turn"):
			p.set_meta(&"measure_turn", float(p.get_meta(&"measure_k")) + p.age * 1.54)
			note("shrinking")
	for q: Dictionary in changes.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso) and (q.f.torso.global_position.distance_to(at) <= r + 0.73 or (is_instance_valid(q.p) and q.p.global_position.distance_to(at) <= r + 0.27)):
			shrink_back(q)
	reverse_at(at, r)


func disperse(at: Vector3, r: float) -> void:
	if retired:
		return
	if not jet.is_empty() and Geometry3D.get_closest_point_to_segment(at, jet.from, jet.to).distance_to(at) <= r:
		held = -1.0
		jet.clear()
		note("deflected")
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and _original_body(p) and at.distance_to(p.pos) <= r + p.radius:
			p.state = SolidPieces.GONE
			note("deflected")
	for q: Dictionary in marks.duplicate():
		if q.at.distance_to(at) <= r + float(q.r):
			marks.erase(q)
	for q: Dictionary in fields.duplicate():
		if q.at.distance_to(at) <= r + float(q.r):
			finish(q)
			note("cleared")
	if not trap.is_empty() and trap.at.distance_to(at) <= r + float(trap.r):
		trap.clear()
	if coat > 0.0 and is_instance_valid(source) and source.torso.global_position.distance_to(at) <= r + 0.73:
		coat = 0.0


func busy() -> bool:
	return super() or not _measure_hits.waiting.is_empty() or not changes.is_empty() or not pops.is_empty() or extra()


func retire() -> void:
	if retired:
		return
	if _check_scales and is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_measure_reply):
		court.hits.landed.disconnect(_measure_reply)
	_measure_hits.waiting.clear()
	if _check_scales:
		thrown = thrown.filter(_original_body)
	super()
	for q: Dictionary in changes.values():
		shrink_back(q)
	stop_all()


func paint(out: Array) -> void:
	Dial.paint(self, out)
	details(out)
