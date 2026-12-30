extends "res://scripts/duel/pairs/pair_forms.gd"
## Gravity then Space. The shadow stays where it was drawn. Every pass
## translates the same body and carries its downward speed into the next.
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const Art := preload("res://scripts/duel/pairs/freefall_art.gd")
const FIRST := &"freefall_first"
const COUNT := &"freefall_passes"
var wells := []
var falling := []
var jet := {}
var height := 0.0
var delay := 0.0
var _next := 0.0
var _tried := {}
var _answer := -1


func start() -> void:
	height = Tuning.f("space.drop_height_m")
	delay = Tuning.f("combo.gravity_drop_delay_s")
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.SLATE, "sparks": [Art.MINT, Art.JADE], "light": Art.JADE, "n": 13}


func busy() -> bool:
	return not wells.is_empty() or not falling.is_empty() or _answer >= 0


func _mark(at: Vector3, radius: float, k: float, span: float) -> void:
	if not at.is_finite() or not sees(at + UP * 0.12, at + UP * (height + 0.16)):
		return
	lasting = true
	wells.append({"at": at, "r": radius, "k": k, "born": age, "due": age + delay,
		"end": age + delay + span, "open": false, "soft": false, "rock": 0, "next": age + delay})
	if wells.size() == 1:
		cue("charge_hum_rise", at)
	note("marker", at)


func bolt() -> void:
	_mark(spot_ahead(), float(cfg.bolt_m), 1.0, float(cfg.open_s))


func burst() -> void:
	var middle := feet_point() + flat_aim() * float(cfg.ring_m)
	for i in [0, -1, 1]:
		var p := ground(middle + flat_aim().cross(UP) * (float(cfg.fan_m) * i))
		if p.is_finite() and sees(ev.tip, p + UP * 0.1):
			_mark(p, float(cfg.burst_m), 0.59, float(cfg.open_s))


func nova() -> void:
	for p: Vector3 in ring(int(cfg.ring_n), float(cfg.ring_m)):
		_mark(p, float(cfg.nova_m), 0.69, float(cfg.open_s))


func wall() -> void:
	var centre := spot_ahead()
	for p: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		if centre.is_finite() and sees(centre + UP * 0.15, p + UP * 0.15):
			_mark(p, float(cfg.wall_m), 0.77, spec.duration_s)


func beam() -> void:
	super()
	cue("prism_ray", ev.tip)


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		cue("rune_carve", spot)


func raise() -> void:
	_mark(spot_ahead(), float(cfg.raise_m), 0.79, spec.duration_s)


func imbue() -> void:
	set_coat(func(h: HitEvent, p: VoxelPart) -> void:
		if not retired and coat > 0.0:
			coat = 0.0
			_answer = h.caster_id
			note("shed", p))
	cue("charge_hum_rise", ev.tip)


func _write(dt: float) -> void:
	if _answer >= 0:
		for f: Fighter in others():
			if f.slot == _answer and flat_gap(f, feet_point()) < float(cfg.coat_m) and sees(source.torso.global_position, f.torso.global_position):
				_mark(ground(f.torso.global_position), float(cfg.bolt_m), 0.65, float(cfg.open_s))
				break
		_answer = -1
	if not trap.is_empty() and sprung() != null:
		_mark(trap.at, float(trap.r), 0.79, float(cfg.open_s))
		trap.clear()
	jet = stream(dt)
	if not jet.is_empty() and age >= _next and wells.size() < 2:
		var p := ground(jet.to)
		if p.is_finite() and not wells.any(func(w): return p.distance_to(w.at) < float(cfg.beam_spacing_m)):
			_next = age + float(cfg.beam_repeat_s)
			_mark(p, float(cfg.bolt_m), 0.68, float(cfg.open_s))


