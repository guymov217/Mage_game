extends "res://scripts/duel/pairs/gravity_cast.gd"
## The water and earth orders share delivery and the lifetime of a material.
## A piece has one owner. Damage, missing cells and broken supports survive reversal.
const Bead := preload("res://scripts/duel/pairs/alchemy_bead.gd")
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const Wheel := preload("res://scripts/duel/pairs/kiln_art.gd")
const SKIN := &"kiln_skin"
var stains := {}
var deposits := []
var accepted_hits := {}
var slabs := []
var full := false
const SleeveHands := preload("res://scripts/duel/pairs/searing_lips.gd")


func start() -> void:
	full = spec.subject == "alchemy"
	court.hits.landed.connect(_stain_after_plate_wear)
	super()


func release_look() -> Dictionary:
	return Wheel.look(spec.subject == "water" or spec.payload == "water")


func bolt() -> void:
	if full:
		var goal := ev.lock_point
		if not goal.is_finite() or ev.tip.distance_to(goal) < 0.24:
			goal = ev.tip + ev.aim_dir * 8.0
		var p := Bead.cast(self, goal, _arrive, 1.0, Wheel.BRICK if wet else Wheel.SLATE)
		if p != null:
			bead_born(p)
		return
	var shot := throw_body(spec.subject, budget, _arrive, Wheel.flight.bind(wet), ev.tip, ev.aim_dir, float(cfg.speed_mps))
	if shot == null:
		return
	shot.hits = shot.bounces + 1
	shot.g = 0.0
	shot.g_after = 0.0
	shot.can_sever = false
	shot.kind = "blunt"
	if not wet:
		shot.mass_kg = float(Grammar.element("earth").mass)
		# The School Lab watches the actual paid earth projectile on the reverse order too.
		var lab: Node = home.lab()
		if ev.slot == 0 and is_instance_valid(lab):
			lab.last_body = shot
	cue("rain_blown" if wet else "rock_knock", ev.tip)


func bead_born(_piece: SolidPieces.Piece) -> void: pass
func pave(_p: SolidPieces.Piece, _hit: Dictionary) -> bool: return false
func contact_prop(_b: Breakable, _at: Vector3, _n: Vector3) -> void: pass
func placed(_q: Dictionary) -> void: pass
func stained(_s: Dictionary) -> void: pass
func lease_step(_s: Dictionary, _dt: float) -> void: pass
func undone(_s: Dictionary) -> void: pass
func undo_floor(_at: Vector3, _r: float) -> void: pass
func finish_floor() -> void: pass
func clear_slab(_s: Dictionary) -> void: pass


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not Forge.own_flight(self, p) or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	var k := 0.53 if spec.form == "burst" else 1.0
	var at: Vector3 = hit.at
	if is_instance_valid(f):
		if not _tap(f, hit.part, at, hit.dir, k):
			return
		var under := ground(f.torso.global_position)
		if under.is_finite():
			deposits.back()["floor_at"] = under
		return
	var b := SolidPieces.breakable_of(hit.collider)
	if is_instance_valid(b) and not b.broken:
		contact_prop(b, at, hit.normal)
	var lab_tile := pave(p, hit)
	splash(at, hit.normal, 13, 2.58, 0.063, Wheel.MUD if wet else Wheel.ROCK, 0.88)
	if lab_tile:
		return
	var a := ground(at + hit.normal * 0.13 + UP * 0.14, 3.1)
	if a.is_finite() and sees(at + hit.normal * 0.09, a + UP * 0.17):
		_point(a, float(cfg.burst_m if spec.form == "burst" else cfg.bolt_m), k)


