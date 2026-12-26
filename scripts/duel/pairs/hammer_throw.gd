extends "res://scripts/duel/pairs/pair_forms.gd"
## Metal then Telekinesis. The slug can stay in long after a hand
## loses its grip. A wizard can steer up to the last instant.
const Hand := preload("res://scripts/duel/pairs/iron_hand.gd")
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Swing := preload("res://scripts/duel/pairs/hammer_swing.gd")
const Art := preload("res://scripts/duel/pairs/hammer_throw_art.gd")
var slugs := []
var rack := []
var fist := {}
var ray := {}
var _pending := false
var _next := 0.0
var _beam_n := 0
var _probe := 0.0
var _targets := []
var _answer := {}


func start() -> void:
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks":[Art.STEEL, Art.BLACK], "sparks":[Art.VIOLET, Art.BRASS], "light":Art.VIOLET, "n":15}


func busy() -> bool:
	return _pending or not slugs.is_empty() or not rack.is_empty() or not fist.is_empty() or not _answer.is_empty()


func _send(d: Vector3, k: float) -> void:
	var p := throw_body("metal", budget * k, _hit.bind(k), Art.jet, ev.tip, d, float(cfg.speed_mps))
	if p == null:
		return
	p.hits = p.bounces + 1
	p.can_sever = false
	p.g = 0.0
	p.g_after = 0.0
	p.mass_kg = float(cfg.iron_kg) * k
	p.set_meta(&"iron_edge", true)


func bolt() -> void:
	_send(ev.aim_dir, 1.0)
	cue("brand_out", ev.tip)


func burst() -> void:
	for i in range(-1, 2):
		_send(ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.fan_deg) * i)), 1.0 / 3.0)
	cue("brand_out", ev.tip)


func caught_magnet(p: SolidPieces.Piece, at: Vector3) -> void:
	if not p.in_flight() or p not in thrown:
		return
	p.state = SolidPieces.GONE
	note("intercept", at)
	cue("brand_clang", at)


## The practice court has its own single-school metal field, separate
## from the mixed magnets in SolidPieces. Respect its shared limit.
func _caught_lab(p: SolidPieces.Piece) -> bool:
	var lab: Node = home.lab()
	if not is_instance_valid(lab) or not is_instance_valid(lab.forces) or not p.in_flight():
		return false
	for field: Dictionary in lab.forces.fields:
		if field.id != "metal" or field.owner == source or not is_instance_valid(field.target):
			continue
		var elapsed := float(duel.clock) - float(field.begin)
		if elapsed < 0.12 or elapsed > 1.14 or field.props.size() + int(field.get("caught_iron", 0)) >= int(lab.cfg.max_props):
			continue
		var centre: Vector3 = field.target.torso.global_position if field.follow else field.at
		if field.follow and (centre.distance_to(field.at) > float(lab.cfg.radius_m) or not sees(centre, field.at)):
			continue
		if p.pos.distance_to(centre) <= float(lab.cfg.radius_m) and sees(centre, p.pos):
			field.caught_iron = int(field.get("caught_iron", 0)) + 1
			caught_magnet(p, centre)
			return true
	return false


func _hit(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	if hit.get("fighter") != null:
		_pin(hit.fighter, hit.part, hit.at, hit.dir, k)
	else:
		Hand.release(self, hit.at + hit.normal * 0.14, p.mass_kg, Art.spent())
		cue("brand_clang", hit.at)


func wall() -> void:
	for foot: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		rack.append({"foot":foot, "at":foot + UP * 0.98})
	if not rack.is_empty():
		cue("brand_rack", rack[rack.size() >> 1].at)
	_next = float(cfg.arm_s)


func nova() -> void:
	_pending = true
	cue("hand_open", ev.tip)


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot, float(cfg.rune_m))
		cue("rune_carve", foot)


func raise() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		fist = {"foot":foot, "at":foot + UP * 0.67, "to":foot + UP * 0.67}
		_next = float(cfg.arm_s)
		cue("hand_close", foot)


func imbue() -> void:
	set_coat(_shed)
	cue("hand_close", ev.tip)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or not is_instance_valid(p):
		return
	coat = 0.0
	_answer = {"slot":h.caster_id, "at":p.global_position}
	note("shed", p.global_position)


