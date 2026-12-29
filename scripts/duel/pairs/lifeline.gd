extends "res://scripts/duel/pairs/pair_cast.gd"
## Life then Telekinesis: LIFELINE. A living vine with a violet hand for a tip. A friend it takes is hauled home at once,
## out of whatever held him, and one cut of his closes. A foe it takes is drawn in slowly on a stretching line: if he
## walks he comes, if he bolts it snaps and lashes him across the part it held. Every form is the same hand on the same
## vine, starting from another place. Fire eats the vine, arcane opens the hand, a blade parts it, the Ward refuses it.
const Cord := preload("res://scripts/duel/pairs/cord.gd")
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const End := preload("res://scripts/duel/pairs/rootline.gd").End
const VINE := [Color("2fae58"), Color("57d977"), Color("1d7a3f")]
const LEAF := [Color("9bf58a"), Color("6fe27a")]
const BUD := Color("fff0b8")
var hauls: Array = []
var stands: Array = []               # {at, r, kind, vox, seen}: a hedge, a snare or a sapling that throws lines of its own
var pod: SolidPieces.Piece
var opened := false
var hold_t := 0.0
var beam_cord: Cord
var self_haul := {}


func start() -> void:
	super()
	opened = true


func release_look() -> Dictionary:
	return {"chunks": [VINE[0], VINE[1], VINE[2]] + LEAF, "sparks": [BUD, Color("d9b3ff")], "shape": "leaf", "light": VINE[1], "n": 24}


func bolt() -> void:
	pod = throw_body("life", budget * float(cfg.pod_k), _caught, _pod_cubes)
	var c := _cord(func(): return ev.caster.tip(), func(): return pod.pos if pod != null else ev.tip)
	c.grow_s = 0.01
	hauls.append({"cord": c, "end": null, "to": func(): return ev.caster.tip(), "flying": true, "age": 0.0})
	cue("vine_out", ev.tip)