func work(dt: float) -> void:
	if retired:
		return
	_write(dt)
	for drop: Dictionary in falling.duplicate():
		_descent(drop, dt)
	var targets := others()
	for w: Dictionary in wells.duplicate():
		if age >= float(w.end):
			wells.erase(w)
			continue
		if age < float(w.due):
			continue
		if not w.open:
			w.open = true
			if not told.has("open"):
				cue("bubble_in", w.at)
			note("open", w.at)
		if spec.form == "raise" and age >= float(w.next) and w.rock < int(cfg.rock_n):
			_rubble(w)
		for f: Fighter in targets:
			if _tried.has(f.get_instance_id()) or not f.alive or (not f is Creature and friend(f)):
				continue
			if flat_gap(f, w.at) > float(w.r) or DuelDodge.passing(f):
				continue
			var contact := skin_at(f, w.at + UP * height)
			if absf(contact.y - w.at.y) > height + 0.65 or not sees(w.at + UP * 0.18, contact):
				continue
			_begin(w, f)
	if not wells.is_empty():
		_sweep(dt)


func _begin(w: Dictionary, f: Fighter) -> void:
	var base := ground(f.torso.global_position, height + 1.6)
	if not base.is_finite() or absf(base.y - w.at.y) > 0.36:
		return
	_tried[f.get_instance_id()] = true
	var flight := {"f": f, "w": w, "base": base, "y": f.torso.global_position.y, "passes": 0,
		"speed": float(cfg.drop_mps), "start": age, "soft": bool(w.soft)}
	var permitted := not Knockback.guarded(f) and f.state == "stand" and f.holding == null and not is_instance_valid(f.grabbed_by)
	if f is Creature:
		permitted = not (f as Creature).boss and float(home.room.yields(f)) > 0.0 and not (f as Creature).reactor().guarded()
	elif "step" in RuneTrap.takes(f) or f.in_air() or f.jump_t > 0.0:
		permitted = false
		flight.soft = true
	# A blocked ceiling or an immovable boss receives only the weight at
	# ground level. The creature director still checks the actual body part.
	if not permitted or not Path.clear(self, f, base, base, height):
		note("grounded", f)
		_land(flight, float(cfg.shallow_k))
		return
	if not RuneTrap.claim_control(f, float(cfg.limit_s) + float(cfg.down_s)):
		note("immune", f)
		_land(flight, float(cfg.shallow_k))
		return
	falling.append(flight)
	_pass(flight)


## Move only at the portal. Translation includes the real wand and all
## attached joints. Falling between the mouths remains the physics step's job.
func _pass(drop: Dictionary) -> void:
	var f: Fighter = drop.f
	drop.passes += 1
	var rise := float(drop.y) + height - f.torso.global_position.y
	var change := -float(drop.speed) - f.torso.linear_velocity.y
	for body: RigidBody3D in Path.limbs(f):
		var v := body.linear_velocity
		var spin := body.angular_velocity
		body.global_position += UP * rise
		body.linear_velocity = v + UP * change
		body.angular_velocity = spin
		body.snap_drawing()
	if not f is Creature:
		f.jump_t = maxf(f.jump_t, 0.11)
		if drop.passes == 1:
			f.set_meta(FIRST, flat_aim())
		else:
			f.remove_meta(FIRST)
	drop.w.end = maxf(drop.w.end, age + float(cfg.open_s))
	note("passes", drop.passes)
	note("exit_speed", drop.speed)
	cue("bubble_out" if drop.passes == 1 else "stone_whistle", f.torso.global_position)
	splash(drop.w.at + UP * height, Vector3.DOWN, 19, 3.1, 0.064, [Art.JADE, Art.MINT], 0.85)


