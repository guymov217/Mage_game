extends "res://scripts/duel/pairs/hot_blood.gd"
## Draw from the old cuts only. Never mint blood from the hit, a
## prediction, a picture of a pool, a projectile, or a named enemy.
const Ledger := preload("res://scripts/duel/pairs/blood_ledger.gd")
const Sweep := preload("res://scripts/duel/pairs/ground_arc.gd")
const Art := preload("res://scripts/duel/pairs/blood_bank_art.gd")
const FINGER := &"blood_finger"
var ledger: Node
var links := {}
var trails := []
var palms := []
var stains := []
var stored := 0.0
var expires := -1.0
var closed := false
var bowl := Vector3.INF
var solid: SolidPieces
var next_dip := 0.0


func start() -> void:
	lasting = true
	ledger = Ledger.ensure(home)
	ledger.register(self)
	solid = court.solid
	solid.blade_walls.append(self)
	var pen: Caster = home.room.hand(ev.slot)
	if is_instance_valid(pen):
		pen.cast.connect(_hurl)
	super()


func release_look() -> Dictionary:
	return {"chunks":Art.RED, "sparks":[Art.LILAC, Art.PINK], "light":Art.LILAC, "n":13}


func centre() -> Vector3:
	if bowl.is_finite():
		return bowl
	if not is_instance_valid(source) or not source.alive or not is_instance_valid(source.torso):
		return Vector3.INF
	if spec.form == "imbue":
		return source.torso.global_position + Vector3.RIGHT.rotated(UP, age * 3.4) * 0.52 + UP * 0.31
	return ev.caster.tip() + UP * 0.33 if is_instance_valid(ev.caster) else Vector3.INF


func can_spend(f: Fighter) -> bool:
	if closed or stored <= 0.0 or age >= expires or not is_instance_valid(f) or not is_instance_valid(f.torso):
		return false
	if f == source and not bowl.is_finite():
		return true
	return bowl.is_finite() and friend(f) and f.torso.global_position.distance_to(bowl) <= float(cfg.bowl_m) \
		and sees(f.torso.global_position, bowl)


func deposit(drop: float) -> float:
	if closed or drop <= 0.0 or retired or (expires >= 0.0 and age >= expires):
		return 0.0
	var take := maxf(0.0, minf(drop, Tuning.f("combo.tk_blood.store_max") - stored))
	if take > 0.0:
		if stored <= 0.0:
			expires = age + Tuning.f("combo.tk_blood.store_s")
			note("filled")
		stored += take
	return take


func spend(due: float) -> float:
	var take := minf(stored, due)
	if take > 0.0:
		note("paid", take)
		cue("orb_seat", centre())
		_finish()
	return take


func _finish() -> void:
	closed = true
	stored = 0.0
	held = -1.0
	jet = {}
	line.clear()
	trap = {}
	coat = 0.0
	counters.clear()
	for q: Dictionary in links.values():
		_let_go(q)


func spill_reserve(why: String) -> void:
	if closed:
		return
	var at := centre()
	if at.is_finite():
		splash(at, Vector3.DOWN, 16, 2.63, 0.072, Art.RED, 0.31, 0.91)
		cue("hand_open", at)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
	note(why)
	_finish()


func crossing(_from: Vector3, _motion: Vector3, _kind: String, _reach := 0.0) -> Dictionary:
	return {}


func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if closed or retired or stored <= 0.0 or p.ward_hit or p.caster == source or p.state != SolidPieces.FLY:
		return {}
	var target := centre()
	if target.is_finite():
		var u := Sweep.entry(p.pos, p.pos + motion, target, float(cfg.ball_m) + p.radius)
		if is_finite(u) and sees(p.pos.lerp(p.pos + motion, u), target):
			return {"curtain": self, "fraction": u}
	return {}


func intercept(_p: SolidPieces.Piece, _contact: Dictionary) -> bool:
	spill_reserve("burst_ball")
	return false  # this is a fragile target and cannot replace Ward


func trail(at: Vector3) -> void:
	trails.append({"at": at, "born": age})


func _hurl(next_cast: CastEvent) -> void:
	# A second aimed hand Bolt releases the optional dye. No action
	# is bound to a mouse button and the new spell still fires normally.
	if closed or retired or stored <= 0.0 or bowl.is_finite() or next_cast == ev or next_cast.caster != ev.caster:
		return
	if next_cast.spec == null or next_cast.spec.subject != "telekinesis" or next_cast.spec.payload == "blood" \
			or next_cast.spec.form != "bolt" or next_cast.spec.backfire or not home.room.spent(next_cast):
		return
	var dart := throw_body("blood", 0.1, _dye_hit, Art.drop, next_cast.tip, next_cast.aim_dir, float(cfg.bank_shot_mps))
	if dart == null:
		return
	dart.hits = dart.bounces + 1
	dart.can_sever = false
	dart.g = 0.0
	note("hurled", stored)
	_finish()