func burst() -> void:
	for i: int in [0, -1, 1]:
		var d := flat_aim().rotated(UP, float(i) * 0.52)
		var a := ground(feet_point() + d * float(cfg.blast_m))
		if not a.is_finite():
			continue
		if full:
			Bead.cast(self, a + UP * 0.13, _arrive, 1.0 / 3.0, Wheel.BRICK if wet else Wheel.SLATE)
		elif sees(ev.tip, a + UP * 0.35):
			_point(a, float(cfg.burst_m), 0.62, 0.12)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if _sampled or jet.is_empty():
		return
	_sampled = true
	var f: Fighter = jet.hit.get("fighter")
	if is_instance_valid(f):
		if _tap(f, jet.hit.part, jet.hit.at, jet.dir, 0.84):
			deposits.back()["lane_at"] = jet.to - jet.dir * 0.12
		return
	elif not jet.hit.is_empty():
		var b := SolidPieces.breakable_of(jet.hit.collider)
		if is_instance_valid(b):
			contact_prop(b, jet.hit.at, -jet.dir)
	_lay_lane(jet.to - jet.dir * 0.12 if not jet.hit.is_empty() else ev.lock_point)


func _lay_lane(where: Vector3) -> void:
	var a := ground(where)
	if not a.is_finite():
		return
	for i in clampi(ceili(feet_point().distance_to(a) / 1.14), 1, 5):
		var at := ground(a - flat_aim() * (1.17 * i))
		if at.is_finite() and sees(ev.tip, at + UP * 0.23):
			_point(at, float(cfg.bolt_m), 0.73, 0.087 * i)


func _open(q: Dictionary) -> void:
	q["end"] = age + float(cfg.patch_s)
	q.t = age
	q["trace"] = []
	q["spots"] = {}
	q["hard"] = false
	fields.append(q)
	placed(q)
	if fields.size() <= 2:
		cue("rain_blown" if wet else "rock_knock", q.at)
	touch_ground(q)


func refresh(q: Dictionary, _dt: float, read: bool) -> void:
	if read and spec.form in ["wall", "raise"]:
		touch_ground(q)


func touch_ground(q: Dictionary) -> void:
	for f: Fighter in others():
		if not eligible(f, q.single) or struck.has(f.get_instance_id()) or flat_gap(f, q.at) > float(q.r):
			continue
		var a: Vector3 = q.at + UP * 0.49
		var p := brushes(f, a, float(q.r) + 0.68) if f is Creature else leg(f)
		if spec.form == "imbue" and not f is Creature:
			var hand := SleeveHands.hand(f, a)
			if hand != null:
				p = hand
		if not is_instance_valid(p) or absf(p.global_position.y - a.y) > 1.66 or not sees(a, p.global_position):
			continue
		var way := (p.global_position - ev.tip).slide(UP).normalized()
		var at := p.to_global(p.to_local(a).clamp(-p.half_ext, p.half_ext)) if f is Creature else p.global_position
		_tap(f, p, at, way, q.k)


func _tap(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter != f or p.missing or p.severed or p.freeze:
		return false
	way = flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f, way, at, spec.subject):
		return false
	var element := "water" if wet else "earth"
	var h := blow(f, p, at, way, budget * float(cfg.hit_k) * k, element)
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	if wet or full or p == f.head or p == f.torso or spec.form in ["rune", "wall", "imbue", "raise"] or spec.size_class == 0:
		h.set_meta(&"bone_safe", true)
	if not full and not wet:
		h.mass_kg = float(Grammar.element("earth").mass)
		h.velocity = way * budget * float(cfg.hit_k) * k / h.mass_kg
	eats(h, float(cfg.pit_m) * clampf(sqrt(k * spec.power), 0.57, 1.0))
	var row := Forge.ticket(self, h, f, p)
	row["k"] = k
	row["way"] = way
	row["local_point"] = p.to_local(h.point)
	deposits.append(row)
	return true