func _descent(drop: Dictionary, dt: float) -> void:
	var f: Fighter = drop.f
	if not is_instance_valid(f) or not home.can_hit(f) or not f.alive:
		_end(drop)
		return
	var w: Dictionary = drop.w
	var dy := f.torso.global_position.y - float(drop.y)
	if not f is Creature:
		if drop.passes == 1 and DuelDodge.passing(f):
			note("escaped", f)
			_end(drop)
			return
		if dy > float(cfg.return_m):
			f.jump_t = maxf(f.jump_t, 3.0 * dt)
	else:
		(f as Creature).reactor().reel_t = maxf((f as Creature).reactor().reel_t, 2.0 * dt)
	# Stored velocity carries through a mouth. A lift at either ring
	# limits terminal speed without resetting the horizontal movement.
	var cap := float(cfg.cap_mps) * (float(cfg.soft_k) if drop.soft else 1.0)
	var down := -f.torso.linear_velocity.y
	if down > cap:
		_brake(f, cap)
	drop.speed = minf(cap, maxf(drop.speed, down))
	if dy > float(cfg.return_m) and age < float(drop.start) + float(cfg.limit_s):
		return
	var base := ground(f.torso.global_position, height + 1.6)
	if drop.passes < int(cfg.pass_limit) and not drop.soft and flat_gap(f, w.at) <= float(w.r) and dy <= float(cfg.return_m) \
			and base.is_finite() and absf(base.y - drop.base.y) < 0.2 and Path.clear(self, f, base, base, height):
		_pass(drop)
		return
	_end(drop)
	if dy < 0.56 and base.is_finite():
		_land(drop, float(cfg.soft_k) if drop.soft else 1.0)


func _brake(f: Fighter, speed: float) -> void:
	var change := maxf(0.0, -speed - f.torso.linear_velocity.y)
	if change > 0.0:
		for body: RigidBody3D in Path.limbs(f):
			body.linear_velocity += UP * change


func _end(drop: Dictionary) -> void:
	falling.erase(drop)
	if not is_instance_valid(drop.f):
		return
	var f: Fighter = drop.f
	if f.has_meta(FIRST):
		f.remove_meta(FIRST)
	if f.alive and is_instance_valid(f.torso):
		# Settle the feet before collision. This pair accounts for the
		# speed once in _land instead of a second unpriced hard landing.
		_brake(f, float(cfg.drop_mps))
		if not f is Creature:
			f.prev_vy = 0.0


func _land(drop: Dictionary, scale_: float) -> void:
	var f: Fighter = drop.f
	var p := leg(f)
	if p == null:
		return
	var at := skin_at(f, drop.w.at) if f is Creature else p.global_position
	if f is Creature:
		p = brushes(f, at, 1.0)
	if not is_instance_valid(p):
		return
	var k := float(drop.w.k) * scale_
	var weight := Knockback.body_mass(f) * float(drop.speed) * Tuning.f("combo.payload_share") * float(cfg.fall_share) * f.plumb_response()
	var J := minf(budget * float(cfg.hit_k), weight) if drop.passes > 0 else budget * float(cfg.hit_k)
	var h := blow(f, p, at, Vector3.DOWN, J * k, "gravity")
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	eats(h, float(cfg.crush_m) * sqrt(k * minf(spec.power, 1.0)))
	var dv := float(cfg.recoil_mps) * sqrt(k) / maxf(Tuning.f("knockback.gain_hit"), 0.1)
	pay_off(f, flat_aim(), dv, Art.print_of(), "gravity")
	if drop.passes > 0 and not drop.soft:
		if f is Creature:
			f.stagger = maxf(f.stagger, float(cfg.down_s) * float(home.room.dazes(f)))
		elif f.state == "stand" and not Knockback.guarded(f):
			f.fall(float(cfg.down_s))
	note("landed", drop.speed)
	cue("impact_floor", at)
	home.scar.mark(drop.base, 0.82, "soil")
	splash(at, UP, 20, 3.1, 0.081, Art.SLATE)