func _caught(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	var h: Dictionary = hauls[0]
	h.flying = false
	var c: Cord = h.cord
	if p.ward_hit:
		c.part(Cord.N - 3, false)
		note("ward")
		return
	if hit.body and home.can_hit(hit.fighter):
		_take(h, hit.fighter, hit.part, hit.at)
	elif hit.collider is RigidBody3D:
		h.end = End.make(hit.collider, hit.at)      # a loose thing is fetched, that is what a hand is for
		_bind(h)
	else:
		note("missed")
		c.part(Cord.N - 3, false)


func beam() -> void:
	# Held: the hand goes where he looks, and once it has somebody the same aim steers him round what is in the way.
	beam_cord = _cord(func(): return ev.caster.tip(), _reach_point)
	beam_cord.grow_s = 0.32
	hauls.append({"cord": beam_cord, "end": null, "to": _steer_point, "flying": true, "held": true, "age": 0.0, "span": by_size("reach_m")})
	cue("vine_out", ev.tip)


func burst() -> void:
	# A fan of hands: the nearest friend in it is brought home, and with none there the nearest foe is taken.
	_grab_nearest(ev.tip, float(cfg.fan_deg), by_size("fan_m"), 5)


func nova() -> void:
	# Hands on every side. Each one brings its man a single step.
	var r := spec.radius_m * float(cfg.nova_k)
	var at := source.torso.global_position
	var used := 0
	for f: Fighter in Growth.bodies():
		if f == source or not _within(f, at, r):
			continue
		var h := _throw_line(f, func(): return source.torso.global_position)
		if h.is_empty():
			continue
		h.step_m = float(cfg.nova_step_m) * (1.0 if friend(f) else 0.5)
		used += 1
	for i in range(used, 8):
		var a := TAU * i / 8.0
		var goal := at + Vector3(cos(a), -0.25, sin(a)) * r
		_empty_hand(func(): return source.torso.global_position, goal)
	cue("vine_out", at)


func wall() -> void:
	var way := flat_aim()
	var side := way.cross(UP).normalized()
	var spot := ground(ev.lock_point + UP * 0.2)
	if spot.is_finite():
		lasting = true
		for i in int(cfg.hedge_vines):
			var x := lerpf(-1.0, 1.0, float(i) / (int(cfg.hedge_vines) - 1)) * spec.radius_m * float(cfg.hedge_k)
			var foot := ground(spot + side * x)
			if foot.is_finite():
				stands.append({"kind": "wall", "at": foot, "r": float(cfg.hedge_reach_m), "tall": 1.9 + 0.25 * sin(i * 2.1), "to": foot - way * float(cfg.hedge_through_m), "seen": {}, "turn": i * 1.3, "born": 0.05 * i})
		cue("vine_out", spot)


func rune() -> void:
	var spot := ground(ev.lock_point + UP * 0.2)
	if spot.is_finite():
		lasting = true
		stands.append({"kind": "rune", "at": spot, "r": spec.radius_m, "tall": 0.0, "to": null, "seen": {}, "turn": 0.0, "born": 0.0})
		cue("vine_out", spot)


func raise() -> void:
	var spot := ground(ev.lock_point + UP * 0.2)
	if spot.is_finite():
		lasting = true
		stands.append({"kind": "raise", "at": spot, "r": by_size("sapling_m"), "tall": 1.75, "to": spot, "seen": {}, "turn": 0.0, "born": 0.0})
		cue("vine_out", spot)


func imbue() -> void:
	# The hand takes hold of the place he looks at and the vine brings him there. It is paid like any escape: one dash.
	var dodge := DuelDodge.of(ev.caster)
	var goal := ev.lock_point
	if dodge == null or not dodge.can_dash() or goal.distance_to(source.torso.global_position) < 1.5:
		note("no_dash")
		return
	dodge.charges -= 1
	dodge.refill.append(0.0)
	goal = source.torso.global_position + (goal - source.torso.global_position).limit_length(by_size("reach_m"))
	var c := _cord(func(): return source.torso.global_position, func(): return goal)
	self_haul = {"cord": c, "goal": goal, "left": float(cfg.self_s)}
	cue("vine_out", goal)


# ------------------------------------------------------------------------------------------------ taking hold

func _within(f: Fighter, at: Vector3, r: float) -> bool:
	return (home.can_hit(f) or friend(f)) and is_instance_valid(f.torso) and f.torso.global_position.distance_to(at) <= r \
		and sees(at, f.torso.global_position)


func _cord(a: Callable, b: Callable) -> Cord:
	var c := Cord.new()
	c.from_fn = a
	c.to_fn = b
	c.skin = _skin
	c.thick = by_size("thick_m")
	c.owner_f = source
	c.crossed.connect(_crossed.bind(c))
	add_child(c)
	return c


func _throw_line(f: Fighter, to: Callable) -> Dictionary:
	var part: VoxelPart = f.torso
	var from: Vector3 = to.call()
	if not friend(f) and warded(f, from.direction_to(part.global_position), part.global_position, "life"):
		return {}
	var h := {"cord": _cord(to, func(): return f.torso.global_position if is_instance_valid(f) and is_instance_valid(f.torso) else from), "end": null, "to": to, "flying": false, "age": 0.0}
	hauls.append(h)
	_take(h, f, part, part.global_position)
	return h


func _empty_hand(from: Callable, goal: Vector3) -> void:
	var c := _cord(from, func(): return goal)
	hauls.append({"cord": c, "end": null, "to": from, "flying": false, "empty": true, "age": 0.0})


func _grab_nearest(at: Vector3, half_deg: float, r: float, fan: int) -> void:
	var best: Fighter
	for want_friend in [true, false]:
		for f: Fighter in Growth.bodies():
			if f == source or friend(f) != want_friend or not _within(f, at, r) \
					or rad_to_deg((f.torso.global_position - at).slide(UP).angle_to(flat_aim())) > half_deg:
				continue
			if best == null or f.torso.global_position.distance_to(at) < best.torso.global_position.distance_to(at):
				best = f
		if best != null:
			break
	if best != null:
		_throw_line(best, func(): return ev.caster.tip())
	for i in fan:
		var a := deg_to_rad(half_deg) * (2.0 * i / (fan - 1) - 1.0)
		if best == null or absf(a) > 0.2:
			_empty_hand(func(): return ev.caster.tip(), at + ev.aim_dir.rotated(UP, a) * r * 0.8)
	cue("vine_out", at)


func _take(h: Dictionary, f: Fighter, part: VoxelPart, at: Vector3) -> void:
	h.end = End.make(part, at, f)
	h.friend = friend(f)
	if h.friend:
		_free(f)
		if preload("res://scripts/duel/pairs/false_target.gd").spend(f,at):
			note("decoy",f)
		else:
			_close_cut(f)
	else:
		if not RuneTrap.claim_control(f, float(cfg.foe_s)):
			note("immune")
			(h.cord as Cord).part(Cord.N - 3, false)
			return
		h.claimed = f.get_instance_id()
		strike(f, part, at, (at - (h.to.call() as Vector3)).normalized(), budget * float(cfg.touch_k), "life")
	_bind(h)


func _bind(h: Dictionary) -> void:
	h.flying = false
	h.age = 0.0
	h.rest = (h.to.call() as Vector3).distance_to(h.end.at())
	var held: End = h.end
	(h.cord as Cord).to_fn = func(): return held.at() if held.ok() else (h.cord as Cord).pos[-1]     # it goes where he goes
	note("held", h.end.fighter)
	cue("hand_close", h.end.at())


## Everything of ours that holds him lets go, and so does the slow it left.
func _free(f: Fighter) -> void:
	for g: Node in get_tree().get_nodes_in_group("pair_grips"):
		if g.f == f:
			g.release("rescued")
	f.slow_timer = 0.0
	f.reel_t = 0.0


func _close_cut(f: Fighter) -> void:
	var worst: VoxelPart
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing and not SpellHits.cauterized(p) and p.bleed + p.artery > 0.0 and (worst == null or p.bleed + p.artery > worst.bleed + worst.artery):
			worst = p
	if worst != null and not preload("res://scripts/duel/pairs/life_suture.gd").extract(worst):
		worst.bleed = 0.0
		worst.artery = 0.0
		note("closed", String(worst.part_name))


# ------------------------------------------------------------------------------------------------ each step

func _reach_point() -> Vector3:
	var h: Dictionary = hauls[0]
	if h.end != null and h.end.ok():
		return h.end.at()
	var hand := ev.caster.tip()
	var aim: Vector3 = ((ev.aim_fn.call() as Vector3) - hand).normalized() if ev.aim_fn.is_valid() else ev.aim_dir
	var c := SpellPhysics.beam_contact(hand, hand + aim * float(h.span) * (beam_cord.reach if beam_cord != null else 0.1), source)
	h.contact = c
	return c.at if not c.is_empty() else hand + aim * float(h.span) * (beam_cord.reach if beam_cord != null else 0.1)


func _steer_point() -> Vector3:
	var h: Dictionary = hauls[0]
	var hand := ev.caster.tip()
	var aim: Vector3 = ((ev.aim_fn.call() as Vector3) - hand).normalized() if ev.aim_fn.is_valid() else ev.aim_dir
	return hand + aim * maxf(1.4, float(h.get("rest", 3.0)) - 0.4)


func step(dt: float) -> void:
	var met := meet_friend(pod)
	if not met.is_empty():
		_caught(pod, met)
	hold_t += dt
	for h: Dictionary in hauls:
		h.age = float(h.age) + dt
		var c: Cord = h.cord
		c.step(dt)
		if c.alive() and h.end == null:
			_snag(h)
		if not c.alive():
			_unclaim(h)
			continue
		if h.get("held", false):
			_held_beam(h)
		if h.get("empty", false):
			if float(h.age) > float(cfg.empty_s):
				c.part(Cord.N - 3, false)
		elif h.end != null:
			_haul(h, dt)
		elif h.flying and pod != null and not pod.in_flight() and not h.get("held", false):
			c.part(Cord.N - 3, false)
	for s: Dictionary in stands:
		_watch_stand(s)
	if not self_haul.is_empty():
		_haul_self(dt)


## The vine behind the hand is as solid as the hand. A body that steps into it before it has hold of anybody is the body it
## winds round: nobody stands with a rope through his chest.
func _snag(h: Dictionary) -> void:
	var c: Cord = h.cord
	var space := get_world_3d().direct_space_state
	var skip: Array[RID] = []
	for p: VoxelPart in source.parts:
		if is_instance_valid(p):
			skip.append(p.get_rid())
	for i in range(1, Cord.N):
		if c.pos[i].distance_squared_to(c.pos[i - 1]) < 0.0001:
			continue
		var q := PhysicsRayQueryParameters3D.create(c.pos[i - 1], c.pos[i], VoxelPart.LAYER_BODY, skip)
		q.hit_from_inside = true
		var hit := space.intersect_ray(q)
		var part: VoxelPart = hit.collider as VoxelPart if not hit.is_empty() else null
		if part == null or part.severed or not is_instance_valid(part.fighter) or part.fighter == source \
				or not (home.can_hit(part.fighter) or friend(part.fighter)):
			continue
		if pod != null and h.flying:
			pod.state = SolidPieces.GONE
		h.empty = false
		var way := c.pos[0].direction_to(c.pos[i])
		if not friend(part.fighter) and warded(part.fighter, way, c.pos[i], "life"):
			c.part(i, false)
			note("ward")
			return
		note("snagged", part.fighter)
		_take(h, part.fighter, part, c.pos[i])
		return


func _held_beam(h: Dictionary) -> void:
	var c: Cord = h.cord
	if hold_t > spec.duration_s or (ev.held_fn.is_valid() and not bool(ev.held_fn.call())) or not source.alive:
		c.part(2, false)
		return
	var hit: Dictionary = h.get("contact", {})
	if h.end != null or hit.is_empty():
		return
	var part := hit.collider as VoxelPart
	if part != null and is_instance_valid(part.fighter) and part.fighter != source and (home.can_hit(part.fighter) or friend(part.fighter)):
		var way := ev.caster.tip().direction_to(hit.at)
		if not friend(part.fighter) and warded(part.fighter, way, hit.at, "life"):
			c.part(Cord.N - 3, false)
			return
		_take(h, part.fighter, part, hit.at)


func _haul(h: Dictionary, dt: float) -> void:
	var c: Cord = h.cord
	var e: End = h.end
	if not e.ok():
		c.part(Cord.N - 3, false)
		return
	var to: Vector3 = h.to.call()
	var gap := to.distance_to(e.at())
	var way := (to - e.at()).slide(UP)
	var kind := bool(h.get("friend", false))
	var speed: float = cfg.friend_mps if kind or e.fighter == null else cfg.foe_mps
	h.rest = maxf(float(cfg.near_m), float(h.rest) - speed * dt)
	var stretch := maxf(0.0, gap - float(h.rest))
	c.pull = move_toward(c.pull, clampf(stretch / float(cfg.full_stretch_m), 0.15, 1.0), dt * 6.0)
	var came := maxf(0.0, float(h.get("from", gap)) - gap)
	h.from = maxf(float(h.get("from", gap)), gap)
	if way.length() <= float(cfg.near_m) or came >= float(h.get("step_m", INF)) or float(h.age) > float(cfg.friend_s if kind else cfg.foe_s):
		note("home", came)
		c.part(Cord.N - 3, false)
		return
	if not kind and e.fighter != null:
		# The line stretches with him. Faster than it can grow and it goes, and the loose end takes its toll.
		var away := -e.fighter.torso.linear_velocity.dot(way.normalized())
		if away > float(cfg.snap_mps) or stretch > float(cfg.snap_m) or DuelDodge.passing(e.fighter):
			_snap(h, way)
			return
		haul(e, way, float(cfg.foe_N) * clampf(0.25 + stretch / float(cfg.full_stretch_m), 0.0, 1.0) * dt, speed)
	else:
		if e.fighter != null:
			_free(e.fighter)
			Knockback._hold_hat(e.fighter)     # a rescue costs him nothing, his hat neither
			if _vault(e.fighter, way.normalized(), h):
				return
		haul(e, way, float(cfg.friend_N) * dt, speed)
	var beat := int(float(h.age) / float(cfg.beat_s))
	if beat != int(h.get("beat", -1)):
		h.beat = beat
		if beat > 0:
			cue("vine_haul", e.at())
			if not kind and e.fighter != null and way.length() > float(cfg.near_m):
				# Heave: every pull on the vine takes him off his balance, a stumble toward the caster.
				Knockback.push_only(e.fighter, float(cfg.heave_mps) * Knockback.body_mass(e.fighter) / maxf(0.2, Knockback.school_k("life")), way.normalized(), e.at(), "life")
				note("heaved", came)


## Feet are planted, not swept: a man pulled at a low thing would slide his shins through it. He jumps it instead, with his own
## legs and the vine's lift. True while the pull has to wait for his feet.
func _vault(f: Fighter, way: Vector3, h: Dictionary) -> bool:
	var it := thing_ahead(f, way, float(cfg.vault_look_m))
	if it.is_empty():
		return false
	var near := float(it.near)
	if float(it.tall) > float(cfg.vault_top_m):
		return near < float(cfg.vault_wait_m)     # (too high to jump: he comes up against it and stays outside it)
	if f.on_ground and f.jump_t <= 0.0:
		var w := f.get_parent() as Wizard
		if w != null and w.jump():
			note("vaulted", f)
	h.age = maxf(0.0, float(h.get("age", 0.0)) - get_physics_process_delta_time())     # (the leap is not taken off his time)
	var feet := minf((f.by_name["shinL"] as VoxelPart).global_position.y, (f.by_name["shinR"] as VoxelPart).global_position.y)
	return near < float(cfg.vault_wait_m) and feet < f.ground_level + float(it.tall)


func _snap(h: Dictionary, way: Vector3) -> void:
	var e: End = h.end
	var part := e.host as VoxelPart
	note("snapped", String(part.part_name))
	(h.cord as Cord).part(Cord.N / 2, true)
	if e.fighter != null:     # the loose end whips him the way he was running
		pay_off(e.fighter, -way.normalized() + UP * 0.1, float(cfg.whip_mps), {"kind": "smoulder", "linger_s": 0.1}, "life")
	strike(e.fighter, part, e.at(), way.normalized(), budget * float(cfg.lash_k), "life")
	cue("vine_snap", e.at())


func _unclaim(h: Dictionary) -> void:
	if h.has("claimed"):
		RuneTrap._cc_until[h.claimed] = RuneTrap.clock() + Tuning.f("defense.cc_immunity_s")
		h.erase("claimed")


func _watch_stand(s: Dictionary) -> void:
	if age < float(s.born) + float(cfg.root_s) or age > spec.duration_s or retired:
		return
	for f: Fighter in Growth.bodies():
		var id := f.get_instance_id()
		if s.seen.has(id) or not (home.can_hit(f) or friend(f)):
			continue
		if f == source and s.kind == "raise" and age < 1.0:
			continue
		var d := flat_gap(f, s.at)
		if d > float(s.r) or (s.kind == "rune" and f.in_air()):
			continue
		for other: Dictionary in stands:
			other.seen[id] = true
		var to: Callable
		if s.kind == "rune":
			if f == source:
				s.seen.erase(id)
				continue
			to = func(): return ev.caster.tip() if is_instance_valid(source.torso) else s.at
		elif s.kind == "wall":
			var goal: Vector3 = s.to + UP * 0.9
			to = func(): return goal
		else:
			var trunk: Vector3 = s.at + UP * 1.0
			to = func(): return trunk
		var h := _throw_line(f, to)
		if not h.is_empty():
			note("sprung", f)
			if s.kind == "rune":
				s.r = 0.0
				s.spent = age


func _haul_self(dt: float) -> void:
	var c: Cord = self_haul.cord
	c.step(dt)
	if not c.alive():
		if c.done():
			self_haul = {}
		return
	if c.reach < 1.0:
		return
	c.pull = 1.0
	self_haul.left = float(self_haul.left) - dt
	var way: Vector3 = (self_haul.goal - source.torso.global_position as Vector3).slide(UP)
	if way.length() < float(cfg.near_m) or float(self_haul.left) <= 0.0 or not source.alive:
		c.part(Cord.N - 3, false)
		note("home", source)
		return
	if _vault(source, way.normalized(), self_haul):
		return
	haul(End.make(source.torso, source.torso.global_position, source), way, float(cfg.friend_N) * dt, float(cfg.friend_mps))


# ------------------------------------------------------------------------------------------------ counters

func _crossed(p: SolidPieces.Piece, at: Vector3, i: int, c: Cord) -> void:
	var sharp := p.kind == "cut" or p.school == "blades" or 0.5 * p.mass_kg * p.vel.length_squared() >= Tuning.f("tether.cut_J")
	if p.school in ["fire", "arcane"] or sharp:
		c.part(i, false)
		note("burnt" if p.school == "fire" else ("opened" if p.school == "arcane" else "cut"), at)
		cue("wildfire_catch" if p.school == "fire" else "vine_snap", at)


func free_life_bond(f: Fighter) -> bool:
	if not is_instance_valid(f):
		return false
	var rescued := false
	for h: Dictionary in hauls:
		if h.end == null or h.end.fighter != f or h.get("friend", false) or not h.cord.alive():
			continue
		h.cord.part(Cord.N - 3, false)
		_unclaim(h)
		note("rescued", f)
		rescued = true
	return rescued


func _part_near(at: Vector3, r: float, why: String) -> void:
	for h: Dictionary in hauls:
		var c: Cord = h.cord
		var i := c.near(at)
		if c.alive() and c.pos[i].distance_to(at) <= r:
			c.part(i, false)
			note(why, at)
	for s: Dictionary in stands:
		if (s.at as Vector3).distance_to(at) <= r and not s.has("spent"):
			s.r = 0.0
			s.spent = age
			note(why, at)


func flame(at: Vector3, r: float) -> void: _part_near(at, r, "burnt")
func arcane(at: Vector3, r: float) -> void: _part_near(at, r, "opened")
func blade(_a: Vector3, b: Vector3, r: float) -> void: _part_near(b, r, "cut")


func over() -> bool:
	if not self_haul.is_empty() or not opened:
		return false
	for h: Dictionary in hauls:
		if not (h.cord as Cord).done():
			return false
	return stands.is_empty() or age > spec.duration_s + 0.6 or stands.all(func(s): return s.has("spent") and age - float(s.spent) > 0.8) or retired


func _exit_tree() -> void:
	for h: Dictionary in hauls:
		_unclaim(h)


# ------------------------------------------------------------------------------------------------ the look

func _pod_cubes(t: float, _v: float) -> Array:
	var out := []
	Hand.cubes(out, Transform3D(Basis(Vector3.FORWARD, sin(t * 6.0) * 0.25), Vector3(0, 0, -0.05)), by_size("hand_m"), 0.12 + 0.10 * sin(t * 14.0))
	_wrist(out, Transform3D(Basis.IDENTITY, Vector3(0, 0, by_size("hand_m") * 0.42)), t)
	return out


## Leaves and tendrils bound round the wrist: life made this arm.
func _wrist(out: Array, tr: Transform3D, t: float) -> void:
	for i in 14:
		var a := TAU * i / 7.0 + t * 2.0
		var r := by_size("hand_m") * 0.26
		out.append(VoxelShape.cube(tr * Vector3(cos(a) * r, sin(a) * r, 0.05 * (i % 3) + 0.03 * i / 7.0), 0.065, LEAF[i % 2] if i % 3 == 0 else VINE[i % 3], 0.25))


func _skin(c: Cord, out: Array) -> void:
	var stretch := c.pull
	var w := c.thick * (1.0 - 0.32 * stretch)
	var n := Cord.N
	for i in range(1, n):
		if not c.alive() and i == c.cut_i:
			continue
		var a := c.pos[i - 1]
		var b := c.pos[i]
		var run := a.distance_to(b)
		if run < 0.002:
			continue
		var axis := (b - a) / run
		var side := axis.cross(UP).normalized() if absf(axis.y) < 0.98 else Vector3.RIGHT
		var lift := side.cross(axis)
		var steps := maxi(1, ceili(run / (w * 1.1)))
		for j in steps:
			var u := (float(i - 1) + (j + 0.5) / steps) / (n - 1)
			var p := a.lerp(b, (j + 0.5) / steps)
			for k in 2:
				var turn := u * 34.0 + PI * k
				var col: Color = VINE[(i + j + k) % 3]
				# A swell of light runs home along it with every haul.
				var pulse := maxf(0.0, 1.0 - absf(fposmod(u + c.age * 1.9, 1.0) - 0.5) * 9.0) * stretch
				out.append(VoxelShape.cube(p + (side * cos(turn) + lift * sin(turn)) * w * 0.52, w * (1.0 + 0.55 * pulse), col.lerp(Color("d8ffb0"), maxf(pulse, stretch * 0.25)), 0.22 + 1.1 * pulse))
		if i % 2 == 0:
			# Leaves open along it as it works, in pairs.
			var born := clampf((c.reach * n - i) * 0.35, 0.0, 1.0)
			for f in [-1.0, 1.0]:
				var stem: Vector3 = b + side * f * w * 1.1
				for k in 3:
					out.append(VoxelShape.cube(stem + (side * f * (0.7 + 0.5 * k) + lift * (0.45 - 0.2 * absf(k - 1)) + axis * 0.25 * k) * w, w * (1.05 - 0.22 * k) * born, LEAF[k % 2], 0.28))
			if i % 6 == 0:
				out.append(VoxelShape.cube(b + lift * w * 1.3, w * 0.8 * born, BUD, 0.9))
	if c.alive() and c.reach > 0.3 and not (pod != null and pod.in_flight()):
		var tip := c.pos[n - 1]
		var way := (tip - c.pos[n - 5])
		if way.length() > 0.01:
			var tr := Hand.facing(tip - way.normalized() * 0.05, way)
			var holding := hauls.any(func(h): return h.cord == c and h.end != null)
			Hand.cubes(out, tr, by_size("hand_m"), 0.85 + 0.12 * stretch if holding else 0.15, 1.0 + 0.5 * stretch)
			_wrist(out, tr * Transform3D(Basis.IDENTITY, Vector3(0, 0, by_size("hand_m") * 0.42)), c.age)


func _process(_dt: float) -> void:
	if stands.is_empty() or DisplayServer.get_name() == "headless":
		return
	for s: Dictionary in stands:
		if not s.has("vox"):
			s.vox = VoxelShape.new()
			(s.vox as VoxelShape).physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(s.vox)
		var out := []
		var grow := clampf((age - float(s.born)) / float(cfg.root_s), 0.0, 1.0)
		grow = 1.0 - pow(1.0 - grow, 3.0)
		var at: Vector3 = s.at
		if s.kind == "rune":
			_snare_cubes(out, at, float(spec.radius_m) * grow, s.has("spent"))
		else:
			_stem_cubes(out, at, float(s.tall) * grow, s.kind == "raise", float(s.turn))
		(s.vox as VoxelShape).set_cubes(out)
		var gone := maxf(age - spec.duration_s, age - float(s.spent) if s.has("spent") else -1.0)
		(s.vox as VoxelShape).set_fade(clampf(1.0 - gone / 0.6, 0.0, 1.0))


## A coil of vine sunk in the paving round an open violet palm that waits, fingers up.
func _snare_cubes(out: Array, at: Vector3, r: float, spent: bool) -> void:
	for i in 96:
		var u := i / 96.0
		var a := TAU * 3.0 * u + age * 0.15
		var p := at + Vector3(cos(a), 0, sin(a)) * r * (0.35 + 0.65 * u) + UP * (0.03 + 0.02 * sin(i * 1.7))
		out.append(VoxelShape.cube(p, 0.075, VINE[i % 3], 0.2))
		if i % 5 == 0:
			out.append(VoxelShape.cube(p + UP * 0.06 + Vector3(cos(a), 0, sin(a)) * 0.05, 0.085, LEAF[i % 2], 0.3))
		if i % 12 == 0:
			out.append(VoxelShape.cube(p + UP * 0.07, 0.05, Color("d9b3ff"), 1.4))
	if not spent:
		Hand.cubes(out, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at + UP * (0.12 + 0.02 * sin(age * 2.6))), r * 0.75, 0.12 + 0.12 * sin(age * 1.7), 1.0)


