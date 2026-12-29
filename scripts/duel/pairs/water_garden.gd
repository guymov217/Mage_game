extends "res://scripts/duel/pairs/pair_forms.gd"
## Shared water transport. The wet cells belong to this cast, so both orders
## spend a single zone slot. A trace ends at cover, never across a dry step.
const Bed := preload("res://scripts/duel/pairs/redwater_pool.gd")
const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
const Rain := preload("res://scripts/duel/pairs/drizzle_rain.gd")
const Art := preload("res://scripts/duel/pairs/water_garden_art.gd")
var pool: Bed
var jet := {}
var banks := []
var wakes := []
var motes := []
var renew := {}
var tended := {}
var knots := {}
var rooted := {}
var reply := {}
var plant := Vector3.INF
var planted_at := 0.0
var rim := Vector3.INF
var fed_until := 0.0
var _next := 0.0
var _pour_due := 0.0
var _last := Vector3.INF
var _armed := false
var _flow := false
var _seed := false


func start() -> void:
	lasting = true
	_seed = spec.subject == "life"
	pool = Bed.new(self, float(cfg.spread_mps))
	super()


func _shot(draw: Callable) -> void:
	var p := throw_body(spec.subject, budget, _land, draw, ev.tip, ev.aim_dir, float(cfg.speed_mps))
	if p != null:
		p.g = 0.0
		p.kind = "blunt"
		p.can_sever = false
		p.hits = p.bounces + 1


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f):
		if not _touch(f, hit.part, hit.at, hit.dir):
			return
		if not _seed and Suture.friendly(self, f):
			return
	var at: Vector3 = hit.at + hit.normal * 0.1
	var foot := ground(at)
	if foot.is_finite() and sees(at, foot + UP * 0.1):
		basin(foot, float(cfg.bolt_m))
	splash(hit.at, hit.normal, 13, 2.2, 0.08, Art.PETAL if _seed else Art.SURF, 0.22, 0.8)


func _touch(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3) -> bool:
	if not home.can_hit(f) or not is_instance_valid(p) or p.missing or p.severed:
		return false
	if Suture.friendly(self, f):
		friend_contact(f, at)
		return true
	var id := f.get_instance_id()
	if DuelDodge.passing(f) or blocked.has(id):
		return false
	if struck.has(id):
		return true
	var dir := flat_aim() if d.is_zero_approx() else d.normalized()
	if warded(f, dir, at, spec.subject):
		return false
	var h := blow(f, p, at, dir, budget * float(cfg.hit_k), spec.subject)
	if h == null:
		return false
	h.wet = float(cfg.wet)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	eats(h, float(cfg.groove_m) * clampf(sqrt(spec.power), 0.74, 1.0))
	var flat := dir.slide(UP).normalized()
	var speed := float(cfg.recoil_mps) * clampf(sqrt(spec.power), 0.82, 1.0)
	pay_off(f, flat if not flat.is_zero_approx() else flat_aim(), speed / maxf(0.1, Tuning.f("knockback.gain_hit")), Art.fleck(_seed), spec.subject)
	_wet_part(f, p)
	note("soaked", f)
	return true


func _wet_part(f: Fighter, p: VoxelPart) -> void:
	if not is_instance_valid(p) or p.missing or p.severed:
		return
	var water := float(cfg.wet)
	if is_instance_valid(Matter.current):
		var need := water - float(Matter.current.read(p).wet)
		if need > 0.0:
			Matter.current.wet_part(p, need)
	if not f is Creature:
		ClothLayer.soak(f, p, p.global_position, water)


func friend_contact(_f: Fighter, _at: Vector3) -> void: pass
func on_water(_f: Fighter, _at: Vector3) -> void: pass
func special(_dt: float) -> void: pass
func shedding(_request: Dictionary) -> void: pass


func mend(f: Fighter, at: Vector3) -> bool:
	if preload("res://scripts/duel/pairs/false_target.gd").spend(f,at):
		note("decoy",f)
		return true
	var cuts := Suture.wounds(f, at)
	for p: VoxelPart in cuts:
		if not SpellHits.cauterized(p) and Suture.close(p):
			motes.append({"p": p, "born": age})
			note("mended", int(told.get("mended", 0)) + 1)
			cue("bubble_pop", p.global_position)
			return true
	return false