func _dye_hit(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		return
	if hit.get("fighter") != null:
		var f: Fighter = hit.fighter
		if home.can_hit(f) and not Suture.friendly(self, f) and not DuelDodge.passing(f) and not DuelWard.covers(f, hit.dir):
			_stain(f, hit.part, hit.at)
	splash(hit.at, UP, 17, 2.16, 0.074, Art.RED, 0.32, 0.97)


func _stain(f: Fighter, p: VoxelPart, at: Vector3) -> void:
	stains.append({"f": f, "p": p, "at": p.to_local(at).clamp(-p.half_ext, p.half_ext), "end": age + float(cfg.mark_s)})
	if is_instance_valid(Matter.current):
		Matter.current.wet_part(p, 0.24)
	note("red_mark", f)


func bolt() -> void:
	fly("telekinesis", _land, Art.hand)
	if not thrown.is_empty():
		thrown[0].set_meta(&"mark_motion", "levitation")
	cue("hand_out", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or closed or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if hit.get("fighter") != null:
		receive(hit.fighter, hit.part, hit.at, hit.dir)
	else:
		ledger.scoop(self, hit.at, float(cfg.catch_m))
		_palm(hit.at, hit.dir)


func _palm(at: Vector3, d: Vector3) -> void:
	palms.append({"at":at, "dir":d if not d.is_zero_approx() else flat_aim(), "born":age})
	cue("hand_close", at)


func _reach(three: bool) -> void:
	var a := source.torso.global_position
	var r := float(cfg.burst_m) if three else float(cfg.nova_m)
	var candidates := near(a, r)
	candidates.sort_custom(func(x, y): return x[1] < y[1])
	var n := 0
	for item: Array in candidates:
		var p: VoxelPart = item[2]
		var d := a.direction_to(p.global_position)
		if not supports(item[0]) or (three and flat_aim().dot(d) < 0.22):
			continue
		receive(item[0], p, p.global_position, d)
		n += 1
		if three and n >= 3:
			break
	if three:
		for j in range(n, 3):
			var d := flat_aim().rotated(UP, [0.0, -0.49, 0.49][j])
			var at := ground(a + d * 2.4)
			if at.is_finite() and sees(a, at + UP * 0.17):
				ledger.scoop(self, at, float(cfg.catch_m))
				_palm(at + UP * 0.27, d)
	else:
		ledger.scoop(self, feet_point(), r)
		for j in 6:
			var d := Vector3.RIGHT.rotated(UP, j * TAU / 6)
			_palm(feet_point() + d * 1.72 + UP * 0.19, -d)


func nova() -> void:
	_reach(false)


func burst() -> void:
	_reach(true)


func raise() -> void:
	super()
	if not line.is_empty():
		bowl = line[0].at + UP * 1.25


func imbue() -> void:
	set_coat(worn)
	ledger.scoop(self, feet_point(), float(cfg.reply_m))
	cue("hand_out", ev.tip)


func receive(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3) -> void:
	if closed or not supports(f) or not is_instance_valid(p) or p.missing or p.severed:
		return
	var way := d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f, way, at, spec.subject):
		return
	var old := Suture.wounds(f, at)
	var h := blow(f, p, at, way, maxf(Tuning.f("combo.min_body_impact"), budget * float(cfg.hit_k)), "telekinesis")
	if h == null:
		return
	h.set_meta(&"mark_motion", "levitation")
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	eats(h, float(cfg.pit_m))
	var flat := way.slide(UP).normalized()
	var push := float(cfg.push_mps) * clampf(spec.power, 0.71, 1.13) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, flat if not flat.is_zero_approx() else flat_aim(), push, Art.mark(false), "levitation")
	_palm(h.point, way)
	if spec.form == "imbue" and stored > 0.0:
		_stain(f, p, h.point)
		splash(h.point, -way, 16, 2.4, 0.08, Art.RED, 0.29)
		_finish()
		return
	if f is Creature and ((f as Creature).boss or (f as Creature).reactor().guarded()):
		return
	ledger.scoop(self, f.torso.global_position, Tuning.f("telekinesis.reach"))
	for limb: VoxelPart in old:
		if limb.bleed + limb.artery <= 0.0 or limb.has_meta(FINGER) or limb.has_meta(&"chilblain_hold") or SpellHits.cauterized(limb):
			continue
		var id := limb.get_instance_id()
		links[id] = {"f": f, "p": limb, "id": id, "end": age + Tuning.f("combo.tk_blood.draw_s"),
			"cap": limb.bleed + limb.artery, "order": int(limb.get_meta(&"life_cut_order", 0))}
		limb.set_meta(FINGER, self)
	if not links.is_empty():
		note("draws", links.size())


