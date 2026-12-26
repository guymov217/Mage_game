extends "res://scripts/duel/pairs/pair_forms.gd"
## Water then Air: a BUBBLE. The water closes round him with the wind inside it, and he hangs in the air in it, a metre up, legs kicking:
## he can still draw and aim, he cannot walk. Any blow, any blade, any wall bursts it. Then he drops, and the skin goes off as a flat ring of
## spray that throws whoever stands round him outward. A shot that flies into a free bubble is caught in it and floats away.
const SKIN := [Color("cdf4ff"), Color("8fdcf6"), Color("f3c6ee"), Color("bfeccb"), Color("fff1b8")]
const RAIN := [Color("e9fbff"), Color("a9e4f7"), Color("62bfe6"), Color("3a93cf")]
var bubbles: Array = []              # {at, vel, r, r1, t, life, on: Fighter, shot, n, k}
var _took := {}
var _tick := 0.0


func start() -> void:
	court.hits.landed.connect(_struck)
	super()


func release_look() -> Dictionary:
	return {"chunks": [RAIN[0], RAIN[1], SKIN[2]], "sparks": [SKIN[0], SKIN[2]], "light": RAIN[1], "n": 14}


func busy() -> bool:
	return age < 0.4 or not bubbles.is_empty()


# ------------------------------------------------------------------------------------------------ forms

func _blow_one(at: Vector3, vel: Vector3, r: float, life: float, k: float) -> Dictionary:
	var b := {"at": at, "vel": vel, "r": r * 0.3, "r1": r, "t": 0.0, "life": life, "on": null, "shot": null, "n": bubbles.size() + int(age * 60.0), "k": k}
	bubbles.append(b)
	return b


func bolt() -> void:
	throw_body("water", budget * float(cfg.ball_k), _splashes, _ball)
	cue("bubble_out", ev.tip)


## Three free ones that float at him and close on what they touch.
func burst() -> void:
	for s in 3:
		var d := ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.fan_deg)) * (s - 1))
		_blow_one(ev.tip + d * 0.4, d * float(cfg.float_mps), float(cfg.free_m), float(cfg.free_s), 0.8)
	cue("bubble_out", ev.tip)


## A stream of small ones. Each pops on him with a slap; together they push.
func beam() -> void:
	super()
	cue("bubble_out", ev.tip)


func nova() -> void:
	var n := int(cfg.nova_n)
	for i in n:
		var d := flat_aim().rotated(UP, TAU * i / n)
		_blow_one(source.torso.global_position + d * 0.7, d * float(cfg.nova_mps), float(cfg.free_m) * 0.85, spec.radius_m / float(cfg.nova_mps) + 0.4, 0.7)
	cue("bubble_out", source.torso.global_position)


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		cue("bubble_out", spot)


## A screen of them, side by side and one above another, hanging in the air. Each catches one shot.
func wall() -> void:
	lasting = true
	for foot: Vector3 in row(int(cfg.wall_n), spec.radius_m * float(cfg.wall_k)):
		for j in 2:
			var b := _blow_one(foot + UP * (0.55 + 1.0 * j), Vector3.ZERO, float(cfg.wall_r_m), spec.duration_s, 0.5)
			b["hangs"] = b.at
	cue("bubble_out", spot_ahead())


## One as high as a man that rolls slowly after him, and takes him in.
func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		var b := _blow_one(spot + UP * float(cfg.great_m), Vector3.ZERO, float(cfg.great_m), spec.duration_s, 1.0)
		b["rolls"] = true
		cue("bubble_out", spot)


func imbue() -> void:
	set_coat(func(h: HitEvent, part: VoxelPart) -> void:
		coat = 0.0
		note("shed", age)
		_ring(source.torso.global_position, float(cfg.ring_m), 0.8)
		var way := (-h.velocity).slide(UP).normalized()
		_blow_one(part.global_position + way * 0.8, way * float(cfg.float_mps) * 1.2, float(cfg.free_m), float(cfg.free_s), 0.8))
	cue("bubble_out", source.torso.global_position)


