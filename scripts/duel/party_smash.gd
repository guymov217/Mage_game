extends RefCounted
## HE SMASHES INTO THINGS (Guy, 31 Dec: "I want them to smash EVEN HARDER into things with the telekinesis"). The aimed throw
## of the social rooms (PartyThrow.eligible) and nothing else: every number is party.smash, every hook in Knockback asks for
## the flight's own "smash" record, which only such a throw has.
##   the snap   he hangs, is drawn back a hand's breadth against the way he is about to go (wind), and is away at once at
##              throw_mps, by the Bolt's own strength: a light toss stays a light toss.
##   the thing  furniture bursts by the speed (FurnitureMess.fling) and leaves him `carry` of what he had into it: he flies
##              on, turning, into the next thing.
##   the stone  answers: a wall's block loses chunks where he struck it and its neighbours chip (never a hole at the first blow:
##              `blow`), cracks spread, he sticks to it for an instant and slides off. What is slighter than a wall (a column,
##              a rail, a statue, a bell's frame) takes the whole blow, and if it goes he flies on through it, slower.
##   the floor  he ploughs over it: dust, chips and a cracked line as long as he slides (`plough`).
##   his body   what met nothing yet whips on past what did (`whip`); hat and scraps go on the way he came.
## The host decides; a guest draws the same from the same cues ("slam", "smash": DuelWorld). Nothing here draws a random number.
const Rules := preload("res://scripts/duel/party_rules.gd")
const KINDS := ["wood", "stone", "metal", "ward", "floor", "snap"]


static func cfg() -> Dictionary:
	return Tuning.value("party.smash")


## He is on the flight of an aimed throw, or lies where it left him: the stone that comes down on him now is what the throw
## knocked over. It hurts him as ever and never takes his legs for good (SpellHits: "wreck"), as the crash itself (CrashWounds).
static func thrown(f: Fighter) -> bool:
	var m := DuelMatch.current
	return is_instance_valid(m) and is_instance_valid(m.court) and is_instance_valid(m.court.knock) and m.court.knock.flights.get(f.get_instance_id(), {}).has("smash")


## Before a blow of a throw (the crash, the floor, what it brings down on him) and after it: it hurts as ever, but his spine carries
## what it did, for good and not only until the next scratch there. The one rule for it is Fighter.cord_mark / cord_back, the
## special things' too (map_things.gd).
static func mark(f: Fighter) -> Array:
	return [f.cord_mark()]


static func spare(f: Fighter, kept: Array) -> void:
	f.cord_back(kept[0])


static func on() -> bool:
	return bool(cfg().on)


## How hard a crash at `mps` is: 0 as fast as a throw used to be at most, 1 at the hardest throw.
static func hard(mps: float) -> float:
	var r: Array = cfg().hard_mps
	return clampf((mps - float(r[0])) / (float(r[1]) - float(r[0])), 0.0, 1.0)


## The throw's speed by the push the Bolt was worth (m/s).
static func speed(strength: float) -> float:
	var r: Array = cfg().throw_mps
	return clampf(float(r[0]) + float(r[1]) * strength, float(r[2]), float(r[3]))


static func most() -> float:
	return float((cfg().throw_mps as Array)[3])


# ------------------------------------------------------------------------------------------------ the snap

## The last moment of the hang: all of him drawn back against `way`, as an arm goes back before it throws.
static func wind(f: Fighter, way: Vector3, left: float, dt: float) -> void:
	var c := cfg()
	if left > float(c.wind_s):
		return
	var back := -way.slide(Vector3.UP).normalized() * float(c.wind_mps)
	var push := (back - Knockback.com_velocity(f).slide(Vector3.UP)) * minf(1.0, dt * 18.0)
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed:
			q.apply_central_impulse(push * q.mass)


## Away: the part he was held by goes first and the rest of him is pulled after it (his middle goes at the throw's speed).
static func launch(f: Fighter, v: Vector3, held: Variant) -> void:
	var lead := float(cfg().lead_mps) * hard(v.length())
	if lead > 0.0 and is_instance_valid(held) and held is VoxelPart and not (held as VoxelPart).severed:
		_shift(f, [held], v.normalized() * lead)