func _sleeve() -> void:
	if coat > 0.0 and is_instance_valid(source.grabbed_by):
		var g: Variant = source.grabbed_by
		var holder: Fighter = g if g is Fighter else (g.f if g is Wizard else null)
		if is_instance_valid(holder) and holder.holding != null:
			coat = 0.0
			_answer = {"slot":holder.slot, "at":source.torso.global_position, "hand":holder.holding.side}
			note("burst_coat")
	if _answer.is_empty():
		return
	var contact := _answer
	_answer = {}
	if not source.alive:
		return
	for f: Fighter in others():
		if f.slot != contact.slot:
			continue
		var p := brushes(f, contact.at, float(cfg.parry_m))
		if p == null:
			continue
		if contact.has("hand") and f.arm.has(contact.hand):
			p = f.arm[contact.hand].fore
		if is_instance_valid(p) and sees(contact.at, p.global_position):
			_pin(f, p, p.global_position, contact.at.direction_to(p.global_position), 0.74)
			note("parried", p)
			return


func _pin(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, k: float) -> void:
	if not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing or DuelDodge.passing(f) or (not f is Creature and friend(f)):
		return
	if warded(f, dir, at, "metal"):
		return
	var first := not struck.has(f.get_instance_id())
	if not first and spec.form not in ["beam","burst"]:
		return
	var h := blow(f, p, at, dir, budget * k * float(cfg.hit_k), "metal")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"mark_motion", "metal")
	if spec.form in ["rune", "beam"] or k < 0.8 or p == f.torso or String(p.part_name).begins_with("head"):
		h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * sqrt(k))
	cue("brand_clang", h.point)
	splash(h.point, UP, 12, 2.7, 0.06, [Art.STEEL, Art.VIOLET, Art.BRASS], 0.73)
	if not first:
		if spec.form == "beam":
			var dv := float(cfg.recoil_mps) * k / Tuning.f("knockback.gain_hit")
			pay_off(f, dir, dv, Art.print_of(), "metal")
		return
	var normal := p.global_position.direction_to(h.point)
	if normal.is_zero_approx():
		normal = -dir
	var link := Lodged.new(f, p, h.point, normal)
	var q := {"link":link, "k":k, "until":age + Tuning.f("metal.lodge_s"), "at":h.point, "direction":dir,
		"start":age, "spin":{}, "spent":false, "located":false, "entry":Knockback.com_velocity(f).slide(UP)}
	slugs.append(q)
	note("lodged", p)
	var shove := float(cfg.recoil_mps) * clampf(sqrt(spec.power * k), 0.62, 1.09)
	pay_off(f, dir + UP * 0.21, shove / Tuning.f("knockback.gain_hit"), Art.print_of(), "metal")


func tear(q: Dictionary, dir: Vector3) -> void:
	var p: VoxelPart = q.link.part
	var f: Fighter = q.link.f
	var at: Vector3 = q.link.at()
	var n: Vector3 = q.link.out()
	var tangent := dir.slide(n).normalized()
	var edge: Vector3 = at + tangent * float(cfg.tear_offset_m)
	if (p.to_local(edge).abs() - p.half_ext).max(Vector3.ZERO).length() > 0.03:
		edge = at
	var h := blow(f, p, edge, -n, budget * float(cfg.tear_k) * float(q.k), "metal")
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"mark_motion", "metal")
	eats(h, float(cfg.tear_m) * sqrt(q.k))
	splash(edge, n, 13, 2.93, 0.053, [Art.VIOLET, Art.PEARL, Art.BRASS], 0.94)
	note("torn", p)


func _shed_slug(q: Dictionary, why: String) -> void:
	if not q.spin.is_empty():
		Swing.cancel(self, q)
	slugs.erase(q)
	note(why, q.at)
	if home.live() and not retired:
		Hand.release(self, q.at, float(cfg.iron_kg) * float(q.k), Art.spent())
		cue("brand_clang", q.at)


func _weigh(q: Dictionary, dt: float) -> void:
	var link: Lodged = q.link
	var f := link.f
	if not home.can_hit(f) or age >= q.until:
		_shed_slug(q, "spent_iron")
		return
	# On the first settled tick only, find the surviving lip of a fresh
	# crater. A cell that falls away later always takes the slug with it.
	if not link.holds() and not q.located and f is Creature and is_instance_valid(link.part) and not link.part.severed:
		var lip := Lodged.new(f, link.part, q.at, -q.direction)
		if lip.holds() and lip.at().distance_to(q.at) < 0.29:
			q.link = lip
			link = lip
	if not link.holds():
		_shed_slug(q, "lost")
		return
	q.located = age - q.start > 0.044
	q.at = link.at()
	var load_n := Tuning.f("metal.lodge_mass") * 9.81 * float(q.k) * float(home.room.yields(f))
	if not link.part.freeze:
		link.part.apply_central_force(Vector3.DOWN * load_n)
		told["weight_N"] = maxf(load_n, float(told.get("weight_N", 0.0)))
	if not q.spent and age - q.start >= float(cfg.ready_s):
		q.spent = true
		Swing.begin(self, q)
	if not q.spin.is_empty():
		Swing.step(self, q, dt)


