extends "res://scripts/duel/pairs/fire_gate.gd"
## Each pour starts from a real contact. Heat and weight follow the
## worn piece only while its original mesh is still attached.
const Surface := preload("res://scripts/duel/pairs/forge_contact.gd")
const Foundry := preload("res://scripts/duel/pairs/bronze_foundry.gd")
const Brass := preload("res://scripts/duel/pairs/bronze_art.gd")
var strip := false
var hot := []
var pending := []
var fronts := []
var resting := []
var flashes := []
var once := {}
var covers_made := 0
var chips := 0
var _beam_at := Vector3.INF
var _beam_time := 0.0
var _pour_time := 0.0
var _slot: SpellFx
var _slot_used := false


func start() -> void:
	strip = spec.subject == "alchemy"
	court.hits.landed.connect(_alloy_landed)
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks":[Brass.PATINA, Brass.COPPER], "sparks":[Brass.GOLD, Brass.WHITE], "light":Brass.GOLD, "n":16}


func _face(p: VoxelPart, at: Vector3) -> Vector3:
	var local := p.to_local(at)
	var scale_ := local.abs() / p.half_ext.max(Vector3.ONE * 0.001)
	return p.to_global(local / maxf(1.0, maxf(scale_.x, maxf(scale_.y, scale_.z))))


func _fresh(f: Fighter, p: VoxelPart) -> bool:
	return eligible(f) and is_instance_valid(p) and not p.is_queued_for_deletion() and p.fighter == f and not p.missing and not p.severed


func impact(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float) -> bool:
	if not _fresh(f, p) or struck.has(f.get_instance_id()):
		return false
	d = d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f, d, at, spec.subject):
		return false
	var value := budget * float(cfg.hit_k) * clampf(k, 0.12, 1.0)
	if strip:
		value = minf(budget * float(cfg.hit_k), maxf(Tuning.f("combo.min_body_impact"), value))
	var h := blow(f, p, at, d, value * (0.47 if p == f.head else 1.0), spec.subject)
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * clampf(sqrt(k * spec.power), 0.56, 1.0))
	var axis := d.slide(UP).normalized()
	var q := Surface.ticket(self, h, f, p)
	q["lp"] = p.to_local(at)
	q["cell"] = Surface.pick(f, p, at, float(cfg.plate_m) * f.S)
	q["k"] = k
	q["d"] = axis
	q["incoming"] = d
	q["due"] = age + 0.025
	pending.append(q)
	return true


func flash(at: Vector3, dir: Vector3) -> void:
	flashes.append({"at":at, "born":age, "d":dir})
	if age >= _pour_time:
		cue("brand_clang", at)
		_pour_time = age + 0.13


