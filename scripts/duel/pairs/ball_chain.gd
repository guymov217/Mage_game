extends "res://scripts/duel/pairs/seedstone.gd"
## Earth then Life. A slack line is not a root. The weight slides, takes
## momentum from the next shove and can hit cover, but never deals a
## second body hit. A three-stone fan still has one control and one mass.
var chains := []
var sleepers := []
var _raised_at := Vector3.INF
var _rolled := 0.0
var _mass := 0.0


func start() -> void:
	_mass = Tuning.f("combo.ball_chain.mass_kg")
	super()


func busy() -> bool:
	return super() or not chains.is_empty() or not sleepers.is_empty() or _raised_at.is_finite()


func meet(hit: Dictionary, dir: Vector3, k: float) -> void:
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f):
		if knock(f, hit.part, hit.at, dir, k):
			buckle(f, hit.at, 1)
		return
	var at := ground(hit.at + (hit.get("n", hit.get("normal", UP)) as Vector3) * 0.25, 4.0)
	if at.is_finite():
		sleepers.append({"at": at, "end": age + 1.15})
		note("waiting", at)


func crossing(f: Fighter, foot: Vector3, rune_: bool) -> void:
	var p := ankle(f, foot)
	if p != null and knock(f, p, p.global_position, flat_aim() + UP * 0.17, 0.9):
		note("snare" if rune_ else "gate", f)
		buckle(f, foot, 1)


func burst() -> void:
	var origin := source.torso.global_position
	flash(feet_point(), flat_aim(), float(cfg.burst_m), true)
	var list := near(origin, float(cfg.burst_m))
	list.sort_custom(func(a, b): return a[1] < b[1])
	for q: Array in list:
		var d := origin.direction_to(q[2].global_position)
		if d.slide(UP).normalized().dot(flat_aim()) < cos(deg_to_rad(float(cfg.burst_deg))):
			continue
		if knock(q[0], q[2], q[2].global_position, d, 0.84):
			buckle(q[0], origin, 3)
			break


func nova() -> void:
	var at := feet_point()
	flash(at, flat_aim(), float(cfg.ring_m))
	for q: Array in near(at + UP * 0.8, float(cfg.ring_m)):
		if chains.size() >= int(cfg.capacity):
			break
		var way := ((q[2] as VoxelPart).global_position - at).slide(UP).normalized()
		if knock(q[0], q[2], q[2].global_position, way, 0.82):
			buckle(q[0], at, 1)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip, at + UP * 0.5):
		_raised_at = at
		cue("ground_crack", at)


func _heave() -> void:
	var at := _raised_at
	_raised_at = Vector3.INF
	flash(at, flat_aim(), float(cfg.raise_m))
	var list := near(at + UP * 0.69, float(cfg.raise_m))
	list.sort_custom(func(a, b): return a[1] < b[1])
	for q: Array in list:
		var p := ankle(q[0], at)
		if p == null:
			continue
		var way := (p.global_position - at).slide(UP).normalized() + UP * 0.23
		if knock(q[0], p, p.global_position, way, 0.96):
			buckle(q[0], at, 1)
			return
	sleepers.append({"at": at, "end": age + float(cfg.life_s)})


func imbue() -> void:
	super()
	# Close one ordinary cut, never an artery, a missing limb or this
	# cast's own blood debt. A closed wound does not refund blood.
	var worst: VoxelPart
	for p: VoxelPart in source.parts:
		if not is_instance_valid(p) or p.severed or p.missing or p.bleed <= 0.0 or p.artery > 0.0 or SpellHits.cauterized(p):
			continue
		if ev.blood_debt > 0.0 and p == casting_arm():
			continue
		if p.bleed <= float(cfg.heal_bleed) and (worst == null or p.bleed > worst.bleed):
			worst = p
	if worst != null and not preload("res://scripts/duel/pairs/life_suture.gd").extract(worst):
		worst.bleed = 0.0
		note("mended", worst)
		cue("root_creep", worst.global_position)