# ------------------------------------------------------------------------------------------------ it closes

func _splashes(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	splash(hit.at, hit.get("normal", UP), 16, 3.0, 0.09, RAIN, 0.0, 1.0)
	if p.ward_hit:
		note("ward")
		_ring(hit.at, float(cfg.ring_m) * 0.7, 0.4)
		return
	var f: Fighter = hit.get("fighter")
	if f != null and home.can_hit(f):
		_close(f, p.vel, 1.0, hit.at)
	else:       # (it met stone: a free bubble rises off it and waits)
		_blow_one((hit.at as Vector3) + (hit.get("normal", UP) as Vector3) * 0.5 + UP * 0.4, UP * 0.3, float(cfg.free_m), float(cfg.free_s), 0.8)
		cue("bubble_out", hit.at)


## Round him, if he is not held by something else already. Round a beast too great for it the skin bursts at once.
func _close(f: Fighter, way: Vector3, k: float, contact := Vector3.INF) -> void:
	var id := f.get_instance_id()
	if _took.has(id):
		return
	_took[id] = true
	var part := f.torso if not f is Creature else brushes(f, f.torso.global_position - way.normalized() * 2.0, 99.0)
	if warded(f, way.normalized(), part.global_position, "water"):
		return
	note("struck", f)
	var closing := blow(f, part, part.global_position - way.normalized() * 0.2, way, budget * float(cfg.close_k) * k, "water", "blunt")
	if closing != null:
		closing.set_meta(&"bubble_close", cast_id)
	eats(closing, float(cfg.sting_m))
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and not q.missing:
			ClothLayer.soak(f, q, q.global_position, 0.5)
			Matter.douse_part(q)
	if f is Creature:
		f.stagger = maxf(f.stagger, float(cfg.hold_s) * home.room.dazes(f))
		_ring(part.global_position, float(cfg.ring_m), k)
		return
	if DuelDodge.passing(f) or f.state != "stand" or Knockback.guarded(f) or not RuneTrap.claim_control(f, float(cfg.hold_s)):
		_ring(f.torso.global_position, float(cfg.ring_m), k)
		return
	var b := _blow_one(f.torso.global_position, Vector3.ZERO, float(cfg.man_m), float(cfg.hold_s), k)
	b.r = float(cfg.man_m) * 0.7
	b.on = f
	b["from"] = f.torso.global_position
	if contact.is_finite():
		b["contact"] = contact
	note("afloat", f)
	cue("bubble_in", f.torso.global_position)


func _struck(h: HitEvent, f: Fighter, _part: VoxelPart, _res: Dictionary) -> void:
	if h.get_meta(&"bubble_close", -1) == cast_id:
		return
	for b: Dictionary in bubbles:
		if b.on == f and not b.has("dead"):
			# SolidPieces queues the carrier's own impact after _splashes. Exempt only
			# that contact. A second water spell can break the bubble immediately.
			if b.has("contact") and h.has_meta(&"school_trial") and h.school == "water" \
					and is_instance_valid(source) and h.caster_id == source.slot and h.point.is_equal_approx(b.contact):
				b.erase("contact")
				continue
			b["dead"] = true
			note("burst", f)


# ------------------------------------------------------------------------------------------------ they float

func work(dt: float) -> void:
	var jet := stream(dt)
	_tick -= dt
	if not jet.is_empty() and _tick <= 0.0:
		_tick = float(cfg.beam_every_s)
		var d := (jet.dir as Vector3).rotated(UP, (rng.randf() - 0.5) * 0.12) + UP * (rng.randf() - 0.4) * 0.08
		var b := _blow_one(jet.from + d * 0.3, d.normalized() * float(cfg.stream_mps), float(cfg.small_m) * (0.7 + 0.5 * rng.randf()), 1.3, 0.0)
		b["small"] = true
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at
		trap = {}
		splash(at, UP, 20, 3.6, 0.1, RAIN, 0.0, 1.0)
		_close(f, UP + flat_aim() * 0.2, 1.0)
	for b: Dictionary in bubbles.duplicate():
		b.t = float(b.t) + dt
		b.r = move_toward(float(b.r), float(b.r1), dt * 2.4 * float(b.r1))
		if retired or b.has("dead") or float(b.t) > float(b.life):
			_pop(b)
		elif b.on != null:
			_lift(b, dt)
		else:
			_drift(b, dt)


func _drift(b: Dictionary, dt: float) -> void:
	var sway := Vector3(sin(float(b.n) * 1.7 + age * 1.6), 0.5 * sin(float(b.n) + age * 2.3), cos(float(b.n) * 2.3 + age * 1.3))
	if b.has("hangs"):
		b.at = (b.hangs as Vector3) + sway * 0.09
	else:
		if b.has("rolls"):
			var f := foe()
			if f != null and age > 0.5:
				b.vel = (b.vel as Vector3).move_toward((f.torso.global_position - (b.at as Vector3)).slide(UP).normalized() * float(cfg.roll_mps), 3.0 * dt)
		elif not b.has("small"):       # (a free one leans toward whoever is near)
			for f: Fighter in others():
				var d := skin_at(f, b.at) - (b.at as Vector3)
				if d.length() < float(cfg.lean_m):
					b.vel = (b.vel as Vector3).move_toward(d.normalized() * maxf(1.0, (b.vel as Vector3).length()), 4.0 * dt)
		var next: Vector3 = (b.at as Vector3) + (b.vel as Vector3) * dt + sway * 0.12 * dt
		var way := (b.vel as Vector3).normalized()
		if way.length() > 0.5 and not sees(b.at, next + way * float(b.r) * 0.8):
			if b.has("rolls"):
				b.vel = Vector3.ZERO
				next = b.at
			else:
				b["dead"] = true
		b.at = next
		b.vel = (b.vel as Vector3) * (1.0 - (0.0 if b.has("small") else 0.5) * dt)
	if b.shot != null:
		if not (b.shot as SolidPieces.Piece).in_flight():
			b.shot = null
		else:
			b.shot.pos = b.at
			b.shot.vel = UP * 0.02
			b.at += UP * float(cfg.rise_mps) * dt
			if b.has("hangs"):
				b.hangs += UP * float(cfg.rise_mps) * dt
	for f: Fighter in others():
		var hit := brushes(f, b.at, float(b.r))
		if hit != null and float(b.t) > 0.08:
			if b.has("small"):
				var way := (b.vel as Vector3).normalized()
				if not warded(f, way, b.at, "water"):
					eats(blow(f, hit, b.at, way, budget * float(cfg.small_k), "water", "blunt"), float(cfg.sting_m))
					carry(f, way * float(cfg.small_mps), 60.0, dt * 4.0)
					ClothLayer.soak(f, hit, b.at, 0.3)
					if not told.has("paid_off"):
						_pay(f, way, 0.7)
				b["dead"] = true
			elif not _took.has(f.get_instance_id()):
				b["dead"] = true
				b["quiet"] = true
				_close(f, f.torso.global_position - (b.at as Vector3), float(b.k))
			return
	if b.shot == null and not b.has("small"):
		for p: SolidPieces.Piece in court.solid.live():
			if p.in_flight() and p.caster != source and p.pos.distance_to(b.at) < float(b.r) + 0.1:
				p.vel = Vector3.ZERO
				p.g = 0.0
				b.shot = p
				b.life = minf(float(b.life), float(b.t) + float(cfg.catch_s))
				note("caught_shot", p.pos)
				home.play("bubble_in", p.pos, int(b.n))
				return


## He hangs in it: drawn up to `hang_m` over where he stood, slowly, and he keeps the way he had.
func _lift(b: Dictionary, dt: float) -> void:
	var f: Fighter = b.on
	if not is_instance_valid(f) or not f.alive or f.state != "stand" or DuelDodge.passing(f):
		b["dead"] = true
		return
	var goal: float = (b.from as Vector3).y + float(cfg.hang_m) * minf(1.0, float(b.t) * 2.5) + 0.06 * sin(age * 3.0)
	var want := clampf((goal - f.torso.global_position.y) * 6.0, -1.5, float(cfg.up_mps))
	f.jump_t = maxf(f.jump_t, 0.12)
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing and not p.freeze:
			var dv := want - p.linear_velocity.y
			p.apply_central_impulse((UP * clampf(dv, -20.0 * dt, 40.0 * dt) + UP * 9.8 * dt - p.linear_velocity.slide(UP) * 1.5 * dt) * p.mass)
	b.at = f.torso.global_position
	var way := f.torso.linear_velocity.slide(UP)
	if way.length() > 0.5 and not sees(b.at, (b.at as Vector3) + way.normalized() * float(b.r)):
		b["dead"] = true
	# (whoever comes at him bursts it as well)
	for p: SolidPieces.Piece in court.solid.live():
		if p.in_flight() and p.pos.distance_to(b.at) < float(b.r) and p.caster != f:
			b["dead"] = true


func _pop(b: Dictionary) -> void:
	bubbles.erase(b)
	if b.has("small"):
		splash(b.at, UP, 5, 2.0, 0.06, RAIN, 0.0, 1.0)
		return
	if b.shot != null and (b.shot as SolidPieces.Piece).in_flight():
		b.shot.g = 9.8          # (it falls out of the air where it was let go)
		b.shot.vel = Vector3.DOWN
	if b.has("quiet"):
		return
	if b.on != null and is_instance_valid(b.on) and b.on.alive:
		var f: Fighter = b.on
		note("dropped", f)
		eats(blow(f, leg(f), leg(f).global_position - UP * 0.1, UP + flat_aim() * 0.3, budget * float(cfg.drop_k), "water", "blunt"), float(cfg.sting_m))
		_pay(f, flat_aim() - UP * 0.2, 1.0)
	_ring(b.at, float(cfg.ring_m) * (1.0 if b.on != null else 0.7), float(b.k), b.on)


func _pay(f: Fighter, way: Vector3, k: float) -> void:
	pay_off(f, way, float(cfg.recoil_mps) * sqrt(maxf(0.1, k)), {"kind": "plaster", "colors": RAIN, "fill": 0.2, "size": 0.05, "climb_s": 0.05, "burn_s": 0.2, "linger_s": 1.6, "top": 1.0}, "water")


## The skin goes off flat: a ring of spray that runs out over the floor.
func _ring(at: Vector3, r: float, k: float, but: Fighter = null) -> void:
	note("ring", at)
	cue("bubble_pop", at)
	if vox != null:
		for i in 46:
			var a := TAU * i / 46.0
			fling(at + Vector3(cos(a), 0, sin(a)) * 0.6, Vector3(cos(a), 0.12 + 0.25 * rnd(i, 1), sin(a)) * r * (2.6 + 0.8 * rnd(i, 2)), 0.07 + 0.06 * rnd(i, 3), RAIN[i % 4] if i % 5 else SKIN[2 + i % 3], 0.0, 0.7, 1.0)
	home.touch("water", "spray", at, 0.0, Vector3.INF, self)
	for q: Array in near(at, r):
		var f: Fighter = q[0]
		if f == but:
			continue
		var way := (q[2] as VoxelPart).global_position - at
		way = way.normalized() if way.length() > 0.2 else flat_aim()
		if warded(f, way, q[2].global_position, "water"):
			continue
		blow(f, q[2], (q[2] as VoxelPart).global_position - way * 0.2, way, budget * float(cfg.ring_k) * k, "water", "blunt")
		_pay(f, way.slide(UP) + UP * 0.15, k)


# ------------------------------------------------------------------------------------------------ counters

func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	for b: Dictionary in bubbles:
		if (b.at as Vector3).distance_to(at) < float(b.r) + r * 0.3 and b.shot == null and school not in ["water"]:
			b["dead"] = true


## Frost makes glass of the skin: it falls and breaks, and he with it.
func cold(at: Vector3, r: float) -> void:
	for b: Dictionary in bubbles:
		if (b.at as Vector3).distance_to(at) < float(b.r) + r:
			b["dead"] = true
			note("froze_out", at)
			splash(b.at, UP, 24, 2.4, 0.1, [Color("eafcff"), Color("7fe3ff")], 0.0, 1.0)


func water(_at: Vector3, _r: float) -> void: pass


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for b: Dictionary in bubbles:
		if b.on == null and not b.has("small") and near_flat(b.at, at, float(b.r) + 0.5):
			return b.at
	return Vector3.INF


# ------------------------------------------------------------------------------------------------ the look

func _ball(t: float, _v: float) -> Array:
	var out := []
	var r := by_size("ball_m") * 0.5
	for i in 44:
		var y := 1.0 - 2.0 * (i + 0.5) / 44.0
		var a := i * 2.39996
		var w := 1.0 + 0.16 * sin(t * 16.0 + y * 5.0)
		out.append(VoxelShape.cube(Vector3(cos(a) * sqrt(1.0 - y * y) * w, y / w, sin(a) * sqrt(1.0 - y * y) * w) * r, r * 0.5, RAIN[i % 4], 0.0, 1.0, 1.0))
	return out


## A bubble is its edge: a thin round line wherever one looks from, a bright bow high on one side, small lights on the other, and in
## between nothing but a few swimming patches of colour.
func _skin(out: Array, b: Dictionary, eye: Vector3) -> void:
	var at: Vector3 = b.at
	var r := float(b.r) * (1.0 + 0.03 * sin(age * 7.0 + float(b.n)))
	var look := eye - at
	look = look.normalized() if look.length() > 0.1 else Vector3.BACK
	var side := look.cross(UP).normalized() if absf(look.y) < 0.95 else Vector3.RIGHT
	var up := side.cross(look)
	var small: bool = b.has("small")
	var n := 14 if small else clampi(int(r * 62.0), 26, 74)
	var s := 0.05 if small else 0.062
	for i in n:
		var a := TAU * i / n
		var wob := r * (1.0 + 0.035 * sin(a * 3.0 + age * 4.0 + float(b.n)))
		out.append(VoxelShape.cube(at + (side * cos(a) + up * sin(a)) * wob, s, SKIN[int(a * 1.3 + age * 0.7) % 5], 0.0, 1.0, 1.0))
	for i in 4 if small else 11:
		var a := lerpf(1.9, 2.75, i / 10.0)
		out.append(VoxelShape.cube(at + (side * cos(a) + up * sin(a)) * r * 0.78 + look * r * 0.5, s * 1.25, Color("ffffff"), 1.2))
	if small:
		return
	for i in 3:
		out.append(VoxelShape.cube(at + (side * 0.55 - up * (0.5 + 0.09 * i)) * r + look * r * 0.5, s, Color("ffffff"), 1.2))
	for i in 20:
		var y := 1.0 - 2.0 * (i + 0.5) / 20.0
		var a := i * 2.39996 + age * 0.8
		out.append(VoxelShape.cube(at + Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)) * r * 0.98, s * 0.8, SKIN[(i + int(age * 1.5)) % 5], 0.0, 1.0, 1.0))


func paint(out: Array) -> void:
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam != null else ev.tip
	for b: Dictionary in bubbles:
		_skin(out, b, eye)
	if coat > 0.0:
		_skin(out, {"at": source.torso.global_position, "r": float(cfg.man_m), "n": 3}, eye)
	if not trap.is_empty():
		for i in 14:
			var a := i * 2.39996
			var d := sqrt((i + 0.5) / 14.0) * float(trap.r) * 0.85
			var v := fposmod(rnd(i, 1) + age * 0.5, 1.0)
			out.append(VoxelShape.cube((trap.at as Vector3) + Vector3(cos(a) * d, 0.03 + 0.35 * v, sin(a) * d), 0.09 * (1.0 - 0.6 * v), SKIN[i % 5], 0.0, 1.0, 1.0))