func _alloy_landed(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	Surface.receive(pending, h, f, p, result)


func _worn(q: Dictionary) -> void:
	var result := Surface.outcome(self, q)
	if result == 0:
		return
	pending.erase(q)
	if result < 0:
		return
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	var at := p.to_global(q.lp)
	var axis: Vector3 = q.d
	pay_off(f, flat_aim() if axis.is_zero_approx() else axis, float(cfg.push_mps) * clampf(sqrt(float(q.k) * spec.power), 0.53, 1.0) / maxf(0.1, Tuning.f("knockback.gain_hit")), Brass.pay(), spec.subject)
	note("pressure", f.get_instance_id())
	note("contact", p)
	if spec.form == "imbue":
		note("returned", f.get_instance_id())
	flash(at, q.incoming)
	var cell: Dictionary = q.cell
	if not cell.is_empty():
		if not Surface.attached(cell):
			note("shed_plate", p)
			return
		if not cell.ad.on[cell.ci]:
			var survivor := Surface.pick(q.f, p, at, float(cfg.plate_m) * q.f.S)
			if survivor.is_empty() or not is_same(survivor.ad, cell.ad):
				note("shed_plate", p)
				return
			cell = survivor
			q.cell = cell
		if not Surface.take(self, cell, strip):
			return
		q.lp = cell.lp
		at = p.to_global(q.lp)
		note("plate", p)
	var kg := minf(p.mass * 0.21, float(cfg.mass_kg) * float(q.k))
	p.mass += kg
	q["kg"] = kg
	q["cold"] = false
	q["began"] = false
	q["born"] = age
	q["at"] = at
	q["end"] = age + Tuning.f("combo.molten_bronze.run_s")
	q["next"] = age + float(cfg.warn_s)
	q["steps"] = 0
	q["trail"] = []
	q["touched"] = []
	hot.append(q)
	note("weighted", p)
	if q.get("water", false) or (is_instance_valid(court.matter) and float(court.matter.read(p).wet) >= Tuning.f("matter.douse_wet")):
		_chill(q)


func _unweight(q: Dictionary) -> void:
	if float(q.kg) > 0.0 and is_instance_valid(q.p):
		q.p.mass = maxf(0.05, float(q.p.mass) - float(q.kg))
	q.kg = 0.0
	Surface.release(self, q.cell)


func _chill(q: Dictionary) -> void:
	if q.cold:
		return
	q.cold = true
	if strip and q.began and q.kg <= 0.0 and _fresh(q.f, q.p):
		q.kg = minf(float(q.p.mass) * 0.13, float(cfg.mass_kg) * 0.62)
		q.p.mass += float(q.kg)
	note("chilled", q.p)
	cue("steam_hiss", q.at)
	splash(q.at, UP, 9, 1.9, 0.052, [Brass.PATINA, Brass.WHITE], 0.62)


func sear(q: Dictionary, p: VoxelPart, at: Vector3, factor: float) -> void:
	if q.cold or not _fresh(q.f, p) or p in q.touched:
		return
	q.touched.append(p)
	q.trail.append({"p":p, "lp":p.to_local(at)})
	var duration := float(cfg.burn_s) * factor * float(q.k) * (Tuning.f("combo.payload_share") if strip else 1.0)
	if q.f is Creature and q.steps == 0:
		var h := blow(q.f, p, at, -UP, budget * float(cfg.scorch_k) * float(q.k), "fire", "burn")
		if h != null:
			h.set_meta(&"school_trial", true)
			h.set_meta(&"bone_safe", true)
			eats(h, float(cfg.pit_m) * 0.43)
	if ignite(q.f, p, at, duration):
		note("seam", p)
	q.at = at
	q.steps = int(q.steps) + 1


func _run_on(q: Dictionary) -> void:
	if not q.began:
		q.began = true
		sear(q, q.p, q.at, 1.0)
	q.next = q.end


func _wear(q: Dictionary) -> void:
	if not is_instance_valid(q.f) or not is_instance_valid(q.p) or not _fresh(q.f, q.p) or (not q.cell.is_empty() and (not q.began or not strip) and not Surface.live(self, q.cell)):
		_unweight(q)
		hot.erase(q)
		note("shed_plate")
		return
	if age >= float(q.end):
		_unweight(q)
		hot.erase(q)
		if strip and q.began and not q.cold:
			Foundry.spill(self, q.at, q.d)
		return
	if not q.began or not strip:
		q.at = q.p.to_global(q.lp)
	elif not q.trail.is_empty():
		var node: Dictionary = q.trail.back()
		if is_instance_valid(node.p):
			q.at = node.p.to_global(node.lp)
	if not q.cold and age >= float(q.next):
		_run_on(q)


func _choose(f: Fighter, origin: Vector3, low: bool) -> Dictionary:
	var plate := {}
	var best := INF
	if not f is Creature:
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or not p.has_meta(&"armor") or p.severed or p.missing or (low and p not in RuneTrap.shins_of(f)):
				continue
			var point := _face(p, origin)
			var gap := origin.distance_squared_to(point)
			if gap >= best or not sees(origin, point):
				continue
			var cell := Surface.pick(f, p, point, float(cfg.plate_m) * f.S)
			if not cell.is_empty():
				plate = {"p":p, "at":p.to_global(cell.lp)}
				best = gap
	if not plate.is_empty():
		return plate
	var point := skin_at(f, origin)
	var p := brushes(f, point, 0.83) if f is Creature else (leg(f) if low else f.torso)
	if not is_instance_valid(p):
		return {}
	return {"p":p, "at":_face(p, origin)}


func _touch_one(f: Fighter, origin: Vector3, k: float, low: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()):
		return false
	var aim := _choose(f, origin, low)
	if aim.is_empty() or not sees(origin, aim.at):
		return false
	var d: Vector3 = (aim.at - source.torso.global_position).normalized()
	return impact(f, aim.p, aim.at, d, k)


func nova() -> void:
	for item: Array in near(source.torso.global_position, float(cfg.nova_m)):
		_touch_one(item[0], source.torso.global_position, 0.86, false)
	flash(feet_point() + UP * 0.17, UP)
	cue("hand_out", ev.tip)


func place(at: Vector3, radius: float, k: float, single := 0, _along := Vector3.ZERO) -> void:
	if retired or not at.is_finite() or gates.size() >= int(cfg.max_n):
		return
	var high := float(cfg.wall_h) if spec.form == "wall" else float(cfg.raise_h)
	var due := age + (float(cfg.arm_s) if spec.form in ["wall","raise"] else 0.016)
	if spec.form in ["rune","imbue"]:
		high = 0.27 if spec.form == "rune" else 0.91
	var g := {"at":at, "r":radius, "span":radius, "k":k, "single":single, "due":due,
		"born":age, "high":high, "until":due + float(cfg.wait_s), "poured":false, "exit":at + UP * high, "post":null}
	if not sees(at + UP * 0.09, g.exit):
		return
	gates.append(g)


func wall_slot() -> bool:
	if retired:
		return false
	if is_instance_valid(_slot):
		return not _slot.done and not _slot.is_queued_for_deletion()
	if _slot_used:
		return false
	_slot_used = true
	_slot = SpellFx.new()
	_slot.name = "BronzeCover"
	add_child(_slot)
	var spells := court.get_node_or_null("DuelSpells") as DuelSpells
	if spells != null:
		spells._track_wall(ev.slot, _slot)
	return true


func gutter_hit(b: Breakable, _at: Vector3, _j: float, _dir: Vector3) -> void:
	if retired:
		return
	for g: Dictionary in gates:
		if g.post == b and not g.poured:
			g["struck"] = true
			note("tipped", b)
			break


func _gate(g: Dictionary) -> void:
	if age >= float(g.until) or (_slot_used and not wall_slot()):
		close_gate(g, g.at)
		return
	if age < float(g.due) or g.poured:
		return
	if not g.has("built") and spec.form in ["wall","raise"]:
		g["built"] = true
		Foundry.post(self, g)
	var from: Vector3 = g.at + UP * minf(0.83, float(g.high))
	if is_instance_valid(g.post):
		from += flat_aim() * 0.27
	var opened := bool(g.get("struck", false))
	for f: Fighter in others():
		if not eligible(f, g.single) or flat_gap(f, g.at) > float(g.r) or absf(f.torso.global_position.y - g.at.y) > 2.71:
			continue
		if _touch_one(f, from, g.k, spec.form == "rune"):
			opened = true
	if not opened and age < float(g.until) - 0.21 and spec.form != "rune":
		return
	g.poured = true
	if spec.form in ["wall","raise","rune"]:
		Foundry.stream(self, g.exit, flat_aim(), null, g.k)
	note("poured", g.at)


func close_gate(g: Dictionary, _where: Vector3) -> void:
	if is_instance_valid(g.post):
		g.post.collision_layer = 0
		g.post.queue_free()
	gates.erase(g)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or age < _beam_time or jet.hit.is_empty():
		return
	_beam_at = jet.to
	_beam_time = age + float(cfg.beat_s)
	if is_instance_valid(jet.hit.get("fighter")):
		impact(jet.hit.fighter, jet.hit.part, jet.to, jet.dir, 0.78)
	elif fronts.size() < int(cfg.max_n) and not once.has(_beam_at.snapped(Vector3.ONE * 0.46)):
		once[_beam_at.snapped(Vector3.ONE * 0.46)] = true
		Foundry.stream(self, jet.to, jet.hit.get("n", -flat_aim()), jet.hit.get("collider"), 0.7)


func contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not Surface.own_flight(self, p) or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	p.fade = 0.0
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var k := float(p.get_meta(&"bronze_share", 1.0))
	if is_instance_valid(hit.get("fighter")):
		impact(hit.fighter, hit.part, hit.at, hit.dir, k)
	else:
		Foundry.stream(self, hit.at, hit.normal, hit.get("collider"), k)


func water(at: Vector3, r: float) -> void:
	if retired:
		return
	super(at, r)
	for q: Dictionary in hot:
		if is_instance_valid(q.f) and is_instance_valid(q.p) and at.distance_to(q.at) <= r + 0.18:
			_chill(q)
	for q: Dictionary in pending.duplicate():
		if is_instance_valid(q.p) and at.distance_to(q.p.to_global(q.lp)) <= r + 0.18:
			q["water"] = true
			note("quenched")
	for g: Dictionary in gates.duplicate():
		if g.at.distance_to(at) <= r + 0.42 or g.exit.distance_to(at) <= r + 0.42:
			close_gate(g, at)
			note("quenched")
	Foundry.quench(self, at, r)


func unmake(at: Vector3, r: float) -> void:
	if retired:
		return
	for q: Dictionary in pending.duplicate():
		if is_instance_valid(q.p) and q.p.to_global(q.lp).distance_to(at) <= r + 0.23:
			pending.erase(q)
			note("unmade", at)
	for q: Dictionary in hot.duplicate():
		if q.at.distance_to(at) <= r + 0.23:
			_unweight(q)
			hot.erase(q)
			note("unmade", at)
	for g: Dictionary in gates.duplicate():
		if g.at.distance_to(at) <= r + 0.34 or g.exit.distance_to(at) <= r + 0.34:
			close_gate(g, at)
			note("unmade", at)
	Foundry.revert(self, at, r)


func advance(dt: float, read: bool) -> void:
	for q: Dictionary in pending.duplicate():
		if age >= float(q.due):
			_worn(q)
	for q: Dictionary in hot.duplicate():
		_wear(q)
	if read:
		for g: Dictionary in gates.duplicate():
			_gate(g)
	Foundry.flow(self, dt, read)
	flashes = flashes.filter(func(q): return age - float(q.born) < 0.33)


func active() -> bool:
	return not pending.is_empty() or not hot.is_empty() or not fronts.is_empty() or not resting.is_empty() or not flashes.is_empty()


func retire() -> void:
	if retired:
		return
	thrown = thrown.filter(func(p): return Surface.own_flight(self, p))
	for q: Dictionary in hot:
		_unweight(q)
	for g: Dictionary in gates.duplicate():
		close_gate(g, g.at)
	Foundry.finish(self)
	if is_instance_valid(_slot) and not _slot.done:
		_slot.finish_now()
	pending.clear()
	hot.clear()
	flashes.clear()
	super()


func paint(out: Array) -> void:
	Brass.paint(self, out)


func glows() -> Array:
	if not fronts.is_empty():
		return [{"at":fronts[0].at, "c":Brass.GOLD, "e":1.33, "r":1.91}]
	if not hot.is_empty():
		return [{"at":hot[0].at, "c":Brass.COPPER, "e":1.14, "r":1.57}]
	return []