func snag(f: Fighter, at: Vector3, slow: float, seconds: float) -> void:
	var id := f.get_instance_id()
	if rooted.has(id) or Knockback.guarded(f) or DuelDodge.passing(f) or home.room.yields(f) <= 0.0:
		return
	if f is Creature and ((f as Creature).boss or (f as Creature).reactor().guarded()):
		return
	var time := seconds * float(home.room.dazes(f))
	if time <= 0.0:
		return
	rooted[id] = true
	var g := hold(f, at, time, {"colors": Art.PETAL if _seed else Art.ROOT,
		"width_m": 0.035 if _seed else 0.058, "strands": 2, "turns": 1.41, "slow": slow})
	if is_instance_valid(g):
		knots[id] = g
		note("weed" if _seed else "twined", f)
		cue("hand_out", at)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0:
		return
	coat = 0.0
	reply = coat_hit(h, p.global_position) if h != null else coat_grab(source.grabbed_by, p.global_position)
	note("shed")


func basin(at: Vector3, radius: float) -> void:
	if not at.is_finite() or (ice != null and ice.has(at)):
		return
	pool.splash(at, radius)
	if not _seed:
		rim = at
	wakes.append({"at": at, "r": radius, "born": age})
	cue("bubble_in", at)


func spring(at: Vector3) -> void:
	if at.is_finite() and sees(ev.tip, at + UP * 0.26):
		plant = at
		planted_at = age
		fed_until = age + float(cfg.feed_s)
		basin(at, float(cfg.raise_m))


func fence() -> void:
	for at: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		if sees(ev.tip, at + UP * 0.96):
			banks.append(at)


func _curtain() -> void:
	if banks.is_empty() or age < float(cfg.arm_s):
		return
	if age >= float(cfg.wall_s):
		banks.clear()
		return
	for foot: Vector3 in banks:
		if not _armed:
			var offset := Vector3.ZERO if _seed else flat_aim() * 0.39
			var spot := ground(foot + offset + UP * 0.14)
			if spot.is_finite() and sees(foot + UP * 0.18, spot + UP * 0.18):
				pool.splash(spot, float(cfg.wall_m))
		for q: Array in near(foot + UP, float(cfg.wall_m), true):
			var f: Fighter = q[0]
			if Suture.friendly(self, f):
				friend_contact(f, foot + UP)
			elif not struck.has(f.get_instance_id()):
				_touch(f, q[2], skin_at(f, foot + UP), flat_aim())
	_armed = true


func rain(fan: bool) -> void:
	var mid := source.torso.global_position
	var r := float(cfg.burst_m if fan else cfg.nova_m)
	for q: Array in near(mid, r, not fan):
		var f: Fighter = q[0]
		var skin := skin_at(f, mid)
		var dir := mid.direction_to(skin)
		if fan and dir.slide(UP).normalized().dot(flat_aim()) < cos(deg_to_rad(float(cfg.fan_deg))):
			continue
		if _touch(f, q[2], skin, dir) and not Suture.friendly(self, f):
			var foot := ground(skin)
			if foot.is_finite() and sees(skin, foot + UP * 0.1):
				pool.splash(foot, float(cfg.edge_m))
	wakes.append({"at": feet_point(), "r": r, "born": age, "fan": fan, "rain": not fan})
	cue("rain_blown" if fan else "rain_fall", mid)


func _line(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or age < _pour_due:
		return
	_pour_due = age + float(cfg.beam_s)
	var hit: Dictionary = jet.hit
	var at: Vector3 = jet.to
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f):
		if not _touch(f, hit.part, at, jet.dir) or (not _seed and Suture.friendly(self, f)):
			return
	var foot := ground(at + (hit.get("normal", UP) as Vector3) * 0.12)
	if not foot.is_finite() or not sees(at + UP * 0.07, foot + UP * 0.1):
		return
	if not _flow:
		_flow = true
		pool.splash(foot, float(cfg.edge_m))
	if _seed and _last.is_finite() and _last.distance_to(foot) < 1.4 and _last.distance_to(foot) >= 0.12:
		pool.draw_segment(_last, foot)
	elif not _last.is_finite() or _last.distance_to(foot) > 0.3:
		pool.splash(foot, float(cfg.jet_m))
	_last = foot


func _rune() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip, at + UP * 0.13):
		set_trap(at, float(cfg.rune_m))
		cue("rune_carve", at)


func _trip() -> void:
	var f := sprung(true)
	if f == null and _seed and age >= float(trap.arm) and not source.in_air() and near_flat(trap.at, feet_point(), float(trap.r)):
		f = source
		note("sprung", source)
	if f == null or not sees(trap.at + UP * 0.24, skin_at(f, trap.at + UP * 0.24)):
		return
	var foot: Vector3 = trap.at
	trap.clear()
	basin(foot, float(cfg.rune_m) + 0.34)
	var p := brushes(f, foot + UP * 0.6, float(cfg.rune_m) + 0.58)
	if p != null:
		_touch(f, p, p.global_position, (p.global_position - foot).slide(UP))


