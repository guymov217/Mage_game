extends "res://scripts/duel/pairs/gravity_cast.gd"
## One shared receipt and Ward check for a naked wind front, a paid ice
## needle and the two low gold beads. A mark never retargets its sender.
const Bead := preload("res://scripts/duel/pairs/alchemy_bead.gd")
const Plate := preload("res://scripts/duel/pairs/forge_contact.gd")
const Etch := preload("res://scripts/duel/pairs/wing_etch.gd")
var glass := false
var full := false
var quiet := false
var stamps := []
var glints := []
var _ordered_material := false


func start() -> void:
	glass = spec.subject == "ice" or spec.payload == "ice"
	full = spec.subject == "alchemy"
	quiet = is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	_ordered_material = (spec.subject + "+" + spec.payload) in [
		"air+alchemy", "alchemy+air", "ice+alchemy", "alchemy+ice",
		"telekinesis+alchemy", "alchemy+telekinesis", "alchemy+blades", "alchemy+size", "alchemy+necromancy"]
	if _ordered_material:
		court.hits.landed.connect(_material_landed)
	super()


func eligible(f: Fighter, single := 0) -> bool:
	return super(f, single) and _still_opposed(f)


func _still_opposed(f: Fighter) -> bool:
	if not _ordered_material:
		return true
	if not is_instance_valid(source) or not source.alive or not is_instance_valid(f) or not f.alive or f == source:
		return false
	if f is Creature:
		var owner_slot := int((f as Creature).memory.get("summoner", -1))
		return owner_slot < 0 or (owner_slot != source.slot and not SpellHits.teammate(owner_slot, source))
	return not friend(f)