## `dv` more for these parts and none for him as a whole.
static func _shift(f: Fighter, some: Array, dv: Vector3) -> void:
	var M := 0.0
	var got := 0.0
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and not q.missing:
			M += q.mass
			got += q.mass if some.has(q) else 0.0
	if got <= 0.0 or got >= M:
		return
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and not q.missing:
			q.apply_central_impulse(((dv if some.has(q) else Vector3.ZERO) - dv * (got / M)) * q.mass)


# ------------------------------------------------------------------------------------------------ the crash

## The body at the crash: his limbs and head go on past what stopped his trunk; the hat goes the way he came.
static func whip(f: Fighter, met: VoxelPart, came: Vector3) -> void:
	var h := hard(came.length())
	var some := []
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and not q.missing and q != met and q != f.torso and not String(q.part_name).begins_with("thigh"):
			some.append(q)
	_shift(f, some, came.normalized() * float(cfg().whip_mps) * (0.3 + 0.7 * h))
	var wz := f.get_parent()
	if wz is Wizard and is_instance_valid(wz.hat):
		if not wz.hat.flown:
			wz.hat.fly()
			if is_instance_valid(wz.hat.body_):
				var away := came * float(cfg().hat_carry)
				wz.hat.body_.linear_velocity = Vector3(away.x, maxf(0.0, away.y) + 1.6 + 1.2 * h, away.z)


## The stone that took his speed, where the solver's own contact fell on a seam between two blocks (PartyThrow._upright reads that as
## none): what he was seen to run into a moment ago, once he has lost more than half of what he had along that way.
static func stopped(f: Fighter, fl: Dictionary, vel: Vector3) -> Dictionary:
	var met: Dictionary = fl.smash.get("met", {})
	if met.is_empty() or float(fl.age) - float(met.age) > 0.1 or not is_instance_valid(met.wall) or not is_instance_valid(met.part):
		return {}
	var way := (met.came as Vector3).slide(Vector3.UP)
	if way.length() < 2.4 or vel.dot(way.normalized()) > 0.5 * way.length():
		return {}
	fl.smash.erase("met")
	var from := Vector3(f.torso.global_position.x, (met.at as Vector3).y, f.torso.global_position.z) - way.normalized() * 0.2
	var ray := PhysicsRayQueryParameters3D.create(from, from + way.normalized() * 1.4, VoxelPart.LAYER_WORLD)
	var hit := f.torso.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or absf(hit.normal.y) > 0.5:
		return {}
	return {"part": met.part, "wall": hit.collider, "body_at": met.at, "at": hit.position, "normal": (hit.normal as Vector3).slide(Vector3.UP).normalized(), "speed": minf(way.length() * absf(way.normalized().dot(hit.normal)), 12.0)}


## What of a blow of `J` a masonry block may take: a wall, its foot or the floor never goes at the first blow, it is left
## with party.smash hold_frac of itself (cracked, a crater in it); one already down to that takes it all. Others take all of it.
static func blow(b: Breakable, J: float) -> float:
	if not b.masonry or not b.family in (cfg().holds as Array) or b.litres_total < float(cfg().holds_l):
		return J
	var left := b.hp - b.hp_max * float(cfg().hold_frac)
	if left <= Breakable.J_MIN * Breakable.J_MIN * Breakable.DAMAGE_K:
		return J
	return minf(J, sqrt(left / Breakable.DAMAGE_K))


## The mark a smash leaves, x what an ordinary crash leaves: voxels, torn cloth, the most of one part.
static func wound_k(fl: Dictionary) -> Vector3:
	if not fl.has("smash"):
		return Vector3.ONE
	var w: Array = cfg().wound
	return Vector3(w[0], w[1], w[2])