## A spell crossing the wall turns down. A falling shot enters only at
## floor height. Each original piece carries the same pass count across casts.
func _sweep(dt: float) -> void:
	for p: SolidPieces.Piece in court.solid.live():
		if not p.in_flight() or p.ward_hit or p.has_meta(&"space_crossed") or int(p.get_meta(COUNT, 0)) >= int(cfg.pass_limit):
			continue
		for w: Dictionary in wells:
			if not w.open:
				continue
			var next := p.pos + p.vel * dt
			var gap := (next - (w.at as Vector3)).slide(UP).length()
			if gap > float(w.r):
				continue
			var y := next.y - float(w.at.y)
			var wall_cross := spec.form == "wall" and y >= 0.0 and y <= float(cfg.cross_m) and absf(p.vel.normalized().dot(flat_aim())) > 0.35
			if not wall_cross and (p.vel.y >= 0.0 or y > p.radius + 0.09 or p.pos.y < w.at.y):
				continue
			var top: Vector3 = w.at + UP * height
			if not sees(p.pos, next + UP * (p.radius + 0.12)) or not sees(w.at + UP * 0.12, top):
				continue
			if p.school == "arcane":
				_close(w)
				return
			var n := int(p.get_meta(COUNT, 0)) + 1
			p.set_meta(COUNT, n)
			if n >= int(cfg.pass_limit):
				p.set_meta(&"space_crossed", true)
			p.pos = top
			p.prev = top
			p.vel = Vector3.DOWN * p.vel.length()
			p.g = maxf(p.g, 9.8)
			note("piece_passes", n)
			break


func _rubble(w: Dictionary) -> void:
	w.rock += 1
	w.next = age + float(cfg.rock_s)
	var at: Vector3 = w.at + UP * 0.31
	var rock := throw_body("earth", budget * 0.12, _stone, Art.chunk, at, Vector3.DOWN, float(cfg.throw_mps))
	if rock != null:
		rock.hits = 1
		rock.g = 9.8
		rock.can_sever = false
		note("debris", w.rock)
	cue("chunk_rise", at)


func _stone(p: SolidPieces.Piece, hit: Dictionary) -> void:
	p.state = SolidPieces.GONE
	if not p.ward_hit and hit.get("body", false) and not retired:
		var f: Fighter = hit.fighter
		if home.can_hit(f) and not _tried.has(f.get_instance_id()) and f != source:
			var h := blow(f, hit.part, hit.at, hit.dir, budget * 0.12, "earth")
			eats(h, 0.021)
	splash(hit.at, UP, 7, 1.6, 0.063, Art.SLATE)


func _close(w: Dictionary) -> void:
	for drop: Dictionary in falling.duplicate():
		if is_same(drop.w, w):
			_end(drop)
	wells.erase(w)
	note("closed", w.at)
	cue("bubble_pop", w.at)
	splash(w.at, UP, 22, 3.8, 0.073, [Art.MINT, Art.JADE], 0.6)


func _touches(w: Dictionary, at: Vector3, r: float) -> bool:
	var off: Vector3 = at - w.at
	return off.slide(UP).length() <= float(w.r) + r and minf(absf(off.y), absf(off.y - height)) <= r


func arcane(at: Vector3, r: float) -> void:
	if not trap.is_empty() and at.distance_to(trap.at) < float(trap.r) + r:
		trap.clear()
		note("closed", at)
	for w: Dictionary in wells.duplicate():
		if _touches(w, at, r):
			_close(w)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "levitation":
		return
	for w: Dictionary in wells:
		if _touches(w, at, r):
			w.soft = true
			note("softened", at)
	for drop: Dictionary in falling:
		if drop.w.soft or brushes(drop.f, at, r) != null:
			drop.soft = true
			note("softened", at)


func hazard(at: Vector3) -> Vector3:
	for w: Dictionary in wells:
		if near_flat(w.at, at, w.r):
			return w.at
	return Vector3.INF


func retire() -> void:
	super()
	for drop: Dictionary in falling.duplicate():
		_end(drop)
	wells.clear()
	trap.clear()
	coat = 0.0
	held = -1.0
	_answer = -1
	jet.clear()
	for p: SolidPieces.Piece in thrown:
		p.state = SolidPieces.GONE


func _exit_tree() -> void:
	for drop: Dictionary in falling.duplicate():
		_end(drop)
	super()


func paint(out: Array) -> void:
	Art.paint(self, out)
