extends "res://scripts/duel/pairs/pair_forms.gd"
## Fire at a landing and fire from behind share the bounded wound,
## authentic attacker receipt and native cloth/skin fire pipeline.
const View := preload("res://scripts/duel/pairs/fire_gate_art.gd")
const Mouth := preload("res://scripts/duel/pairs/portal_mouth.gd")
var rear := false
var gates := []
var jet := {}
var embers := []
var _reply := {}
var _next := 0.0
var _sprayed := false
var _front_wait := {}


func _front_landed(h: HitEvent, f: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
	var id := f.get_instance_id()
	if _front_wait.get(id) == h:
		_front_wait.erase(id)
		if _front_wait.is_empty():
			court.hits.landed.disconnect(_front_landed)


func start() -> void:
	rear = spec.subject == "space"
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks":View.FIRE, "sparks":[View.MINT, View.GOLD], "light":View.JADE if spec.subject == "space" else View.GOLD, "n":14}


func eligible(f: Fighter, single := 0) -> bool:
	if retired or not home.can_hit(f) or f == source or DuelDodge.passing(f) or blocked.has(f.get_instance_id()):
		return false
	if single != 0 and f.get_instance_id() != single:
		return false
	if f is Creature:
		return not _allied_summon(f)
	return not friend(f)


func impact(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter != f or p.missing or p.severed:
		return false
	d = d.normalized() if not d.is_zero_approx() else flat_aim()
	if not rear and warded(f, d, at, "fire"):
		return false
	var amount := budget * float(cfg.hit_k) * clampf(k, 0.1, 1.0)
	if p == f.head and not f is Creature:
		amount *= 0.49
	var h := blow(f, p, at, d, amount, "fire", "burn" if rear else "blunt")
	if h == null:
		return false
	# HitQueue keeps a world-space face until it drains. Moving the body
	# sooner would apply its first impact to a point below the target.
	# Story creatures have their own queue. Backdraft never moves a body.
	if not rear and (not f is Creature or trial_id <= 0):
		if _front_wait.is_empty():
			court.hits.landed.connect(_front_landed)
		_front_wait[f.get_instance_id()] = h
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * clampf(sqrt(k * spec.power), 0.62, 1.0))
	var way := d.slide(UP).normalized()
	if way.is_zero_approx():
		way = -flat_aim() if rear else flat_aim()
	var dv := float(cfg.push_mps) * clampf(sqrt(k * spec.power), 0.71, 1.0)
	pay_off(f, way, dv / maxf(0.1, Tuning.f("knockback.gain_hit")), View.coating(rear), "fire")
	note("pressure", f.get_instance_id())
	note("direction", way)
	note("contact", p)
	if spec.form == "imbue":
		note("returned", f.get_instance_id())
	return true


# ClothLayer.ignite can also mean wet cloth absorbed the heat. Look
# for a live front on this contact, never one on a different boot.
func lit_here(s: ClothSurface, local: Vector3) -> bool:
	if s == null:
		return false
	for fr: Dictionary in s.fronts:
		if float(fr.t_left) > 0.0 and local.distance_to(fr.c) <= s.lay.fsz * 3.0 + Tuning.f("cloth.ignite_m"):
			return true
	return false


func ignite(f: Fighter, p: VoxelPart, at: Vector3, seconds: float) -> bool:
	if not eligible(f) or not is_instance_valid(p) or p.severed or p.missing or p.fighter != f:
		return false
	if is_instance_valid(court.matter) and float(court.matter.read(p).wet) >= Tuning.f("matter.douse_wet"):
		note("wet", p)
		return false
	seconds *= clampf(spec.power, 0.56, 1.0)
	if not f is Creature:
		seconds *= clampf(SpellHits.damage_scale(ev.slot, f), 0.0, 1.0)
		if seconds <= 0.01:
			return false
		var caught := ClothLayer.ignite(f, p, at, seconds / Tuning.f("cloth.burn_s"))
		if not caught and Fire.add_spot(p, "fire", seconds, at).is_empty():
			return false
		if caught:
			var cloth := ClothLayer.surface(p, false)
			if cloth == null or not lit_here(cloth, ClothLayer._snap(cloth, p.to_local(at))):
				note("wet", p)
				return false
	embers.append({"p":p, "lp":p.to_local(at), "born":age, "end":age + seconds})
	note("burned", p)
	return true


func place(_at: Vector3, _radius: float, _k: float, _single := 0, _along := Vector3.ZERO) -> void: pass
func advance(_dt: float, _read: bool) -> void: pass
func active() -> bool: return false
func close_gate(_g: Dictionary, _where: Vector3) -> void: pass


func wall() -> void:
	for a: Vector3 in row(int(cfg.posts), float(cfg.half_m)):
		if sees(ev.tip, a + UP * 0.5):
			place(a, float(cfg.wall_m), 0.85)
	var walls := []
	for c: Variant in home.casts:
		if is_instance_valid(c) and not c.retired and c.source == source and c.spec.form == "wall" and c.has_method("close_gate"):
			walls.append(c)
	while walls.size() > Tuning.i("duel.max_walls"):
		walls.pop_front().retire()


func nova() -> void:
	for a: Vector3 in ring(int(cfg.ring_n), float(cfg.ring_m)):
		if sees(feet_point() + UP * 0.7, a + UP * 0.54):
			place(a, float(cfg.nova_m), 0.8, 0, (feet_point() - a).slide(UP).normalized())


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip, at + UP * 0.44):
		place(at, float(cfg.raise_m), 0.93)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip, at + UP * 0.18):
		set_trap(at, maxf(spec.radius_m, float(cfg.rune_m)))
		cue("rune_carve", at)


