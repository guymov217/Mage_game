extends "res://scripts/duel/pairs/hot_blood.gd"
## The common route stops at a real paid body contact. The two orders
## share neither a damage clock nor an ignition state.
const Art := preload("res://scripts/duel/pairs/force_glass_art.gd")
var pressed := false
var broken := false
var waits := []
var contacts := {}
var pending_until := 0.0
var impacts := []


func start() -> void:
	pressed = spec.subject == "arcane"
	court.hits.landed.connect(_landed)
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.IVORY if pressed else Art.FIRE, "sparks": [Art.WHITE, Art.AMBER],
		"light": Art.WHITE if pressed else Art.HOT, "n": 14}


func bolt() -> void:
	fly(spec.subject, _land, Art.press if pressed else Art.lantern)
	if pressed and not thrown.is_empty():
		thrown[0].mass_kg = float(Grammar.element("arcane").mass)
	cue("orb_seat", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if broken or retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if p.has_meta(&"extinguished"):
		return
	if hit.get("fighter") != null:
		receive(hit.fighter, hit.part, hit.at, hit.dir)
	else:
		var at: Vector3 = hit.at + hit.normal * 0.036
		_stamp(at, hit.dir)
		if is_instance_valid(home.scar):
			home.scar.mark(at, float(cfg.pit_m) * 4.4, "char")
		note("stone", at)


func burst() -> void:
	sweep(float(cfg.burst_m), true)
	cue("prism_split", ev.tip)


func _nearest(f: Fighter, a: Vector3, arm: bool) -> VoxelPart:
	var best: VoxelPart
	var d := INF
	for p: VoxelPart in f.parts:
		if not live_part(p) or (arm and not String(p.part_name).begins_with("fore")):
			continue
		var lp := p.to_local(a).clamp(-p.half_ext, p.half_ext)
		var gap := p.to_global(lp).distance_squared_to(a)
		if gap < d and sees(a, p.global_position):
			best = p
			d = gap
	return best


func nova() -> void:
	var a := feet_point() + UP * 0.55
	for q: Array in near(a, float(cfg.nova_m)):
		var p := _nearest(q[0], a, false)
		if p != null:
			receive(q[0], p, p.global_position, a.direction_to(p.global_position))
	flashes.append({"at": a, "r": float(cfg.nova_m), "dir": flat_aim(), "cone": false, "born":age})
	cue("prism_split", a)


func imbue() -> void:
	lasting = true
	set_coat(worn)
	cue("palm_runes_seal", ev.tip)


static func live_part(p: VoxelPart) -> bool:
	return is_instance_valid(p) and not p.severed and not p.missing and p.alive_count > 0


func plate(f: Fighter, p: VoxelPart, at: Vector3) -> Array:
	if not p.has_meta(&"armor"):
		return []
	for row_: Array in f._armor_near(p, p.to_local(at), float(cfg.get("plate_m", 0.113)) * f.S):
		var ad: Dictionary = row_[0]
		if ClashSound.is_metal(ad.mat) and not Fighter._cosmetic(ad.id):
			return row_
	return []


func _stamp(at: Vector3, d: Vector3) -> void:
	impacts.append({"at": at, "dir": d if not d.is_zero_approx() else flat_aim(), "born":age})
	splash(at, -d, 11, 1.95, 0.059, Art.IVORY if pressed else Art.FIRE, 0.48)


func receive(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3) -> void:
	if broken or not eligible(f) or not live_part(p) or Suture.friendly(self, f):
		return
	if pressed and spec.form == "wall" and not f is Creature:
		var fore := _nearest(f, at - flat_aim() * 0.59, true)
		if fore != null:
			p = fore
			at = p.global_position
	if struck.has(f.get_instance_id()):
		if spec.form == "beam" and not DuelWard.covers(f, d):
			trace(f, p, at, d)
		return
	var way := d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f, way, at, spec.subject):
		return
	var ad := plate(f, p, _comes_in(p, at, way))
	# The white casing steadies Fire. Its payload coefficient belongs
	# in the heat, not in the shove.
	var film := 1.0 if pressed else Tuning.f("spell.arcane_payload_power")
	var wet := Wet.wet(self, f)
	var share_j := budget * float(cfg.hit_k) / film
	# A creature has one physical carve through the director instead of
	# a second skin stamp. Water halves only the hot share of that carve.
	# Do not add HitEvent.heat here, which would ignite an ordinary fire.
	if f is Creature and pressed and wet:
		share_j *= 1.0 - 0.5 * clampf(Tuning.f("combo.payload_share"), 0.0, 1.0)
	var h := blow(f, p, at, way, share_j, spec.subject)
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	eats(h, float(cfg.pit_m))
	var flat := way.slide(UP).normalized()
	var push := float(cfg.push_mps) * clampf(spec.power / film, 0.7, 1.2) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, flat if not flat.is_zero_approx() else flat_aim(), push, Art.mark(pressed), spec.subject)
	h.set_meta(&"force_stamp", get_instance_id())
	pending_until = age + 0.25
	var q := {"p":p, "f":f, "at":h.point, "lp":p.to_local(h.point), "dir":h.velocity.normalized(),
		"plate":ad, "wet":wet, "first":true}
	if f is Creature:
		q.before = (f as Creature).lost_fraction()
		q.end = age + 0.42
		waits.append(q)
	else:
		contacts[f.get_instance_id()] = q
	_stamp(h.point, q.dir)
	note("contact", p)


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if retired or broken or not is_instance_valid(f) or h.get_meta(&"force_stamp", 0) != get_instance_id():
		return
	var id := f.get_instance_id()
	if not contacts.has(id):
		return
	var q: Dictionary = contacts[id]
	contacts.erase(id)
	if res.is_empty() or res.get("blocked", false) or res.get("clot", false) or res.get("cocoon", false):
		return
	if p == q.p and live_part(p) and home.can_hit(f):
		q.at = p.to_global(q.lp)
		resolve(q)


func resolve(_q: Dictionary) -> void:
	pass


func trace(_f: Fighter, _p: VoxelPart, _at: Vector3, _d: Vector3) -> void:
	pass


func dispel_field(at: Vector3, r: float) -> void:
	wet_field(at, r)
	if not jet.is_empty():
		var near_ := Geometry3D.get_closest_point_to_segment(at, jet.from, jet.to)
		if at.distance_to(near_) < r:
			held = -1.0
			jet = {}
			if ev.held_fn.is_valid():
				var pen := ev.held_fn.get_object() as Caster
				if pen != null and pen.beam_state().get("ev") == ev:
					pen.beam_state().clear()
			note("cut_stream")


func work(dt: float) -> void:
	super(dt)
	impacts = impacts.filter(func(q): return age - float(q.born) < 0.39)
	if retired or broken:
		return
	for q: Dictionary in waits.duplicate():
		if not is_instance_valid(q.f) or not q.f.alive or not live_part(q.p) or age >= float(q.end):
			waits.erase(q)
		elif q.f.last_spell_id == trial_id and q.f.lost_fraction() > float(q.before):
			waits.erase(q)
			if not q.f.reactor().guarded() and not q.f.boss:
				resolve(q)


func busy() -> bool:
	return super() or not impacts.is_empty() or not waits.is_empty() or age < pending_until


func retire() -> void:
	super()
	contacts.clear()
	waits.clear()
	broken = true
