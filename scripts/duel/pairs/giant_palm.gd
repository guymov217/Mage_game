extends "res://scripts/duel/pairs/measured_cast.gd"
## Short fingers release a fastening. Long ones carry real loose mass and
## let it fall on a fixed spot. No player is moved with that cargo.
const Ballast := preload("res://scripts/duel/pairs/palm_ballast.gd")
const Print := preload("res://scripts/duel/pairs/palm_print.gd")
var bundles := []
var landed_on := {}
var watch: SolidPieces


func release_look() -> Dictionary:
	return Print.release()


func _send(dir: Vector3, part: float) -> void:
	var lens := {"r":float(cfg.bolt_m) * at_range(0.0)}
	var p := throw_body("telekinesis", budget * part, _arrive, _fly.bind(lens), ev.tip, dir, float(cfg.speed_mps))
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
	return Print.flight(t, lens.r, quiet)


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not _original_body(p) or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	level = float(p.get_meta(&"measure_k"))
	if is_instance_valid(hit.get("fighter")):
		_impact(hit.fighter, hit.part, hit.at, hit.dir, 0.58 if spec.form == "burst" else 1.0, false)
	else:
		_stamp(hit.at, hit.dir, level)
		if level > 1.0:
			_lift(hit.at + hit.normal * 0.11, level)


func _stamp(at: Vector3, d: Vector3, k: float) -> void:
	if pops.size() < 7:
		pops.append({"at":at, "k":k, "born":age,"way":d})
	splash(at, UP, 7, 1.7, 0.046, Print.INK, 0.77)
	cue("hand_open", at)


func _stage(q: Dictionary) -> void:
	q.measure = ratio(0.0 if spec.form in ["rune", "nova"] else 1.0)
	if spec.form == "imbue":
		q.measure = mantle_k
	q.radius = q.r


func _sweep(q: Dictionary) -> void:
	# These palms arrive already at their prescribed size, including the
	# tiny pickpockets. No need to wait for a globe to fill.
	for f: Fighter in others():
		if not eligible(f, q.single) or struck.has(f.get_instance_id()) or flat_gap(f, q.at) > float(q.r):
			continue
		if spec.form == "rune" and not afloat(f).is_empty():
			continue
		var eye: Vector3 = q.at + UP * (0.34 if spec.form == "rune" else 0.75)
		var p := brushes(f, eye, float(q.r) + 1.1) if f is Creature else (leg(f) if spec.form == "rune" else f.torso)
		if not is_instance_valid(p):
			continue
		var at := p.to_global(p.to_local(eye).clamp(-p.half_ext, p.half_ext)) if f is Creature else p.global_position
		if absf(at.y - q.at.y) > 2.9 or not sees(eye, at):
			continue
		level = q.measure
		_impact(f, p, at, at - source.torso.global_position, q.k, false)


func _impact(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, frac: float, _frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter != f or p.severed or p.missing:
		return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f, d, at, "telekinesis"):
		return false
	var strength := clampf(frac * load_k(level), 0.21, 1.0)
	var fastening := Ballast.fastening(self, f, at) if level <= 1.0 else {}
	var cells: int = (f as Creature).visual.cell_count() if trial_id <= 0 and f is Creature else 0
	var h := blow(f, p, at, d, budget * float(cfg.impact) * strength, "telekinesis")
	if h == null:
		return false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"mark_motion", "size")
	eats(h, float(cfg.pit_m) * clampf(sqrt(spec.power * strength), 0.69, 1.0))
	var flat := d.slide(UP).normalized()
	if flat.is_zero_approx():
		flat = flat_aim()
	var push := minf(Tuning.f("combo.max_push"), float(cfg.push_mps) * sqrt(strength))
	_measure_hits.watch(h, f, p, cells, self, {"upon_receipt":true, "at":at, "d":d, "k":level, "flat":flat, "push":push, "fastening":fastening})
	return true


func _finish_measures() -> void:
	for q: Dictionary in _measure_hits.take(self):
		if not BodyStep.hostile(self, q.f) or not eligible(q.f):
			continue
		var id: int = q.f.get_instance_id()
		if q.has("ballast"):
			_stamp(q.at, Vector3.DOWN, q.k)
			note("ballast", id)
			pay_off(q.f, q.drop_way, q.ballast, Print.pay(), "size")
			continue
		note("pressure", id)
		note("scale_hit", q.k)
		if spec.form == "imbue":
			note("returned", id)
		_stamp(q.at, q.d, q.k)
		if q.k <= 1.0:
			Ballast.pinch(self, q.f, q.fastening, q.flat)
		elif spec.form not in ["wall","raise","imbue"]:
			_lift(q.at, q.k)
		pay_off(q.f, q.flat, float(q.push) / maxf(0.1, Tuning.f("knockback.gain_hit")), Print.pay(), "size")