## Stone round the spot he struck: the neighbours chip, less the further off (`reach_m` at the hardest).
static func answer(f: Fighter, fl: Dictionary, struck: Object, at: Vector3, normal: Vector3, J: float, mps: float) -> int:
	var c := cfg()
	var h := hard(mps)
	if h <= 0.0:
		return 0
	var ball := SphereShape3D.new()
	ball.radius = float(c.reach_m) * (0.5 + 0.5 * h)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform.origin = at
	q.collision_mask = VoxelPart.LAYER_WORLD
	var near := []
	for r: Dictionary in f.torso.get_world_3d().direct_space_state.intersect_shape(q, 24):
		var b: Variant = r.collider
		if b is Breakable and b != struck and not b.broken and b.masonry and not near.any(func(e): return e[1] == b):
			var spot := StructureHits._nearest(b, at)
			near.append([spot.distance_to(at), b, spot])
	near.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1].pid < b[1].pid))
	var n := 0
	for e: Array in near.slice(0, int(c.chips)):
		var b: Breakable = e[1]
		var part := blow(b, J * 0.75 * (1.0 - float(e[0]) / (ball.radius * 1.3)))
		if part >= Breakable.J_MIN:
			due(fl, b, e[2], part, -normal)
			n += 1
	return n


## A blow for one of the stones round him, given in its turn: one a step (`settle`), the crack runs outward and no step pays for
## all of it.
static func due(fl: Dictionary, b: Breakable, at: Vector3, J: float, dir: Vector3) -> void:
	(fl.smash.get_or_add("due", []) as Array).append([b, at, J, dir])


static func settle(fl: Dictionary) -> void:
	if not fl.has("smash") or (fl.smash.get("due", []) as Array).is_empty():
		return
	fl.smash.turn = not bool((fl.crash as Dictionary).get("rest", true)) if fl.has("crash") else not fl.smash.get("turn", false)
	if not fl.smash.turn:   # (never in the step that works out one of his wounds: CrashWounds.step, every second one)
		return
	var e: Array = (fl.smash.due as Array).pop_front()
	if is_instance_valid(e[0]) and not (e[0] as Breakable).broken:
		(e[0] as Breakable).struck(e[1], blow(e[0], e[2]), e[3])


## What a landing or a crash at `mps` is charged as: no more than at charge_mps (he is thrown harder, not killed sooner).
static func charged(fl: Dictionary, mps: float) -> float:
	return minf(mps, float(cfg().charge_mps)) if fl.has("smash") else mps


## Never helpless for longer than lie_s allows, wherever he came to rest (against a wall, on a heap, on a sill: where
## PartyThrow.recover does not call it the floor): he begins to rise then, with a hand up.
static func up(f: Fighter, fl: Dictionary) -> void:
	if f.alive and f.state in ["down", "rising"] and float(fl.age) < 3.0:
		fl.t = maxf(float(fl.t), 0.05)   # (the flight is followed until he stands)
	if not f.alive or f.limp or not f.can_stand() or is_instance_valid(f.grabbed_by):
		return
	if float(fl.age) > 0.6 and f.torso.linear_velocity.length() < 2.0 and f.torso.global_basis.y.y < (0.95 if fl.smash.has("set") else 0.7):
		_off_ledge(f, fl)
	# (On one good leg, or with a foot on the sill, his rise comes to nothing: the hand that helps him sets him on his feet.)
	if (f.state == "rising" and (f.rise_stall > 0.05 or (f.rise_t > 0.7 and f.torso.global_basis.y.y < 0.2))) or (f.state == "stand" and float(fl.smash.get("set", 0.0)) > float(fl.age)):
		var t := f.torso
		t.angular_velocity += (t.global_basis.y.normalized().cross(Vector3.UP) * 6.0 - t.angular_velocity) * 0.15
	if f.state == "stand" and float(fl.smash.get("set", 0.0)) > float(fl.age):
		fl.t = maxf(float(fl.t), 0.05)
	if f.state == "rising":
		if f.help_t <= 0.0:
			f.help_up()
		if f.rise_stall > 0.2 and f.torso.global_basis.y.y > 0.4:
			fl.smash.set = float(fl.age) + 0.9
			f.set_standing(true)
			f.rise_stall = 0.0
			return
		if f.rise_stall > 0.05 and not fl.smash.has("past"):
			fl.smash.past = true
			_past(f)
	elif f.state == "down" and float(fl.age) + float(fl.get("held", 0.0)) >= float((cfg().lie_s as Array)[1]) and f.torso.linear_velocity.length() < 2.0:
		f.help_up()
		f.down_timer = minf(f.down_timer, 0.02)


