extends "res://scripts/duel/pairs/hot_blood.gd"
## Clamp one leaking site, never the body. The affected part remains
## readable and healable. Releasing a hand cannot restore an old injury.
const Art := preload("res://scripts/duel/pairs/blood_bank_art.gd")
const FINGER := &"blood_finger"
const WALK := &"wrung_wound"
var holds := {}
var gripped := {}
var palms := []
var waiting := []
var pressure := 0.0
var starved := false


func start() -> void:
	court.hits.landed.connect(_landed)
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.RED, "sparks": [Art.PINK, Art.LILAC], "light": Art.PINK, "n": 12}


func bolt() -> void:
	fly("blood", _land, Art.dart)
	if not thrown.is_empty():
		var p: SolidPieces.Piece = thrown[0]
		p.kind = "cut"
		p.mass_kg = float(Grammar.element("blood").mass)
	cue("rain_blown", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if starved or retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if hit.get("fighter") != null:
		receive(hit.fighter, hit.part, hit.at, hit.dir)
	splash(hit.at, UP - hit.dir, 14, 2.27, 0.058, Art.RED, 0.38, 0.93)


func _circle(cone: bool) -> void:
	var a := source.torso.global_position
	var r := float(cfg.burst_m if cone else cfg.nova_m)
	var limit := 3
	for item: Array in near(a, r):
		var f: Fighter = item[0]
		var part: VoxelPart = item[2]
		var d := a.direction_to(part.global_position)
		if cone and (limit <= 0 or d.dot(flat_aim()) < cos(deg_to_rad(float(cfg.spread_deg)))):
			continue
		receive(f, part, part.global_position, d)
		limit -= 1
	flashes.append({"at": a, "dir": flat_aim(), "r": r, "cone": cone, "born": age})
	cue("hand_close", a)


func burst() -> void:
	_circle(true)


func nova() -> void:
	_circle(false)


func imbue() -> void:
	lasting = true
	set_coat(_protect)
	_treat(source)
	cue("hand_open", ev.tip)


func _protect(_h: HitEvent, p: VoxelPart) -> void:
	if retired or starved or not is_instance_valid(source):
		return
	note("shed", p)
	_treat(source)
	splash(source.torso.global_position, UP, 9, 1.82, 0.052, Art.RED, 0.47)


func _free_skin(p: VoxelPart) -> bool:
	return is_instance_valid(p) and not p.missing and not p.severed and not p.has_meta(FINGER) \
		and not p.has_meta(&"chilblain_hold") and not SpellHits.cauterized(p)


func _leaks(p: VoxelPart) -> bool:
	return _free_skin(p) and (p.bleed + p.artery) > 0.0


func _worst(f: Fighter) -> VoxelPart:
	for p: VoxelPart in Suture.wounds(f):
		if _leaks(p):
			return p
	return null


func _treat(f: Fighter) -> void:
	if not Suture.friendly(self, f) or gripped.has(f.get_instance_id()):
		return
	var p := _worst(f)
	if p != null:
		_clamp(f, p, p.global_position, true)


func receive(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3) -> void:
	if starved or not is_instance_valid(f):
		return
	if Suture.friendly(self, f):
		_treat(f)
		return
	var h := point(f, p, at, d, Art.mark(true))
	if h == null:
		return
	h.set_meta(&"wrung_by", get_instance_id())
	SpellHits.set_edge(h, h.velocity.normalized().cross(UP).normalized() * 0.13)
	eats(h, float(cfg.pit_m))
	pressure = age + 0.22
	note("pierced", p)
	palms.append({"at": h.point, "dir": h.velocity.normalized(), "born": age})
	if f is Creature and not (f as Creature).boss and not (f as Creature).reactor().guarded():
		waiting.append({"f": f, "p": p, "at": h.point, "before": (f as Creature).lost_fraction(), "end": age + 0.36})


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if retired or starved or f is Creature or not is_instance_valid(p):
		return
	if h.get_meta(&"wrung_by", 0) != get_instance_id():
		if holds.has(p.get_instance_id()):
			var q: Dictionary = holds[p.get_instance_id()]
			if h.point.distance_to(p.to_global(q.local)) <= float(cfg.grip_m) and not res.is_empty() and not res.get("blocked", false):
				_release(q, "swatted")
		return
	if res.is_empty() or res.get("blocked", false) or res.get("clot", false) or res.get("cocoon", false):
		return
	# Resolve after armour. A clean deflection cannot invent a wound.
	var cut := _worst(f) if spec.form == "nova" else p
	if _leaks(cut):
		_clamp(f, cut, h.point if cut == p else cut.global_position, false)
	else:
		note("clean", f)


func _clamp(f: Fighter, p: VoxelPart, at: Vector3, helping: bool) -> void:
	if not _free_skin(p) or gripped.has(f.get_instance_id()) or (not helping and not eligible(f)):
		return
	var span := Tuning.f("combo.blood_tk.hold_s")
	if helping:
		if spec.form == "imbue":
			span = minf(spec.duration_s - age, span * 1.75)
	else:
		span *= clampf(float(home.room.dazes(f)), 0.0, 1.0)
		if span <= 0.01 or Knockback.guarded(f) or not RuneTrap.claim_control(f, span):
			note("immune")
			return
	var k := clampf(Tuning.f("combo.payload_share") * spec.power / Tuning.f("blood.power"), 0.18, 0.78)
	var lp := p.to_local(at).clamp(-p.half_ext, p.half_ext)
	if not p.runs.is_empty():
		lp = p.runs.back().lp
	var q := {"p": p, "id": p.get_instance_id(), "f": f, "local": lp, "born": age, "end": age + span, "help": helping,
		"spurt": Tuning.f("combo.blood_tk.wring") * k, "power": k, "walking": false,
		"order": int(p.get_meta(&"life_cut_order", 0)),
		"factor": 1.0 - (1.0 - float(cfg.slow_k)) * minf(1.0, k / Tuning.f("combo.payload_share"))}
	holds[q.id] = q
	gripped[f.get_instance_id()] = true
	p.set_meta(FINGER, self)
	if helping:
		for drip: Dictionary in p.drips:
			if is_instance_valid(drip.node):
				drip.node.emitting = false
				drip.em = false
		for pulse: Dictionary in p.spurts:
			if is_instance_valid(pulse.node):
				pulse.node.emitting = false
				pulse.on = false
	else:
		splash(p.to_global(lp), UP, 17, 2.2, 0.065, Art.RED, 0.44, 0.97)
		_slow(q)
	note("tourniquet" if helping else "wrung", p)
	cue("hand_close", p.global_position)


func _slow(q: Dictionary) -> void:
	var f: Fighter = q.f
	if f is Creature:
		if not q.walking and not f.has_meta(WALK):
			f.set_meta(WALK, q.factor)
			q.walking = true
	elif f.slow_timer <= 0.0 or (q.walking and is_equal_approx(f.slow_factor, float(q.factor)) and f.slow_timer <= 0.063):
		f.slow(0.054, float(q.factor))
		q.walking = true


func _same_clamp(q: Dictionary) -> bool:
	if not is_instance_valid(q.p) or not q.p.has_meta(FINGER) or not is_same(q.p.get_meta(FINGER), self):
		return false
	# A creature is measured by section loss, not a wizard's wound order.
	return q.f is Creature or int(q.p.get_meta(&"life_cut_order", 0)) == int(q.order)


func vein_flow(p: VoxelPart, pb: float, pa: float, dt: float) -> float:
	var q: Dictionary = holds.get(p.get_instance_id(), {})
	if q.is_empty() or retired or starved or age >= float(q.end) or pb + pa <= 0.0 or not _same_clamp(q):
		return 0.0
	if q.help:
		# The natural wound stays in place. Healing this limb while the
		# hand is closed remains permanent on release.
		return -1.0
	var surge := minf(float(q.spurt), dt * 5.2)
	q.spurt = maxf(0.0, float(q.spurt) - surge)
	return surge / maxf(0.0001, dt) + minf(2.0, pb + pa) * float(q.power) * float(cfg.pressure_k)


func _release(q: Dictionary, why: String) -> void:
	holds.erase(q.id)
	if is_instance_valid(q.p) and q.p.has_meta(FINGER) and q.p.get_meta(FINGER) == self:
		q.p.remove_meta(FINGER)
	if is_instance_valid(q.f) and q.walking:
		var f: Fighter = q.f
		if f is Creature:
			if f.has_meta(WALK) and is_equal_approx(float(f.get_meta(WALK)), float(q.factor)):
				f.remove_meta(WALK)
		elif is_equal_approx(f.slow_factor, float(q.factor)) and f.slow_timer <= 0.063:
			f.slow_timer = 0.0
	if why != "":
		note(why)


func _clear(why: String) -> void:
	for q: Dictionary in holds.values():
		_release(q, why)
	waiting.clear()


func arcane(at: Vector3, r: float) -> void:
	for q: Dictionary in holds.values():
		if is_instance_valid(q.p) and at.distance_to(q.p.to_global(q.local)) <= r + float(cfg.grip_m):
			_release(q, "dispelled")
	line = line.filter(func(q): return not near_flat(q.at, at, r))
	if not trap.is_empty() and near_flat(trap.at, at, r):
		trap = {}


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or starved:
		return
	if school == "life":
		close_price(at, r, "sealed")
		if told.has("sealed"):
			_starve()
		return
	if school == "arcane":
		return
	for q: Dictionary in holds.values():
		if is_instance_valid(q.p) and at.distance_to(q.p.to_global(q.local)) <= float(cfg.grip_m):
			_release(q, "swatted")


func _starve() -> void:
	starved = true
	if spec.form == "beam" and ev.held_fn.is_valid():
		var pen := ev.held_fn.get_object() as Caster
		if pen != null and pen.beam_state().get("ev") == ev:
			pen.beam_state().clear()
	held = -1.0
	jet = {}
	line.clear()
	trap = {}
	coat = 0.0
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
	_clear("starved")
	note("starved")


func work(dt: float) -> void:
	if not starved and not retired:
		if ev.open_cut > 0.0:
			ev.sync_cut(casting_arm())
			if ev.open_cut <= 0.0:
				_starve()
		if spec.form == "bolt":
			help_in_flight(_land)
	super(dt)
	palms = palms.filter(func(q): return age - float(q.born) < 0.47)
	if retired or starved:
		return
	for q: Dictionary in waiting.duplicate():
		if not is_instance_valid(q.f) or not q.f.alive or age >= float(q.end):
			waiting.erase(q)
		elif q.f.last_spell_id == trial_id and q.f.lost_fraction() > float(q.before):
			waiting.erase(q)
			if not q.f.reactor().guarded():
				_clamp(q.f, q.p, q.at, false)
	for q: Dictionary in holds.values():
		if not is_instance_valid(q.p) or q.p.missing or q.p.severed or not is_instance_valid(q.f) or not q.f.alive \
				or not _same_clamp(q) or age >= float(q.end) or (spec.form == "beam" and (held < 0.0 or jet.is_empty() or jet.hit.get("fighter") != q.f)) or q.p.has_meta(&"chilblain_hold") \
				or (not q.f is Creature and (q.p.bleed + q.p.artery <= 0.0 or SpellHits.cauterized(q.p))):
			_release(q, "opened")
		elif not q.help:
			_slow(q)


func retire() -> void:
	_clear("")
	super()


func busy() -> bool:
	return super() or not holds.is_empty() or not palms.is_empty() or not waiting.is_empty() or age < pressure


func _exit_tree() -> void:
	_clear("")
	super()


func paint(out: Array) -> void:
	Art.wring(self, out)


func glows() -> Array:
	var out := []
	for q: Dictionary in holds.values().slice(0, 2):
		if is_instance_valid(q.p):
			out.append({"at": q.p.global_position, "c": Art.MINT if q.help else Art.LILAC, "e": 0.49, "r": 1.18})
	return out