func buckle(f: Fighter, at: Vector3, count: int) -> void:
	if not eligible(f) or f.has_meta(&"ball_chain_owner") or Knockback.guarded(f) or f.in_air() or f.state != "stand":
		return
	var leg_ := ankle(f, at)
	if not is_instance_valid(leg_) or leg_.freeze or leg_.severed or leg_.missing:
		return
	if f is Creature and (home.room.yields(f) <= 0.0 or (f as Creature).reactor().guarded()):
		return
	var span := float(cfg.hold_s) * Tuning.f("combo.payload_share") * float(home.room.dazes(f))
	var base := ground(leg_.global_position, 3.8)
	if not base.is_finite() or span <= 0.0:
		return
	var dir := (at - base).slide(UP).normalized()
	if spec.form in ["bolt", "beam"] and not told.has("waiting"):
		dir = (ev.tip - base).slide(UP).normalized()
	if dir.is_zero_approx():
		dir = -flat_aim()
	var feet := []
	var radius := float(cfg.radius_m) * (0.72 if count == 3 else 1.0)
	for i in count:
		var step := dir.rotated(UP, (float(i) - (count - 1) * 0.5) * 0.87)
		var spot := ground(base + step * float(cfg.roll_m) + UP * 0.18)
		if spot.is_finite() and absf(spot.y - base.y) < 0.34 and sees(leg_.global_position, spot + UP * radius):
			feet.append(spot + UP * radius)
	if feet.is_empty() or not RuneTrap.claim_control(f, span):
		return
	var weights := []
	for place: Vector3 in feet:
		var p := _weight(place, radius, _mass / feet.size(), count > 1)
		weights.append({"p": p, "r": radius, "angle": 0.0, "trail": p.pos, "v": Vector3.ZERO})
	var chain := {"f": f, "leg": leg_, "weights": weights, "end": age + span, "chip": false}
	chains.append(chain)
	f.set_meta(&"ball_chain_owner", get_instance_id())
	note("bound", f)
	cue("root_grab", leg_.global_position)


func _weight(place: Vector3, radius: float, mass: float, salvage: bool) -> SolidPieces.Piece:
	# Reuse nearby fallen stones for the short fan when available. Do
	# not seize a live projectile or another caster's bound stone.
	if salvage:
		for old: SolidPieces.Piece in court.solid.pieces:
			if old.cls != "stone" or old.state != SolidPieces.REST or old.has_meta(&"ball_chain") or old.has_meta(&"unique_pair"):
				continue
			if old.fade_s <= 0.0 and old.heat <= 0.0 and old.pos.distance_to(place) < 0.43 and sees(place, old.pos + UP * 0.05):
				old.state = SolidPieces.GONE
				note("salvaged", old.pos)
				break
	var p := court.solid.spawn({"cast": cast_id, "school": "earth", "mat": "stone_pebble", "form": "bolt",
		"size_m": radius * 2.0, "mass_kg": mass, "cls": "stone", "caster": source, "pos": place,
		"vel": Vector3.ZERO, "can_sever": false, "clash": false, "draw_fly": false})
	p.state = SolidPieces.REST
	p.ground = true
	p.hits = p.bounces + 1
	p.set_meta(&"ball_chain", cast_id)
	return p


func free_life_bond(f: Fighter) -> bool:
	if not is_instance_valid(f) or f.get_meta(&"ball_chain_owner", 0) != get_instance_id():
		return false
	for chain: Dictionary in chains.duplicate():
		if is_instance_valid(chain.f) and chain.f == f:
			_release(chain, "rescued")
			return true
	return false


func _release(chain: Dictionary, why: String) -> void:
	chains.erase(chain)
	if is_instance_valid(chain.f) and chain.f.get_meta(&"ball_chain_owner", 0) == get_instance_id():
		var f: Fighter = chain.f
		f.remove_meta(&"ball_chain_owner")
	for w: Dictionary in chain.weights:
		var p: SolidPieces.Piece = w.p
		p.remove_meta(&"ball_chain")
		if p.state == SolidPieces.REST:
			p.rest_t = 0.0
			p.vel = Vector3.ZERO
			p.cubes = [VoxelShape.cube(Vector3.ZERO, float(w.r) * 1.58, Bloom.SHELL[1], 0.0)]
			SolidPieces.fit(p)
	if why != "gone" and is_instance_valid(chain.leg):
		cue("vine_snap", chain.leg.global_position)
		note(why, chain.leg.global_position)