func setup_site(q: Dictionary) -> void:
	if spec.form in ["wall", "raise"] and float(q.measure) > 1.0:
		_lift(q.at + UP * 0.31, q.measure)


func world_contact(at: Vector3, _prop: Breakable, k: float) -> void:
	if struck.is_empty() and k > 1.0:
		_lift(at, k)


func _lift(at: Vector3, k: float) -> void:
	if bundles.size() >= int(cfg.wall_n):
		return
	var spot := ground(at)
	if not spot.is_finite():
		return
	var high := spot + UP * (1.68 if spec.form == "wall" else float(cfg.lift_m))
	if not sees(spot + UP * 0.08, high):
		return
	var piece := Ballast.select(self, at, high, k)
	if piece.is_empty():
		note("empty")
		return
	var hang := float(cfg.hang_s)
	if spec.form in ["raise", "wall"]:
		hang += 0.47 if spec.form == "raise" else 0.73
	var q := {"obj":piece, "start":piece.at,"pos":piece.at,"peak":high,"spot":spot,"born":age,
		"up":age + float(cfg.lift_s),"tip":age + float(cfg.lift_s) + hang,"k":k}
	bundles.append(q)
	note("hoisted", piece.kg)
	if spec.form == "wall":
		_listen()


func _let_go(q: Dictionary) -> void:
	bundles.erase(q)
	Ballast.Cargo.drop(self, q.obj, q.pos)


# Keep the load on the locked vertical path. At contact the outward
# component of recoil belongs to the struck side of that path. A
# dead-centre landing follows the cast instead of map north. Save
# that direction before he moves, without tilting the actual wound.
func _drop_way(part: VoxelPart, spot: Vector3) -> Vector3:
	if not is_instance_valid(part) or not spot.is_finite():
		return Vector3.ZERO
	var offset := (part.global_position - spot).slide(UP)
	if not offset.is_finite() or offset.length_squared() < 0.01:
		var aim := ev.aim_dir.slide(UP) if is_instance_valid(ev) else Vector3.ZERO
		if not aim.is_finite() or aim.is_zero_approx():
			if is_instance_valid(source) and is_instance_valid(source.torso):
				aim = (spot - source.torso.global_position).slide(UP)
		if not aim.is_finite() or aim.is_zero_approx():
			aim = part.global_basis.z.slide(UP)
		if not aim.is_finite() or aim.is_zero_approx():
			aim = part.global_basis.x.slide(UP)
		if not aim.is_finite() or aim.is_zero_approx():
			return Vector3.ZERO
		offset = aim.normalized() * 0.1
	return (Vector3.DOWN * float(cfg.lift_m) + offset.limit_length(float(cfg.impact_m))).normalized()


func _falling(q: Dictionary, next: Vector3) -> void:
	var radius := float(cfg.impact_m)
	for f: Fighter in others():
		if not eligible(f) or landed_on.has(f.get_instance_id()) or flat_gap(f, q.spot) > radius:
			continue
		var p := brushes(f, next, radius) if f is Creature else f.torso
		if not is_instance_valid(p):
			continue
		var here := p.to_global(p.to_local(next).clamp(-p.half_ext, p.half_ext))
		if here.distance_to(next) > radius or not sees(q.peak, here):
			continue
		var drop_way := _drop_way(p, q.spot)
		if drop_way.is_zero_approx():
			continue
		landed_on[f.get_instance_id()] = true
		if not warded(f, Vector3.DOWN, here, "telekinesis"):
			var allowance := budget * minf(0.4, 0.1 + float(q.obj.kg) * 0.031)
			var cells: int = (f as Creature).visual.cell_count() if trial_id <= 0 and f is Creature else 0
			var h := blow(f, p, here, Vector3.DOWN, allowance, "telekinesis")
			if h != null:
				h.set_meta(&"school_trial", true)
				h.set_meta(&"mark_motion", "size")
				h.set_meta(&"bone_safe", true)
				eats(h, 0.044)
				_measure_hits.watch(h, f, p, cells, self, {"upon_receipt":true,
					"ballast":minf(1.21, allowance * 0.09), "drop_way":drop_way, "at":here, "k":q.k})
		_let_go(q)
		return