func _let_go(q: Dictionary) -> void:
	links.erase(q.id)
	if is_instance_valid(q.p) and q.p.has_meta(FINGER) and q.p.get_meta(FINGER) == self:
		q.p.remove_meta(FINGER)


func _open(q: Dictionary) -> bool:
	if not is_instance_valid(q.f) or not q.f.alive or not home.can_hit(q.f) or age >= float(q.end):
		return false
	if not is_instance_valid(q.p) or q.p.severed or q.p.missing or q.p.bleed + q.p.artery <= 0.0 or SpellHits.cauterized(q.p):
		return false
	# A closed wound and a new cut may share a limb and a physics tick.
	# A later cut can never pay an older draw or receive its healing.
	if int(q.p.get_meta(&"life_cut_order", 0)) != int(q.order) or not q.p.has_meta(FINGER) or not is_same(q.p.get_meta(FINGER), self):
		return false
	return not q.p.has_meta(&"chilblain_hold") and stored < Tuning.f("combo.tk_blood.store_max") \
		and (spec.form != "beam" or (held >= 0.0 and not jet.is_empty() and jet.hit.get("fighter") == q.f))


func vein_flow(p: VoxelPart, pb: float, pa: float, dt: float) -> float:
	var q: Dictionary = links.get(p.get_instance_id(), {})
	if q.is_empty() or closed or retired or not _open(q):
		return 0.0
	# An injury received during the draw never increases its allowance.
	var base := minf(float(q.cap), pb + pa)
	var scale := clampf(spec.power * Tuning.f("combo.payload_share"), 0.0, 1.0)
	var gain := maxf(0.0, minf(Tuning.f("blades.wound_bleed_cap") - (pb + pa),
		base * (Tuning.f("blades.serrated_bleed_mult") - 1.0) * scale))
	var f: Fighter = q.f
	ledger.claim(self, f, f.blood_lost(base + gain, dt))
	return gain


func arcane(at: Vector3, r: float) -> void:
	if closed:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius:
			spill_reserve("deflected")
			return
	if at.distance_to(centre()) <= r + float(cfg.ball_m):
		spill_reserve("deflected")
		return
	for q: Dictionary in links.values():
		if is_instance_valid(q.p) and at.distance_to(q.p.global_position) <= r + 0.23:
			spill_reserve("deflected")
			return
	line = line.filter(func(q): return not near_flat(q.at, at, r))
	if not trap.is_empty() and near_flat(trap.at, at, r):
		trap = {}


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "life":
		for q: Dictionary in links.values():
			if _open(q) and q.p.global_position.distance_to(at) <= r + 0.18 and sees(at, q.p.global_position):
				Suture.close(q.p)
				_let_go(q)
				note("stitched")
	elif school != "arcane" and not closed and stored > 0.0 and at.distance_to(centre()) <= r * 0.49 + float(cfg.ball_m):
		spill_reserve("burst_ball")


func work(dt: float) -> void:
	super(dt)
	trails = trails.filter(func(q): return age - float(q.born) < 0.45)
	palms = palms.filter(func(q): return age - float(q.born) < 0.47)
	stains = stains.filter(func(q): return age < float(q.end) and is_instance_valid(q.p) and is_instance_valid(q.f) and q.f.alive)
	if closed or retired:
		return
	if not is_instance_valid(source) or not source.alive or (stored > 0.0 and age >= expires):
		spill_reserve("expired")
		return
	if bowl.is_finite() and not line.is_empty() and age >= next_dip and age >= float(cfg.arm_s):
		next_dip = age + 0.23
		ledger.scoop(self, bowl, Tuning.f("telekinesis.reach"))
	for q: Dictionary in links.values():
		if not _open(q) or not centre().is_finite() or not sees(q.p.global_position, centre()):
			_let_go(q)


func busy() -> bool:
	return super() or stored > 0.0 or not links.is_empty() or not palms.is_empty() or not trails.is_empty() or not stains.is_empty()


func retire() -> void:
	_finish()
	super()


func _exit_tree() -> void:
	for q: Dictionary in links.values():
		_let_go(q)
	if is_instance_valid(solid):
		solid.blade_walls.erase(self)
	super()


func paint(out: Array) -> void:
	Art.bank(self, out)


func glows() -> Array:
	var at := centre()
	return [{"at": at, "c": Art.PINK, "e": 0.48, "r": 1.24}] if at.is_finite() and stored > 0.0 else []