func _apply_deposit(row: Dictionary) -> void:
	var result := Forge.outcome(self, row)
	if result == 0:
		return
	deposits.erase(row)
	if result < 0:
		return
	var f: Fighter = row.f
	var p: VoxelPart = row.p
	var way: Vector3 = row.way
	var k: float = row.k
	var point := p.to_global(row.local_point)
	var element := "water" if wet else "earth"
	accepted_hits[f.get_instance_id()] = true
	if wet:
		var wetting := clampf(spec.power, 0.45, 1.0) * (Tuning.f("combo.payload_share") if full else 1.0)
		ClothLayer.soak(f, p, point, wetting)
		if is_instance_valid(Matter.current):
			Matter.current.wet_part(p, wetting)
		Matter.douse_part(p)
		note("soaked", p)
	var d := way.slide(UP).normalized()
	if d.is_zero_approx():
		d = flat_aim()
	var speed := clampf(float(cfg.push_mps) * sqrt(k * spec.power), Tuning.f("combo.min_body_impact"), Tuning.f("combo.max_push"))
	pay_off(f, d, speed / maxf(Tuning.f("knockback.gain_hit"), 0.1), Wheel.imprint(wet), element)
	splash(point, -way, 10, 2.2, 0.064, Wheel.MUD if wet else Wheel.ROCK, 0.84)
	note("pressure", f.get_instance_id())
	if spec.form == "imbue":
		note("returned", f.get_instance_id())
	_stamp(f, p, point)
	if row.has("floor_at"):
		_point(row.floor_at, float(cfg.bolt_m), k, 0.0, f.get_instance_id())
	if row.has("lane_at"):
		_lay_lane(row.lane_at)