## He came down across a low wall or a sill, his legs hanging: he slides off it to the nearest side he can stand on (never down
## from anything higher than himself), instead of rising on his belly.
static func _off_ledge(f: Fighter, fl: Dictionary) -> void:
	var s: Dictionary = fl.smash
	var space := f.get_world_3d().direct_space_state
	var from := f.torso.global_position
	var skip := []
	for q: VoxelPart in f.parts:
		if is_instance_valid(q):
			skip.append(q.get_rid())
	var high := false
	var off := Vector3.ZERO
	for i in 9:
		var d := Vector3.ZERO if i == 8 else Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0)
		var y := _floor_at(space, from + d * 0.45 * f.S, skip) - f.ground_level
		if y > 0.35 * f.S and y < 1.6 * f.S:
			high = true
			off -= d
	if not high:
		return
	if not s.has("off_to"):
		s.off_to = Vector3.ZERO
		if off.length() > 0.5:   # (half over it: away from it)
			off = off.normalized()
			var way := PhysicsRayQueryParameters3D.create(from, from + off * 0.8 * f.S, VoxelPart.LAYER_WORLD, skip)
			if absf(_floor_at(space, from + off * 0.6 * f.S, skip) - f.ground_level) < 0.3 * f.S and space.intersect_ray(way).is_empty():
				s.off_to = off
		for r: float in ([0.45, 0.7, 0.95] if s.off_to == Vector3.ZERO else []):
			for i in 12:
				var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0)
				var at := from + d * r * f.S
				var y := _floor_at(space, at, skip)
				if is_inf(y) or absf(y - f.ground_level) > 0.3 * f.S:
					continue
				var way := PhysicsRayQueryParameters3D.create(from, at + d * 0.3 * f.S, VoxelPart.LAYER_WORLD, skip)
				if space.intersect_ray(way).is_empty():
					s.off_to = d
					break
			if s.off_to != Vector3.ZERO:
				break
	var to: Vector3 = s.off_to
	if to == Vector3.ZERO:
		return
	var dv := clampf(1.6 - Knockback.com_velocity(f).dot(to), 0.0, 0.12)
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and not q.missing:
			q.apply_central_impulse(to * dv * q.mass)


static func _floor_at(space: PhysicsDirectSpaceState3D, at: Vector3, skip: Array) -> float:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 2.5, VoxelPart.LAYER_WORLD, skip))
	return INF if hit.is_empty() else float(hit.position.y)


## His rise is over and he is not up: a board of the wreck lies across his back and the wall behind it holds it there. What lies
## about him no longer holds his body (his legs are past it already as he rises), until he has walked clear of it.
static func _past(f: Fighter) -> void:
	var lot := []
	for p: Variant in Breakable.pieces:
		if is_instance_valid(p) and p is CollisionObject3D and (p as Node3D).is_inside_tree() and (p.has_meta("heap_n") or (p as Node3D).global_position.distance_to(f.torso.global_position) < 2.2):
			lot.append(p)
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and not q.missing:
			for p: CollisionObject3D in lot:
				q.add_collision_exception_with(p)
	_let(f, lot, f.torso.global_position)


static func _let(f: Fighter, lot: Array, from: Vector3) -> void:
	f.get_tree().create_timer(0.25, false, true).timeout.connect(func() -> void:
		if not is_instance_valid(f) or not f.is_inside_tree() or not is_instance_valid(f.torso):
			return
		if f.alive and f.torso.global_position.distance_to(from) < 1.6:
			_let(f, lot, from)
			return
		for q: VoxelPart in f.parts:
			if is_instance_valid(q):
				for p: Variant in lot:
					if is_instance_valid(p):
						q.remove_collision_exception_with(p))