func iron_sites(list: Array, ignore: Fighter) -> void:
	for q: Dictionary in slugs:
		if q.link.f != ignore and q.link.holds():
			list.append({"at":q.link.at(), "f":q.link.f})


func _posts() -> void:
	if age >= spec.duration_s:
		rack.clear()
		fist.clear()
		return
	if age < _next:
		return
	_next = age + float(cfg.rack_s)
	for q: Dictionary in rack.duplicate():
		for item: Array in near(q.at, float(cfg.gate_m)):
			if struck.has(item[0].get_instance_id()) or DuelDodge.passing(item[0]) or (not item[0] is Creature and friend(item[0])):
				continue
			var p: VoxelPart = item[2]
			_pin(item[0], p, p.global_position, flat_aim(), 0.86)
			rack.erase(q)
			break
	if fist.is_empty():
		return
	if fist.has("closing"):
		if age >= fist.closing:
			fist.clear()
		return
	for item: Array in near(fist.at, float(cfg.rod_m)):
		if DuelDodge.passing(item[0]) or (not item[0] is Creature and friend(item[0])):
			continue
		var p: VoxelPart = item[2]
		fist.to = p.global_position
		fist.closing = age + 0.21
		_pin(item[0], p, p.global_position, fist.at.direction_to(p.global_position), 0.93)
		break


func work(dt: float) -> void:
	if retired or not home.live() or not is_instance_valid(source):
		for q: Dictionary in slugs.duplicate():
			_shed_slug(q, "spent_iron")
		fist.clear()
		rack.clear()
		_answer.clear()
		coat = 0.0
		held = -1.0
		_pending = false
		return
	if thrown.any(func(p): return p.in_flight()):
		if age >= _probe:
			_targets = Iron.targets(self)
			_probe = age + float(cfg.probe_s)
		for p: SolidPieces.Piece in thrown:
			if not _caught_lab(p) and Iron.steer(self, p, _targets, dt, float(cfg.turn_deg_s)):
				told["bent"] = p.pos
	if _pending:
		_pending = false
		var at := source.torso.global_position
		for item: Array in near(at, float(cfg.nova_m)):
			var p: VoxelPart = item[2]
			_pin(item[0], p, p.global_position, at.direction_to(p.global_position), 0.74)
	ray = stream(dt)
	if not ray.is_empty() and age >= _next and _beam_n < int(cfg.beam_n) and ray.hit.get("fighter") != null:
		_next = age + float(cfg.beam_step_s)
		_beam_n += 1
		_pin(ray.hit.fighter, ray.hit.part, ray.hit.at, ray.dir, 1.0 / int(cfg.beam_n))
	if not rack.is_empty() or not fist.is_empty():
		_posts()
	var f := sprung(true)
	if f != null:
		var p := leg(f)
		var foot: Vector3 = trap.at
		trap.clear()
		if is_instance_valid(p) and sees(foot + UP * 0.054, p.global_position):
			_pin(f, p, p.global_position, UP, 1.0)
	_sleeve()
	for q: Dictionary in slugs.duplicate():
		_weigh(q, dt)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or school not in ["arcane","lightning"]:
		return
	for q: Dictionary in slugs.duplicate():
		var end: Vector3 = q.link.at() if q.link.holds() else q.at
		if at.distance_to(end) > r or not sees(at, end):
			continue
		if school == "lightning":
			_shed_slug(q, "unseated")
		else:
			q.spent = true
			Swing.cancel(self, q)
			note("severed", end)
	if school != "lightning":
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius and sees(at, p.pos) and not p.get_meta(&"lightning_bent", false):
			p.vel = p.vel.rotated(UP, float(cfg.deflect_rad))
			p.set_meta(&"lightning_bent", true)
			note("deflected", p.pos)
	for q: Dictionary in rack.duplicate():
		if at.distance_to(q.at) <= r and sees(at, q.at):
			rack.erase(q)
	if not trap.is_empty() and at.distance_to(trap.at) <= r:
		trap.clear()
	if not fist.is_empty() and at.distance_to(fist.at) <= r:
		fist.clear()
	if coat > 0.0 and at.distance_to(source.torso.global_position) <= r:
		coat = 0.0


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(at, trap.at, float(trap.r)):
		return trap.at
	for q: Dictionary in rack:
		if near_flat(at, q.foot, float(cfg.gate_m)):
			return q.foot
	if not fist.is_empty() and near_flat(at, fist.foot, float(cfg.rod_m)):
		return fist.foot
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if not slugs.is_empty():
		return [{"at":slugs[0].at, "c":Art.VIOLET, "e":1.56 if not slugs[0].spin.is_empty() else 0.77, "r":2.2}]
	if not fist.is_empty():
		return [{"at":fist.at, "c":Art.BRASS, "e":1.14, "r":2.57}]
	return []