func _stain_after_plate_wear(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	Forge.receive(deposits, h, f, p, result)


func _stamp(f: Fighter, p: VoxelPart, at: Vector3) -> void:
	var id := f.get_instance_id()
	if stains.has(id) or p.has_meta(SKIN) or p.stone or p.missing or p.severed or p.freeze:
		return
	var r := float(cfg.load_r) * (1.0 if full else Tuning.f("combo.payload_share"))
	var a := Forge.pick(f, p, at, r, false)
	if not a.is_empty() and not Forge.take(self, a, full):
		return
	var lp: Vector3 = p.to_local(at) if a.is_empty() else a.lp
	var mass := Tuning.f("combo.clay.mass_kg" if wet else "combo.fossil.extra_kg")
	var delta := minf(p.mass * 0.33, mass * (1.0 if full else 0.62))
	var seconds := Tuning.f("combo.clay.plate_s" if wet else "combo.fossil.hold_s")
	var s := {"id":id, "f":f, "p":p, "a":a, "born":age, "until":age + seconds, "mass":delta, "dents":[],
		"lp":lp, "r":r, "baked":false, "fractured":false, "self":f == source}
	if not a.is_empty():
		var cells := {}
		for i in a.ad.on.size():
			if a.ad.on[i] and (full or i == int(a.ci)):
				cells[i] = true
		a.ad["kiln_cells"] = cells
		note("whole" if full else "patch", a.ci)
	p.set_meta(SKIN, self)
	p.mass += delta
	stains[id] = s
	note("stained", p)
	cue("brand_clang", at)
	stained(s)


func _valid_skin(s: Dictionary) -> bool:
	if not is_instance_valid(s.p) or not is_instance_valid(s.f) or not s.f.alive or s.p.missing or s.p.severed or s.p.fighter != s.f or not s.p.has_meta(SKIN) or s.p.get_meta(SKIN) != self:
		return false
	if not s.self and not Forge.other_side(self, s.f):
		return false
	return s.a.is_empty() or Forge.live(self, s.a)


func _peel(s: Dictionary, remove := false) -> void:
	if not stains.has(s.id):
		return
	stains.erase(s.id)
	undone(s)
	if is_instance_valid(s.p) and s.p.has_meta(SKIN) and s.p.get_meta(SKIN) == self:
		s.p.remove_meta(SKIN)
		s.p.mass = maxf(0.01, s.p.mass - float(s.mass))
	if not s.a.is_empty():
		var a: Dictionary = s.a
		if a.ad.get("forge_owner", 0) == get_instance_id():
			var cells: Dictionary = a.ad.get("kiln_cells", {})
			a.ad.erase("kiln_cells")
			if remove and Forge.live(self, a):
				# Settle a whole fired helmet in one hair rebuild, as on ordinary armour loss.
				var wearer: Fighter = s.f
				wearer._tuck_hold += 1
				for i: int in cells.keys():
					if a.ad.on[i]:
						wearer._knock_plate(s.p, a.ad, i, Vector3.DOWN, 2.0, false)
				wearer._tuck_end()
				wearer.armor_changed()
				note("lost_plate", s.id)
		Forge.release(self, a)


func take_blow(part: VoxelPart, hit: Dictionary) -> String:
	if retired or not is_instance_valid(part.fighter):
		return ""
	var s: Dictionary = stains.get(part.fighter.get_instance_id(), {})
	if s.is_empty() or not _valid_skin(s) or s.p != part or age - float(s.born) < 0.045 or s.fractured:
		return ""
	var lp := part.to_local(hit.point)
	if not full and lp.distance_to(s.lp) > float(s.r) and (not s.has("bond") or s.bond.is_empty() or s.bond.at.distance_to(hit.point) > float(s.r) + 0.1):
		return ""
	var j := float(hit.get("impulse", 0.0))
	if j > 0.01:
		if s.dents.size() < 4:
			s.dents.append(lp)
		note("dent", lp)
	if hit.get("type", "") == "blunt":
		var cap := Tuning.f("combo.clay.bake_J") if wet else float(cfg.crack_J)
		if (not wet or s.baked) and j >= cap:
			s.fractured = true
			note("cracked", s.p)
	elif not wet:
		note("glanced", s.p)
	return "clay" if wet else "stone"


func after(dt: float) -> void:
	for row: Dictionary in deposits.duplicate():
		_apply_deposit(row)
	for s: Dictionary in stains.values():
		if not _valid_skin(s):
			_peel(s)
		elif s.fractured:
			if is_instance_valid(s.p):
				splash(s.p.to_global(s.lp), UP, 16, 3.1, 0.061, Wheel.IVORY if wet else Wheel.ROCK, 0.79)
				cue("ice_crack", s.p.global_position)
			_peel(s, true)
		elif age >= float(s.until):
			_peel(s)
		else:
			lease_step(s, dt)
	for s: Dictionary in slabs.duplicate():
		if not is_instance_valid(s.b) or s.b.broken or age >= float(s.end):
			clear_slab(s)
			slabs.erase(s)


func deflect(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if not Forge.own_flight(self, p) or not p.in_flight() or p.has_meta(&"mixed_off") or p.pos.distance_to(at) > r or not sees(at, p.pos):
			continue
		p.set_meta(&"mixed_off", true)
		p.vel = p.vel.rotated(UP, 0.93) * 0.66
		p.basis = SolidPieces.basis_fwd(p.vel.normalized())
		note("deflected", p.id)
		cue("brand_clang", p.pos)


func unmake(at: Vector3, r: float) -> void:
	if retired or not at.is_finite():
		return
	if full:
		Bead.deflect(self, at, r)
	for s: Dictionary in stains.values():
		if is_instance_valid(s.p) and s.p.to_global(s.lp).distance_to(at) <= r + s.r:
			_peel(s)
			note("restored", at)
	for s: Dictionary in slabs.duplicate():
		if at.distance_to(s.at) < r + float(s.r):
			clear_slab(s)
			slabs.erase(s)
			note("restored", at)
	for q: Dictionary in fields.duplicate():
		if at.distance_to(q.at) < r + float(q.r):
			finish(q)
			note("restored", at)
	undo_floor(at, r)


func busy() -> bool:
	return super() or not deposits.is_empty() or not stains.is_empty() or not slabs.is_empty()


func retire() -> void:
	if retired:
		return
	deposits.clear()
	thrown = thrown.filter(func(p): return Forge.own_flight(self, p))
	for s: Dictionary in stains.values():
		_peel(s)
	for s: Dictionary in slabs:
		clear_slab(s)
	slabs.clear()
	finish_floor()
	super()


func paint(out: Array) -> void:
	Wheel.plot(self, out)
	details(out)


func glows() -> Array:
	if fields.is_empty() or age - float(fields.back().t) > 0.47:
		return []
	return [{"at":fields.back().at + UP * 0.47, "e":1.96, "r":1.78, "c":Wheel.GOLD}]