## He has struck standing stone: for an instant he stays on it, then he comes off it and goes down along it.
static func stick(fl: Dictionary, normal: Vector3, mps: float) -> void:
	var c := cfg()
	var h := hard(mps)
	fl.stuck = {"t": float((c.stick_s as Array)[0]) + float((c.stick_s as Array)[1]) * h, "slide": float(c.slide_s) * h, "n": normal, "mps": mps}


static func stuck(f: Fighter, fl: Dictionary, dt: float) -> void:
	if not fl.has("stuck"):
		return
	var s: Dictionary = fl.stuck
	if float(s.t) > 0.0:
		s.t = float(s.t) - dt
		var back := -Knockback.com_velocity(f) * minf(1.0, dt * 40.0) + Vector3.UP * f.gravity * dt
		for q: VoxelPart in f.parts:
			if is_instance_valid(q) and not q.severed and not q.missing:
				var trunk := q == f.torso or String(q.part_name).begins_with("thigh")
				q.apply_central_impulse((-q.linear_velocity * minf(1.0, dt * 40.0) + Vector3.UP * f.gravity * dt if trunk else back * 0.4) * q.mass)
		return
	if not s.has("off"):
		s.off = true
		var away: Vector3 = (s.n as Vector3).slide(Vector3.UP).normalized()
		var dv := float(cfg().peel_mps) - Knockback.com_velocity(f).dot(away)
		for q: VoxelPart in f.parts:
			if dv > 0.0 and is_instance_valid(q) and not q.severed:
				q.apply_central_impulse(away * dv * q.mass)
	s.slide = float(s.slide) - dt
	if float(s.slide) <= 0.0:
		fl.erase("stuck")
		return
	# (down along the stone, not dropped: what falls faster than this is held back a little)
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and q.linear_velocity.y < -float(cfg().slide_mps):
			q.apply_central_impulse(Vector3.UP * minf(f.gravity * dt, -float(cfg().slide_mps) - q.linear_velocity.y) * q.mass)


# ------------------------------------------------------------------------------------------------ what is seen and heard

## Every crash of a smash, drawn on every machine: `what` (KINDS) at `at`, `dir` the way he was going (the floor's: along it).
static func show(what: String, at: Vector3, dir: Vector3, mps: float) -> void:
	var h := hard(mps)
	var fx := Fx.current
	if is_instance_valid(fx) and not fx.headless:
		match what:
			"wood":
				fx.burst("dust", at, 10 + int(16 * h), (dir + Vector3.UP * 0.4).normalized(), 0.8 + 0.5 * h, Color(0.6, 0.46, 0.3, 0.35))
				fx.burst("debris", at, 14 + int(26 * h), (dir + Vector3.UP * 0.35).normalized(), 1.0 + 0.9 * h, Color(0.55, 0.38, 0.2))
				Sfx.play("crunch", at, 0.75 + 0.25 * h)
				Sfx.play("thud", at, 0.7 + 0.3 * h)
				Sfx.play("crack", at, 0.35 + 0.4 * h)
				Sfx.play("boom", at, 0.22 * h)
			"stone":
				var out := -dir
				fx.burst("dust", at + out * 0.05, 12 + int(22 * h), (out + Vector3.UP * 0.3).normalized(), 0.8 + 0.6 * h, Color(0.66, 0.62, 0.55, 0.5))
				fx.burst("debris", at + out * 0.05, 12 + int(30 * h), (out + Vector3.UP * 0.4).normalized(), 1.0 + 0.8 * h, Color(0.62, 0.58, 0.5))
				_mark("cracks", at, out, 0.7 + 1.5 * h)
				Sfx.play("thud", at, 1.0)
				Sfx.play("crunch", at, 0.7 + 0.3 * h)
				Sfx.play("boom", at, 0.2 + 0.35 * h)
			"metal":
				# (Bronze that stands: scale and splinters off it, no dust of stone and no crack. Its own voice is the bell's.)
				var off := -dir
				fx.burst("debris", at + off * 0.05, 10 + int(22 * h), (off + Vector3.UP * 0.4).normalized(), 1.0 + 0.8 * h, Color(0.72, 0.45, 0.2))
				Sfx.play("thud", at, 1.0)
				Sfx.play("crunch", at, 0.5 + 0.3 * h)
			"ward":
				var m := DuelMatch.current
				if is_instance_valid(m) and is_instance_valid(m.court) and is_instance_valid(m.court.ward):
					m.court.ward.touched(at, 0.6 + 0.4 * h)
				Sfx.play("thud", at, 0.8)
				Sfx.play("ward_touch", at, 0.6 + 0.4 * h)
			"floor":
				var line := Plough.new()
				fx.add_child(line)
				line.start(at, dir, mps)
				_mark("cracks", at, Vector3.UP, 0.6 + 0.9 * h)
				Sfx.play("thud", at, 0.8 + 0.2 * h)
				Sfx.play("scrape", at, 0.4 + 0.4 * h)
			"snap":
				Sfx.play("whoosh", at, 0.6 + 0.4 * h)
	jolt(what, at, mps)