func upkeep(_dt: float) -> void:
	for q: Dictionary in bundles.duplicate():
		var up := smoothstep(q.born, q.up, age)
		var down := clampf((age - float(q.tip)) / float(cfg.drop_s), 0.0, 1.0)
		var next: Vector3 = q.start.lerp(q.peak, up).lerp(q.spot + UP * 0.13, down * down)
		if not q.pos.is_equal_approx(next) and not sees(q.pos, next):
			_let_go(q)
			continue
		q.pos = next
		if down > 0.0:
			_falling(q, next)
		if down >= 1.0 and q in bundles:
			_stamp(next, Vector3.DOWN, q.k)
			_let_go(q)


func _listen() -> void:
	if not is_instance_valid(watch):
		watch = court.solid
		watch.blade_walls.append(self)


func imbue() -> void:
	super()
	_listen()


func crossing(_start: Vector3, _motion: Vector3, _kind: String, _reach := 0.0) -> Dictionary:
	return {}


func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if retired or p.energy or p.caster == source or motion.is_zero_approx() or not is_instance_valid(source) or not source.alive:
		return {}
	if p.state != SolidPieces.FLY or p.contacts > 0 or p.ward_hit or p.mass_kg <= 0.0 or p.has_meta(&"catcher_hold") or p.has_meta(&"water_globe"):
		return {}
	if is_instance_valid(p.caster) and not BodyStep.hostile(self, p.caster):
		return {}
	var best := {}
	var centres := [{"pos":source.torso.global_position}] if coat > 0.0 else bundles
	for q: Dictionary in centres:
		if q.has("up") and (age < float(q.up) or age > float(q.tip)):
			continue
		var offset: Vector3 = p.pos - q.pos
		var r := p.radius + (float(cfg.grab_m) if coat > 0.0 else 0.49)
		var dot := offset.dot(motion)
		var sq := motion.length_squared()
		var disc := dot * dot - sq * (offset.length_squared() - r * r)
		if disc < 0.0 or dot >= 0.0:
			continue
		var u := (-dot - sqrt(disc)) / sq
		var at := p.pos + motion * u
		if u >= 0.0 and u <= 1.0 and u < float(best.get("fraction", 2.0)) and sees(q.pos, at):
			best = {"curtain":self,"fraction":u,"at":at,"q":q}
	return best


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if is_instance_valid(p.caster) and not BodyStep.hostile(self, p.caster):
		return false
	if retired or (coat <= 0.0 and cut.q not in bundles):
		return false
	var n := -p.vel.normalized()
	if coat > 0.0:
		coat = 0.0
		note("shed")
		# The defensive hand leaves the original object at the wearer's
		# feet. It cannot carry its old callback into the next bounce.
		p.pos = cut.at
		p.prev = p.pos
		# Catching it is its first contact. A later harmless bounce
		# must not masquerade as a fresh Bolt on the floor.
		p.contacts += 1
		p.hit_age = p.age
		watch.stats.contacts += 1
		p.state = SolidPieces.LOOSE
		p.vel = Vector3.DOWN * 0.52
		p.g = SolidPieces.rf("fly.gravity")
		p.g_after = 0.0
		p.drag = 0.0
		p.clash = false
		p.ground = false
		p.can_sever = false
		p.on_contact = Callable()
		p.hits = p.bounces + 1
		p.heat = 0.0
		p.wet = 0.0
		p.charge = 0.0
		p.outcome = "dropped"
		if p.has_meta(&"mix"):
			p.remove_meta(&"mix")
	else:
		_let_go(cut.q)
		watch.cut_at_curtain(p, cut.at, n)
	_stamp(cut.at, n, 1.34)
	note("caught_throw", p.id)
	return true


func arcane(at: Vector3, r: float) -> void:
	disperse(at, r)
	reverse_at(at, r)


func reverse_at(at: Vector3, r: float) -> void:
	for q: Dictionary in bundles.duplicate():
		if q.pos.distance_to(at) <= r + 0.36:
			_let_go(q)
			note("released")


func extra() -> bool:
	return not bundles.is_empty()


func stop_all() -> void:
	if is_instance_valid(watch):
		watch.blade_walls.erase(self)
	for q: Dictionary in bundles.duplicate():
		_let_go(q)


func paint(out: Array) -> void:
	Print.paint(self, out)