func _roots() -> void:
	for id: int in knots.keys():
		var g: Grip = knots[id] if is_instance_valid(knots[id]) else null
		if g == null or g.done:
			knots.erase(id)
		elif not is_instance_valid(g.f) or not pool.feet_in(g.f, pool.cells):
			g.release("dry")
			knots.erase(id)
	if pool.cells.is_empty():
		return
	for f: Fighter in Growth.bodies():
		if not home.can_hit(f) or not pool.feet_in(f, pool.cells):
			continue
		var p := leg(f)
		if not is_instance_valid(p):
			continue
		var at := p.global_position
		var soles := pool.under(f)
		if not soles.is_empty():
			at = pool.place(soles[0])
		else:
			at = Vector3(f.torso.global_position.x, f.ground_level, f.torso.global_position.z)
		if not Suture.friendly(self, f):
			var d := (at - ev.tip).slide(UP)
			if not _touch(f, p, p.global_position, d):
				continue
			if float(renew.get(f.get_instance_id(), 0.0)) <= age:
				_wet_part(f, p)
				renew[f.get_instance_id()] = age + float(cfg.renew_s)
		on_water(f, at)


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	for p: SolidPieces.Piece in thrown:
		# Friendly interception looks ahead past the current physics step.
		# Let the solid hit cover first, just as the fire seeds do.
		if not p.in_flight() or not sees(p.pos, p.pos + p.vel * get_physics_process_delta_time() * 2.5):
			continue
		var hit := meet_friend(p)
		if not hit.is_empty():
			_land(p, hit)
	if held >= 0.0:
		_line(dt)
	if not trap.is_empty():
		_trip()
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_shed(null, source.torso)
	if not reply.is_empty():
		shedding(reply)
		reply.clear()
	pool.grow(dt)
	special(dt)
	if age >= _next:
		_next = age + float(cfg.probe_s)
		_curtain()
		for k: Vector2i in pool.cells.keys():
			var cell: Dictionary = pool.cells[k]
			var limit := float(cfg.life_s) * (0.82 + 0.18 * rnd(int(cell.n), 2))
			if not _seed and rim.is_finite():
				var gap := pool.place(k).distance_to(rim)
				limit *= 1.0 - 0.37 * clampf(gap / float(cfg.raise_m), 0.0, 1.0)
			if plant.is_finite() and age < fed_until:
				cell.t = 0.0
			if float(cell.t) >= limit:
				pool.cells.erase(k)
		_roots()
		if plant.is_finite() and not pool.has(plant):
			plant = Vector3.INF
	wakes = wakes.filter(func(q): return age - float(q.born) < 0.61)
	motes = motes.filter(func(q): return age - float(q.born) < 0.76 and is_instance_valid(q.p))


func wet_at(at: Vector3) -> bool:
	return not retired and pool.has(at)


func conduct(at: Vector3, r: float, seat: int) -> void:
	if not retired:
		pool.charge(at, r, seat)


func cold(at: Vector3, r: float) -> void:
	if retired:
		return
	pool.freeze(at, r)
	if ice != null:
		for g in knots.values():
			if is_instance_valid(g) and not g.done and ice.has(g.anchor):
				g.release("snap")
				note("snapped")
		if plant.is_finite() and ice.has(plant):
			plant = Vector3.INF


func flame(at: Vector3, r: float) -> void:
	if retired:
		return
	melt(at, r)
	for pt: Vector3 in banks.duplicate():
		var p := Geometry3D.get_closest_point_to_segment(at, pt, pt + UP * float(cfg.height_m))
		if p.distance_to(at) <= r and sees(at, p):
			banks.erase(pt)
	if not pool.around(at, r).is_empty():
		if _seed:
			pool.dry(at, r)
		else:
			var patch := pool.network(at, r, float(cfg.chain_m))
			if not patch.is_empty():
				pool.pours.clear()
				for k: Vector2i in patch:
					pool.cells.erase(k)
				note("dried", patch.size())
				cue("steam_hiss", at)
		if plant.is_finite() and not pool.has(plant):
			plant = Vector3.INF
		for g in knots.values():
			if is_instance_valid(g) and not g.done and not pool.has(g.anchor):
				g.release("burnt")


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(at, trap.at, float(trap.r)):
		return trap.at
	return pool.near(at, 0.55)


func busy() -> bool:
	return not banks.is_empty() or not pool.empty() or not wakes.is_empty() or not motes.is_empty() or not reply.is_empty() or not knots.is_empty()


func retire() -> void:
	retired = true
	held = -1.0
	coat = 0.0
	wakes.clear()
	banks.clear()
	motes.clear()
	trap.clear()
	jet.clear()
	reply.clear()
	plant = Vector3.INF
	pool.clear()
	for g in knots.values():
		if is_instance_valid(g) and not g.done:
			g.release("retired")
	knots.clear()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
	if ice != null:
		ice.let_go()