static func _mark(kind: String, at: Vector3, normal: Vector3, size: float) -> void:
	var d := VfxDirector.current
	if is_instance_valid(d) and is_instance_valid(d.decals):
		d.decals.place(kind, at, normal, size, absi(hash(at.snappedf(0.05))))


## A short kick of the camera and a shake that is over in less than half a second, by the speed: whoever is thrown feels it
## most, the thrower always, others by how near they are. FeelService keeps the player's own setting (off, reduced), and nothing
## here ever stops time.
static func jolt(what: String, at: Vector3, mps: float) -> void:
	var d := VfxDirector.current
	var m := DuelMatch.current
	if not is_instance_valid(d) or d.feel == null or not is_instance_valid(m) or what == "snap" and hard(mps) <= 0.0:
		return
	var h := hard(mps)
	var klass := 1 if what in ["floor", "snap"] or h < 0.3 else (2 if h < 0.75 else 3)
	var me := int(m.opts.get("local_slot", 0))
	var w: Wizard = m.wizard(me)
	if is_instance_valid(w) and is_instance_valid(w.f) and is_instance_valid(w.f.torso) and w.f.torso.global_position.distance_to(at) < 1.1:
		d.feel.victim_kick(klass, Vector3(0, 0, -1))
	else:
		d.feel.impact_near(klass, d.eye_pos().distance_to(at), what != "floor")


## The line he ploughs into the floor, from where he came down on along `dir`, as fast as he slides: dust and chips that jump,
## and a cracked trail. For the eye only.
class Plough extends Node3D:
	var way := Vector3.ZERO
	var v := 0.0
	var gone := 0.0
	var age := 0.0
	var spot := Vector3.ZERO

	func start(at: Vector3, dir: Vector3, mps: float) -> void:
		var c: Dictionary = Tuning.value("party.smash")
		way = dir.slide(Vector3.UP).normalized()
		v = mps * float((c.skid as Array)[0])
		spot = at

	func _physics_process(dt: float) -> void:
		var skid: Array = Tuning.value("party.smash").skid
		age += dt
		var now := v * (1.0 - age / float(skid[1]))
		if now < 1.2 or age >= float(skid[1]):
			queue_free()
			return
		var step := now * dt
		spot += way * step
		gone += step
		if gone < 0.28:
			return
		gone = 0.0
		var fx := Fx.current
		if not is_instance_valid(fx) or fx.headless:
			return
		fx.burst("debris", spot + Vector3.UP * 0.04, 4 + int(now), (Vector3.UP + way * 0.5).normalized(), 0.7 + now * 0.07, Color(0.42, 0.43, 0.5))
		fx.burst("dust", spot + Vector3.UP * 0.04, 4, (Vector3.UP * 0.5 + way).normalized(), 0.6, Color(0.55, 0.54, 0.55, 0.4))
		if is_instance_valid(VfxDirector.current) and is_instance_valid(VfxDirector.current.decals):
			VfxDirector.current.decals.place("swept", spot, Vector3.UP, 0.42, int(gone * 1000.0) + int(age * 1000.0))