func _tow(chain: Dictionary, dt: float) -> void:
	if not is_instance_valid(chain.f) or not is_instance_valid(chain.leg):
		_release(chain, "gone")
		return
	var f: Fighter = chain.f
	var limb: VoxelPart = chain.leg
	if not eligible(f) or limb.severed or limb.missing or limb.freeze \
			or f.get_meta(&"ball_chain_owner", 0) != get_instance_id() or age >= float(chain.end):
		_release(chain, "slipped")
		return
	for spot: Dictionary in limb.spots:
		if spot.kind == "fire" and spot.t > 0.0:
			_release(chain, "burned")
			return
	var dv := Vector3.ZERO
	var kg := maxf(1.0, Knockback.body_mass(f))
	for w: Dictionary in chain.weights:
		var p: SolidPieces.Piece = w.p
		if p.state != SolidPieces.REST or p.pos.distance_to(limb.global_position) > float(cfg.break_m) or not sees(p.pos, limb.global_position):
			_release(chain, "torn")
			return
		var gap := (limb.global_position - p.pos).slide(UP)
		var axis := gap.normalized()
		var v: Vector3 = w.v
		var slack := float(cfg.slack_m) * (0.72 if chain.weights.size() > 1 else 1.0)
		if gap.length() > slack:
			var draw := maxf(0.0, (f.torso.linear_velocity - v).dot(axis))
			var force := float(cfg.tension) * (gap.length() - slack) + float(cfg.damping) * draw
			# Cancel separating speed along the cord using the reduced mass.
			# A soft spring takes up the residual slack. Tangential motion stays free.
			var share_ := 1.0 / float(chain.weights.size())
			var reduced := p.mass_kg * kg / (p.mass_kg + kg)
			var impulse := axis * minf(force * dt * share_ + draw * reduced,
				kg * float(cfg.max_brake_mps2) * dt * share_)
			v += impulse / p.mass_kg
			dv -= impulse / kg
		v = v.move_toward(Vector3.ZERO, float(cfg.friction) * dt).limit_length(float(cfg.max_mps))
		var next := p.pos + v * dt
		if v.length() > 0.02:
			var q := PhysicsRayQueryParameters3D.create(p.pos, next + v.normalized() * float(w.r), MASK)
			var obstacle := get_world_3d().direct_space_state.intersect_ray(q)
			if not obstacle.is_empty():
				var b := SolidPieces.breakable_of(obstacle.collider)
				if not chain.chip and is_instance_valid(b) and v.length() >= float(cfg.chip_mps):
					chain.chip = true
					b.note(obstacle.position, minf(float(cfg.chip_J), p.mass_kg * v.length()), v.normalized())
					note("chipped", b)
				v = v.bounce(obstacle.normal) * 0.31
			else:
				var ground_ := ground(next, 0.94)
				if not ground_.is_finite() or absf(ground_.y + float(w.r) - p.pos.y) > 0.27:
					_release(chain, "torn")
					return
				p.prev = p.pos
				p.pos = ground_ + UP * float(w.r)
				var dist := p.prev.distance_to(p.pos)
				_rolled += dist
				w.angle += dist / float(w.r)
				if p.pos.distance_squared_to(w.trail) > 0.045:
					home.scar.mark(ground_, 0.19, "soil")
					w.trail = p.pos
					note("groove", _rolled)
		w.v = v
	if f.state == "stand":
		f.slow(dt * 2.5, float(cfg.slow_k))
	dv = dv.limit_length(float(cfg.max_brake_mps2) * dt) * clampf(float(home.room.yields(f)), 0.0, 1.0)
	if dv.length_squared() > 0.000001:
		for part: VoxelPart in f.parts:
			if is_instance_valid(part) and not part.freeze and not part.severed and not part.missing:
				part.apply_central_impulse(dv * part.mass)
		if not told.has("taut"):
			note("taut", f)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	if _raised_at.is_finite() and age >= float(cfg.windup_s):
		_heave()
	for e: Dictionary in sleepers.duplicate():
		if age >= float(e.end):
			sleepers.erase(e)
			continue
		for f: Fighter in others():
			if eligible(f) and not f.in_air() and flat_gap(f, e.at) <= float(cfg.gate_m) and sees(e.at + UP * 0.36, skin_at(f, e.at)):
				sleepers.erase(e)
				crossing(f, e.at, false)
				break
	for chain: Dictionary in chains.duplicate():
		_tow(chain, dt)


func blade(a: Vector3, b: Vector3, r: float) -> void:
	for chain: Dictionary in chains.duplicate():
		if not is_instance_valid(chain.leg):
			continue
		for w: Dictionary in chain.weights:
			var gap := Geometry3D.get_closest_points_between_segments(a, b, w.p.pos, chain.leg.global_position)
			if gap[0].distance_to(gap[1]) <= r + 0.064:
				_release(chain, "cut")
				break


func flame(at: Vector3, r: float) -> void:
	super(at, r)
	if _raised_at.is_finite() and _raised_at.distance_to(at) <= r:
		_raised_at = Vector3.INF
	for e: Dictionary in sleepers.duplicate():
		if at.distance_to(e.at) <= r:
			sleepers.erase(e)
	for chain: Dictionary in chains.duplicate():
		if not is_instance_valid(chain.leg):
			continue
		for w: Dictionary in chain.weights:
			if at.distance_to(Geometry3D.get_closest_point_to_segment(at, w.p.pos, chain.leg.global_position)) <= r:
				_release(chain, "burned")
				break


func retire() -> void:
	super()
	_raised_at = Vector3.INF
	sleepers.clear()
	for chain: Dictionary in chains.duplicate():
		_release(chain, "gone")


func _exit_tree() -> void:
	for chain: Dictionary in chains.duplicate():
		_release(chain, "gone")
	super()


func paint(out: Array) -> void:
	super(out)
	Bloom.fetters(self, out)