## A living stem that ends in a hand; a sapling carries three.
func _stem_cubes(out: Array, at: Vector3, tall: float, tree: bool, turn: float) -> void:
	var n := int(tall / 0.07)
	var w := 0.17 if tree else 0.10
	for i in n:
		var u := float(i) / maxf(1.0, n)
		var sway := Vector3(sin(age * 1.8 + turn + u * 2.0), 0, cos(age * 1.4 + turn + u * 2.3)) * 0.13 * u
		for k in 3 if tree else 2:
			var a := u * 11.0 + TAU * k / (3.0 if tree else 2.0) + turn
			out.append(VoxelShape.cube(at + UP * tall * u + sway + Vector3(cos(a), 0, sin(a)) * w * 0.5 * (1.1 - 0.4 * u), w * (0.95 - 0.35 * u), VINE[(i + k) % 3], 0.15))
		if i % 4 == 1:
			var a := i * 2.4 + turn
			var d := Vector3(cos(a), 0.35, sin(a))
			for k in 3:
				out.append(VoxelShape.cube(at + UP * tall * u + sway + d * (w * 0.6 + 0.07 * k), 0.10 - 0.018 * k, LEAF[k % 2], 0.28))
	var top := at + UP * tall
	for k in 3 if tree else 1:
		var a := TAU * k / 3.0 + turn + sin(age * 0.8) * 0.3
		var way := Vector3(cos(a), 0.9 if tree else 1.6, sin(a)) if tree else (Vector3(sin(turn + age * 0.9), 1.5, cos(turn + age * 0.9)))
		Hand.far_cubes(out, Hand.facing(top + way.normalized() * 0.16 + Vector3(sin(age * 1.8 + turn + 2.0), 0, cos(age * 1.4 + turn + 2.3)) * 0.13, way), by_size("hand_m") * 0.8, 0.25 + 0.2 * sin(age * 2.0 + k + turn), 0.9)


## Where a bot at `at` would be caught (see UniquePairs.hazard).
func hazard(at: Vector3) -> Vector3:
	for s: Dictionary in stands:
		if not s.has("spent") and near_flat(s.at, at, float(s.r)):
			return s.at
	return Vector3.INF