func _material_landed(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if retired:
		return
	for q: Dictionary in stamps:
		if q.get("ticket") != h:
			continue
		# A stopped point can still strike the actual plate. A shield,
		# stone, Clot or cocoon confers no right over what it protected.
		q.ready = q.f == f and q.p == p and _still_opposed(f) and not res.is_empty() \
			and not res.get("blocked", false) and not res.get("clot", false) and not res.get("cocoon", false) \
			and not res.get("stone", false) and (not res.get("stopped", false) or res.get("armor", false))
		q.denied = not q.ready
		# Rubber lands on the delivered face, which may have followed
		# this limb through several deferred queue steps.
		if q.ready and q.get("rubber_face", false) and res.has("contact_point"):
			q.lp = p.to_local(res.contact_point)
		return


func _mark_material(q: Dictionary, h: HitEvent, before: int, speed: float, look: Dictionary) -> void:
	q.merge({"ticket":h, "before":before, "ready":false, "denied":false, "paid":false,
		"give":speed, "look":look, "deadline":age + 0.3})
	# The story director rebuilds the hit and can queue another
	# on this creature next tick. Keep the specific original event.
	if q.f is Creature and trial_id > 0:
		q["arrival"] = Plate.ticket(self, h, q.f, q.p)
	stamps.append(q)


func _release_matter(_q: Dictionary) -> void: pass


func _receive_matter(q: Dictionary) -> void:
	if not is_instance_valid(q.f) or not is_instance_valid(q.p) or not _still_opposed(q.f) \
			or q.p.fighter != q.f or q.p.missing or q.p.severed or q.p.stone or q.p.has_meta(&"transmute_locked") \
			or q.ticket.caster_id != source.slot or q.denied or age >= float(q.deadline):
		stamps.erase(q)
		_release_matter(q)
		return
	if q.paid:
		return
	if q.has("arrival"):
		var result := Plate.outcome(self, q.arrival)
		if result < 0:
			stamps.erase(q)
			_release_matter(q)
			return
		if result == 0:
			return
	elif not q.ready or (q.f is Creature and (q.f as Creature).visual.cell_count() >= int(q.before)):
		return
	q.paid = true
	if q.has("chip"):
		if not q.chip:
			pay_off(q.f, q.d, 0.89, q.look, spec.subject)
		note("hot_step" if q.chip else "splinter", q.f.get_instance_id())
		stamps.erase(q)
		return
	if q.get("rubber_face", false):
		pay_off_at(q.f, q.d, float(q.give), q.look, q.get("contact_school", spec.subject), q.p, q.p.to_global(q.lp))
	else:
		pay_off(q.f, q.d, float(q.give), q.look, q.get("contact_school", spec.subject))
	note("pressure", q.f.get_instance_id())
	note("contact", q.p)
	if q.has("floor_at"):
		var below := ground(q.floor_at + UP * 0.14, 0.34)
		if below.is_finite() and sees(q.ticket.point, below + UP * 0.12):
			_point(below, Tuning.f("alchemy.disc_m"), float(q.k))
	if q.has("lane"):
		_etch_lane(q.lane.from, q.lane.point, q.lane.feet)
	if spec.form == "imbue":
		note("returned", q.f.get_instance_id())


func release_look() -> Dictionary:
	var cyan := spec.subject == "ice" or spec.payload == "ice"
	return {"chunks":Etch.ICE if cyan else Etch.DOWN, "sparks":[Etch.GOLD, Etch.WHITE],
		"light":Etch.TEAL if cyan else Etch.GOLD, "n":15}


func bolt() -> void:
	var goal := ev.lock_point
	if not goal.is_finite() or goal.distance_to(ev.tip) < 0.24:
		goal = ev.tip + ev.aim_dir * 8.0
	_send(goal, 1.0)


func burst() -> void:
	var d := ev.aim_dir.normalized()
	var length := clampf(ev.tip.distance_to(ev.lock_point), 2.1, float(cfg.burst_m))
	for i: int in [0, -1, 1]:
		_send(ev.tip + d.rotated(UP, float(i) * float(cfg.fan_rad)) * length, 0.333333)


func _send(goal: Vector3, fraction: float) -> void:
	if full:
		var bead := Bead.cast(self, goal, _arrive, fraction, Etch.TEAL if glass else Etch.WHITE)
		if bead != null and spec.form == "bolt":
			bead_born(bead)


func bead_born(_piece: SolidPieces.Piece) -> void: pass
func pave(_piece: SolidPieces.Piece, _hit: Dictionary) -> bool: return false
func obstacle(_b: Breakable, _a: Vector3, _n: Vector3, _d: Vector3) -> void: pass
func dress(_q: Dictionary) -> void: pass
func accent(_at: Vector3, _d: Vector3) -> void: pass
func present(_q: Dictionary) -> void: pass
func travel(_dt: float) -> void: pass
func extra() -> bool: return false
func counter(_at: Vector3, _r: float) -> void: pass
func clear_all() -> void: pass


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	if _ordered_material and (p.cast != cast_id or p.caster != source or p.has_meta(&"catcher_hold")):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var at: Vector3 = hit.at
	var k := 0.64 if spec.form == "burst" else 1.0
	glint(at, hit.dir)
	if is_instance_valid(hit.get("fighter")):
		if _impact(hit.fighter, hit.part, at, hit.dir, k, false):
			if full and glass:
				var below := ground(at)
				if below.is_finite() and sees(at, below + UP * 0.12):
					if _ordered_material:
						stamps.back()["floor_at"] = below
					else:
						_point(below, Tuning.f("alchemy.disc_m"), k)
		return
	var b := SolidPieces.breakable_of(hit.get("collider"))
	if is_instance_valid(b) and not b.broken:
		if b.has_meta(&"transmute_locked"):
			note("locked_piece",b)
			return
		obstacle(b, at, hit.normal, hit.dir)
	if not full or pave(p, hit) or hit.normal.y < 0.56:
		return
	var a := ground(at + UP * 0.19, 1.25)
	if a.is_finite():
		_point(a, Tuning.f("alchemy.disc_m"), k)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	if not jet.hit.is_empty() and is_instance_valid(jet.hit.get("fighter")):
		if not eligible(jet.hit.fighter) or warded(jet.hit.fighter, jet.dir, jet.to, spec.subject):
			return
		var queued := _impact(jet.hit.fighter, jet.hit.part, jet.to, jet.dir, 0.86, false)
		if _ordered_material and full:
			if not _sampled and queued:
				stamps.back()["lane"] = {"from":jet.from, "point":jet.to - jet.dir * 0.14, "feet":feet_point()}
			_sampled = true
			return
	elif not jet.hit.is_empty() and not _sampled:
		var b := SolidPieces.breakable_of(jet.hit.get("collider"))
		if is_instance_valid(b) and not b.broken:
			if b.has_meta(&"transmute_locked"):
				note("locked_piece",b)
				return
			obstacle(b, jet.to, jet.hit.get("n", -jet.dir), jet.dir)
	if _sampled:
		return
	_sampled = true
	if not full:
		return
	_etch_lane(jet.from, jet.to - jet.dir * 0.14 if not jet.hit.is_empty() else ev.lock_point, feet_point())


func _etch_lane(origin: Vector3, where: Vector3, stance: Vector3) -> void:
	# Keep the original lane, including the caster's position at the hit.
	# No marks through an obstruction or across a drop.
	var point := ground(where)
	if not point.is_finite():
		return
	var run := (point - stance).slide(UP)
	for i in mini(6, maxi(1, floori(run.length() / 1.16))):
		var a := ground(point - run.normalized() * (1.16 * i))
		if not a.is_finite() or not sees(origin, a + UP * 0.42):
			break
		_point(a, 1.11, 0.82 - 0.055 * i, 0.057)


func nova() -> void:
	_point(feet_point(), float(cfg.nova_m), 0.83, 0.13)


func _open(q: Dictionary) -> void:
	q.t = age
	q["end"] = age + float(cfg.span_s)
	fields.append(q)
	_sweep(q)
	if q in fields:
		present(q)
	note("landed", q.at)
	cue("impact_floor", q.at)


func _sweep(q: Dictionary) -> void:
	var at: Vector3 = q.at
	var eye := at + UP * 0.7
	for f: Fighter in others():
		if not eligible(f, q.single) or struck.has(f.get_instance_id()) or flat_gap(f, at) > float(q.r):
			continue
		var p := f.torso
		if f is Creature:
			p = brushes(f, eye, float(q.r) + 1.77)
		elif spec.form in ["nova", "rune"] or (full and glass and spec.form == "beam"):
			p = leg(f)
		elif spec.form == "imbue":
			var hand := brushes(f, source.torso.global_position, float(cfg.coat_m))
			if hand != null and hand != f.head:
				p = hand
		if not is_instance_valid(p) or absf(p.global_position.y - at.y) > 2.72:
			continue
		var point := p.to_global(p.to_local(eye).clamp(-p.half_ext, p.half_ext)) if f is Creature else p.global_position
		if not sees(eye, point) or not sees(at + UP * 0.15, point):
			continue
		var d := point - (source.torso.global_position if spec.form in ["wall", "imbue", "raise", "beam"] else eye)
		_impact(f, p, point, d, q.k, false)


func refresh(q: Dictionary, _dt: float, read: bool) -> void:
	if read and spec.form in ["wall", "raise", "beam"]:
		_sweep(q)


func _impact(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float, _frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.missing or p.severed or p.fighter != f:
		return false
	d = flat_aim() if d.is_zero_approx() else d.normalized()
	if warded(f, d, at, spec.subject):
		return false
	var power := clampf(k, 0.16, 1.0)
	var J := budget * float(cfg.hit_k) * power
	if full:
		J = minf(budget * float(cfg.hit_k), maxf(Tuning.f("combo.min_body_impact"), J))
	var sharp := (glass and not full) or (glass and spec.form in ["rune", "imbue"])
	var before: int = (f as Creature).visual.cell_count() if _ordered_material and trial_id <= 0 and f is Creature else 0
	var h := blow(f, p, at, d, J * (0.47 if f.head == p else 1.0), spec.subject, "stab" if sharp else "blunt", -1.0 if sharp else 0.0)
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"transmute_owner", get_instance_id())
	eats(h, float(cfg.pit_m) * clampf(sqrt(power * spec.power), 0.55, 1.0))
	var push := d.slide(UP).normalized()
	if push.is_zero_approx():
		push = flat_aim()
	var cell := Plate.pick(f, p, h.point, float(cfg.plate_m) * f.S, false) if glass or not full or spec.payload in ["shadow","necromancy","illusion","time"] else {}
	var factor := clampf(sqrt(spec.power * power), 0.6, 1.0)
	var stamp := {"f":f, "p":p, "lp":p.to_local(h.point), "cell":cell, "d":push, "k":power, "due":age + 0.033}
	if p.has_meta(&"transmute_locked"):
		note("locked_piece",p)
	elif full and spec.payload == "air":
		if not _ordered_material:
			dress(stamp)
	elif not _ordered_material:
		stamps.append(stamp)
	if _ordered_material:
		_mark_material(stamp, h, before, float(cfg.push_mps) * factor / maxf(0.1, Tuning.f("knockback.gain_hit")), Etch.pay(glass))
		glint(at, push)
		return true
	pay_off(f, push, float(cfg.push_mps) * factor / maxf(0.1, Tuning.f("knockback.gain_hit")), Etch.pay(glass), spec.subject)
	note("pressure", f.get_instance_id())
	note("contact", p)
	if spec.form == "imbue":
		note("returned", f.get_instance_id())
	glint(at, push)
	return true


func glint(at: Vector3, way: Vector3) -> void:
	if glints.size() < 7:
		glints.append({"at":at, "d":way.normalized(), "start":age})
	splash(at, way, 9, 2.18, 0.052, Etch.ICE if glass else Etch.DOWN, 0.86)
	accent(at, way)


func after(dt: float) -> void:
	for q: Dictionary in stamps.duplicate():
		if _ordered_material and q.has("ticket"):
			_receive_matter(q)
			if not q.paid or q.has("chip") or not stamps.has(q):
				continue
		if age < float(q.due):
			continue
		stamps.erase(q)
		if is_instance_valid(q.f) and is_instance_valid(q.p) and q.f.alive and not q.p.missing and not q.p.severed and q.p.fighter == q.f:
			# The queued physical hit may have worn out the stamped
			# cell. Permit only a survivor on the exact original gear.
			var cell: Dictionary = q.cell
			if not cell.is_empty() and Plate.attached(cell) and not cell.ad.on[cell.ci]:
				var other := Plate.pick(q.f, q.p, q.p.to_global(q.lp), float(cfg.plate_m) * q.f.S, false)
				if not other.is_empty() and is_same(cell.ad, other.ad):
					q.cell = other
			if not q.p.has_meta(&"transmute_locked"):
				dress(q)
	while not glints.is_empty() and age - float(glints[0].start) > 0.42:
		glints.pop_front()
	travel(dt)


func unmake(at: Vector3, r: float) -> void:
	if retired:
		return
	if full:
		Bead.deflect(self, at, r)
	for q: Dictionary in stamps.duplicate():
		if is_instance_valid(q.p) and at.distance_to(q.p.to_global(q.lp)) <= r + 0.28:
			stamps.erase(q)
			note("undone", at)
	for q: Dictionary in marks.duplicate():
		if at.distance_to(q.at) <= r + float(q.r):
			marks.erase(q)
			note("undone", at)
	for q: Dictionary in fields.duplicate():
		if at.distance_to(q.at) <= r + float(q.r):
			finish(q)
			note("undone", at)
	counter(at, r)


func busy() -> bool:
	return super() or not stamps.is_empty() or not glints.is_empty() or extra()


func retire() -> void:
	if retired:
		return
	if _ordered_material and is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_material_landed):
		court.hits.landed.disconnect(_material_landed)
	super()
	stamps.clear()
	clear_all()


func paint(out: Array) -> void:
	Etch.paint(self, out)
	details(out)


func glows() -> Array:
	var out := []
	if quiet:
		return out
	for q: Dictionary in glints + marks:
		out.append({"at":q.at + UP * 0.28, "e":1.33, "r":1.86, "c":Etch.TEAL if glass else Etch.GOLD})
		if out.size() >= 2:
			break
	return out