func _stepper() -> void:
	if age < float(trap.arm):
		return
	for f: Fighter in others():
		if not eligible(f) or f.in_air() or flat_gap(f, trap.at) > float(trap.r) or not sees(trap.at + UP * 0.18, f.torso.global_position):
			continue
		if trap.get("foot", 0) != f.get_instance_id():
			trap["foot"] = f.get_instance_id()
			return
		place(trap.at, float(trap.r), 0.89, f.get_instance_id())
		trap.clear()
		note("sprung", f)
		return
	trap.erase("foot")


func imbue() -> void:
	set_coat(_hit)
	cue("palm_runes_seal", ev.tip)


func _hit(h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0 or h.kind == "burn" or h.momentum() <= 0.0:
		return
	coat = 0.0
	_reply = coat_hit(h, p.global_position if is_instance_valid(p) else source.torso.global_position)
	note("shed", p)


func _answer() -> void:
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_reply = coat_grab(source.grabbed_by, source.torso.global_position)
		coat = 0.0
		note("shed")
	if _reply.is_empty():
		return
	for f: Fighter in others():
		if not eligible(f) or not coat_from(f, _reply):
			continue
		var part := brushes(f, _reply.at, float(cfg.coat_m))
		if part != null and sees(_reply.at, part.global_position):
			var foot := ground(f.torso.global_position)
			if foot.is_finite():
				place(foot, float(cfg.retort_m), 0.78, f.get_instance_id(), (f.torso.global_position - source.torso.global_position).slide(UP).normalized())
		break
	_reply.clear()


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or _sprayed:
		return
	var at := ground(jet.to - jet.dir * 0.1 if not jet.hit.is_empty() else ev.lock_point)
	if not at.is_finite() or not sees(ev.tip, at + UP * 0.51):
		return
	_sprayed = true
	if not rear and is_instance_valid(jet.hit.get("fighter")) and eligible(jet.hit.fighter) and warded(jet.hit.fighter, jet.dir, jet.to, "fire"):
		jet.clear()
		return
	place(at, float(cfg.bolt_m), 0.83)


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not home.live():
		retire()
		return
	if not trap.is_empty():
		_stepper()
	if coat > 0.0 or not _reply.is_empty():
		_answer()
	if held >= 0.0:
		_lane(dt)
	else:
		jet.clear()
	embers = embers.filter(func(e): return is_instance_valid(e.p) and not e.p.missing and not e.p.severed and age < float(e.end))
	var read := age >= _next
	if read:
		_next = age + float(cfg.read_s)
	advance(dt, read)


func arcane(at: Vector3, r: float) -> void:
	if retired:
		return
	if not trap.is_empty() and trap.at.distance_to(at) < float(trap.r) + r:
		trap.clear()
		note("closed", at)
	for g: Dictionary in gates.duplicate():
		if at.distance_to(g.exit) <= r + float(g.r) or (not rear and at.distance_to(g.at) <= r + float(g.r)):
			close_gate(g, at)


func water(at: Vector3, r: float) -> void:
	if retired:
		return
	for e: Dictionary in embers.duplicate():
		if is_instance_valid(e.p) and at.distance_to(e.p.to_global(e.lp)) <= r + 0.19:
			Matter.douse_part(e.p)
			embers.erase(e)
			note("doused", e.p)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for g: Dictionary in gates:
		if near_flat(g.at, at, float(g.span)):
			return g.at
	return Vector3.INF


func busy() -> bool:
	return not gates.is_empty() or not embers.is_empty() or not _reply.is_empty() or active()


func retire() -> void:
	if retired:
		return
	super()
	held = -1.0
	coat = 0.0
	trap.clear()
	jet.clear()
	_reply.clear()
	gates.clear()
	embers.clear()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func _exit_tree() -> void:
	if not retired:
		retire()
	super()


func paint(out: Array) -> void:
	View.paint(self, out)


func glows() -> Array:
	var lights := []
	for g: Dictionary in gates:
		lights.append({"at":g.exit, "c":View.MINT if age < float(g.due) else View.GOLD, "e":1.27, "r":1.91})
		if lights.size() == 2:
			break
	return lights
