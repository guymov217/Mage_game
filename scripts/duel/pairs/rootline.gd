extends "res://scripts/duel/pairs/pair_cast.gd"
## Nature Tether: a living root between two things. A seed pod bites what it meets; a root shoves out of the floor and
## takes hold of the bitten end by itself. A tap on wood, stone or a loose thing within the window plants the other end
## there instead. It draws in and DOWN: he is hauled bent toward the ground and cannot leap away.
## It is wood: a blade parts it, and any flame that touches it (the caster's own Wildfire too) runs along it to both ends.
var roots: Growth
var pod: SolidPieces.Piece
var cord: Dictionary
var held: End                        # the bitten thing
var base: End                        # where the root stands
var state := "fly"                   # fly, waiting, tied, dead
var window := 0.0
var left := 0.0
var rest := 0.0
var rise := 0.0
var tense := 0.0
var short := 0.0
var dead_t := 0.0
var _cc := 0


class End:
	var host: Node3D
	var local := Vector3.ZERO
	var fighter: Fighter

	static func make(node: Node3D, where: Vector3, f: Fighter = null) -> End:
		var e := End.new()
		e.host = node
		e.local = node.to_local(where)
		e.fighter = f
		return e

	func at() -> Vector3:
		return host.to_global(local)

	func ok() -> bool:
		if not is_instance_valid(host) or not host.is_inside_tree() or (host is Breakable and host.broken):
			return false
		if host is VoxelPart:
			return not host.severed and not host.missing and is_instance_valid(fighter) and fighter.alive and is_instance_valid(fighter.torso)
		return true

	func moves() -> bool:
		return fighter != null or (host is RigidBody3D and not host.freeze)


func start() -> void:
	cord = Grammar.extras(spec).get("tether", {})
	if cord.is_empty():
		return
	left = spec.duration_s
	pod = throw_body("nature", minf(budget, budget * Tuning.f("tether.head_power") * 2.0), _bit, _pod_cubes)
	cue("root_creep", ev.tip)


func release_look() -> Dictionary:
	return {"chunks": [Color("5d4a26"), Color("6f5b30"), Color("4caf50"), Color("7ed957")], "shape": "leaf", "light": Color("9fd65a"), "n": 24}


func _pod_cubes(t: float, _v: float) -> Array:
	var out := []
	for i in 22:
		var y := 1.0 - 2.0 * (i + 0.5) / 22.0
		var a := i * 2.39996 + t * 7.0
		var r := sqrt(1.0 - y * y)
		var thorn := i % 4 == 0
		out.append(VoxelShape.cube(Vector3(cos(a) * r, y, sin(a) * r) * (0.17 if thorn else 0.12), 0.055 if thorn else 0.095, Color("e6d9a4") if thorn else [Color("5d4a26"), Color("6f9a35"), Color("4a3a1e")][i % 3], 0.0))
	for k in 16:
		var u := k / 15.0
		out.append(VoxelShape.cube(Vector3(sin(t * 21.0 - k * 0.7) * 0.09 * u, cos(t * 17.0 - k * 0.6) * 0.09 * u, 0.12 + u * 1.3), 0.075 * (1.0 - u * 0.55), Color("6f9a35") if k % 4 == 1 else Color("5d4a26"), 0.0))
		if k % 5 == 3:
			out.append(VoxelShape.cube(Vector3(0.07, 0.05 + sin(t * 21.0 - k) * 0.05, 0.12 + u * 1.3), 0.085, Color("7ed957"), 0.12))
	return out


func _bit(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if p.ward_hit or not hit.get("first", false) or hit.get("curtain", false) or held != null:
		return
	var at: Vector3 = hit.at
	if hit.body and home.can_hit(hit.fighter):
		held = End.make(hit.part, at, hit.fighter)
	else:
		var host: Node3D = SolidPieces.breakable_of(hit.collider)
		held = End.make(host if host != null else hit.collider as Node3D, at)
	window = float(cord.second_end_s)
	_hand().set_meta(&"tether_tap", _tap)
	note("bit", at)
	if held.fighter != null:
		_plant_below()
	else:
		state = "waiting"


## No second end is needed: the root comes out of the floor beside him, on the side it will pull him to.
func _plant_below() -> void:
	var at := held.at()
	var back := (source.torso.global_position - at).slide(UP).normalized()
	for d: float in [float(cfg.plant_m), float(cfg.plant_m) * 0.5, 0.0]:
		var g := ground(at + back * d, 4.0)
		if g.is_finite() and sees(g + UP * 0.3, at + back * 0.3):
			_tie(End.make(court.floor_body, g))
			return
	_die("no_ground")


func _tap(stroke: Stroke, lock: Vector3) -> bool:
	if window <= 0.0 or state == "dead" or not held.ok() or ev.hand != stroke.hand:
		return false
	if StrokeFeatures.new(stroke).max_excursion >= Tuning.f("casting.echo_move_max_frac"):
		return false   # (a new drawing, not a tap)
	var from := source_tip()
	var ray := PhysicsRayQueryParameters3D.create(from, lock + from.direction_to(lock) * 0.08, SolidPieces.mask(), home.room.own_rids(source.slot))
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or held.at().distance_to(hit.position) > float(cord.max_length_m):
		return true
	var part := hit.collider as VoxelPart
	var other: End
	if part != null:
		if not home.can_hit(part.fighter) or part.fighter == held.fighter or warded(part.fighter, from.direction_to(hit.position), hit.position, "nature"):
			return true
		other = End.make(part, hit.position, part.fighter)
	else:
		var host: Node3D = SolidPieces.breakable_of(hit.collider)
		other = End.make(host if host != null else hit.collider as Node3D, hit.position)
	if other.host == held.host or not (held.moves() or other.moves()):
		return true
	if other.fighter != null:     # the man is always the bitten end
		var was := held
		held = other
		other = was
	note("planted", hit.position)
	_tie(other)
	return true


func source_tip() -> Vector3:
	return ev.caster.tip()


func _tie(other: End) -> void:
	base = other
	if held.fighter != null and _cc == 0:
		if DuelDodge.passing(held.fighter) or not RuneTrap.claim_control(held.fighter, left):
			_die("immune")
			return
		_cc = held.fighter.get_instance_id()
	rest = base.at().distance_to(held.at())
	rise = 0.0
	short = 0.0
	if roots != null:
		roots.queue_free()
	roots = Growth.new(cfg, rng.randi(), source)
	add_child(roots)
	var n := int(cfg.links)
	var last_i := -1
	for i in n:
		last_i = roots.add(base.at(), last_i, by_size("girths_m") * lerpf(1.35, 0.75, float(i) / n))
	if roots.art != null:
		roots.art.moving = true
		roots.art.leafy = 1.5
	# Buttress roots hold the foot of it to the ground.
	if base.host == court.floor_body:
		for i in 4:
			roots.arm(0, Vector3.FORWARD.rotated(UP, TAU * i / 4.0 + 0.4), float(cfg.buttress_m), {"grab": false, "mps": 4.0})
	state = "tied"
	note("tied", rest)
	cue("root_burst", base.at())


func step(dt: float) -> void:
	if window > 0.0 and state != "fly":
		window -= dt
		if window <= 0.0:
			_shut()
			if state == "waiting":
				_die("alone")
	if state == "tied":
		_pull(dt)
	if roots != null:
		roots.tick(dt)
	if state == "dead":
		dead_t += dt
	elif state == "fly" and (pod == null or not pod.in_flight()) and held == null:
		_die("missed")


func _pull(dt: float) -> void:
	left -= dt
	if not held.ok() or not base.ok():
		_die("lost")
		return
	if left <= 0.0:
		_die("time")
		return
	if held.fighter != null and DuelDodge.passing(held.fighter) and spec.size_class <= Tuning.i("tether.dodge_snaps_max_size"):
		_die("dodge")
		return
	var a := base.at()
	var b := held.at()
	rise = minf(1.0, rise + dt / float(cfg.grow_s))
	_pose(a, b, dt)
	if _crossed():
		return
	for i in int(cfg.links):
		if roots.state[i] == Growth.CHAR:
			_die("burnt")
			return
	if rise < 1.0:
		return
	if not told.has("jerk"):
		# The line snaps straight: one hard yank off his balance, and the stone cracks where the foot of it holds.
		note("jerk", age)
		if base.host == court.floor_body:
			home.scar.mark(a, 0.55, "soil")
		if held.fighter != null:
			pay_off(held.fighter, (a - b).slide(UP).normalized(), float(cfg.jerk_mps), {"kind": "smoulder", "linger_s": 0.1}, "nature")
			cue("root_burst", a)
	var gap := a.distance_to(b)
	var smallest := float(cord.min_length_m)
	rest = maxf(smallest, rest - float(cord.reel_mps) * dt)
	var spring := float(cord.break_n) / maxf(smallest, float(cord.max_length_m) * 0.25)
	tense = maxf(0.0, gap - rest) * spring
	if tense > float(cord.break_n):
		_die("strain")
		return
	if rest <= smallest:
		short += dt
		if short >= float(cord.short_hold_max_s):
			_die("loose")
			return
	var force := minf(tense, float(cord.pull_n))
	var way := (a - b) / maxf(gap, 0.01)
	haul(held, way.slide(UP), force * dt, float(cord.reel_mps))
	if base.moves():
		haul(base, -way.slide(UP), force * dt, float(cord.reel_mps))
	# And down: the bitten part is dragged at the ground, and feet that have left it come back.
	if held.fighter != null and held.host is RigidBody3D and a.y < b.y - 0.15:
		var part := held.host as RigidBody3D
		part.apply_central_impulse(Vector3.DOWN * minf(force * float(cfg.down_k) * dt, part.mass * float(cfg.down_mps2) * dt))
		if held.fighter.in_air():
			for p: VoxelPart in held.fighter.parts:
				if is_instance_valid(p) and not p.severed and not p.freeze:
					p.apply_central_impulse(Vector3.DOWN * p.mass * float(cfg.ground_mps2) * dt)
			note("grounded")


## The line hangs when slack, is a straight shuddering bar when it pulls, and twists round itself as it grows.
func _pose(a: Vector3, b: Vector3, _dt: float) -> void:
	var n := int(cfg.links)
	var gap := a.distance_to(b)
	var slack := maxf(0.0, rest - gap) + 0.06
	var load_k := clampf(tense / float(cord.break_n), 0.0, 1.0)
	var axis := (b - a).normalized()
	var side := axis.cross(UP).normalized() if absf(axis.y) < 0.98 else Vector3.RIGHT
	for i in n:
		var u := float(i) / (n - 1)
		var v := u * rise
		var p := a.lerp(b, v)
		var arch := sin(v * PI)
		p += UP * arch * (0.34 * (1.0 - rise) - slack * 0.45)
		p += side * sin(v * 11.0 + age * (31.0 if load_k > 0.4 else 6.0)) * (0.05 * (1.0 - load_k) + 0.018 * load_k) * arch
		if i > 0:
			p.y = maxf(p.y, minf(a.y, b.y) + 0.04)
		roots.pos[i] = p


## A blade, a heavy stone or a burning thing flying through the line, between its ends.
func _crossed() -> bool:
	var n := int(cfg.links)
	for p: SolidPieces.Piece in court.solid.pieces:
		if p.state != SolidPieces.FLY or p.has_meta(&"unique_pair") or p.contacts != 0 or p.prev.is_equal_approx(p.pos):
			continue
		var sharp := p.kind == "cut" or p.school == "blades" or 0.5 * p.mass_kg * p.vel.length_squared() >= Tuning.f("tether.cut_J")
		if not sharp and p.school not in ["fire", "water"]:
			continue
		for i in range(1, n):
			var near := Geometry3D.get_closest_points_between_segments(roots.pos[i - 1], roots.pos[i], p.prev, p.pos)
			if near[0].distance_to(near[1]) > p.radius + roots.girth[i]:
				continue
			if p.school == "fire":
				flame(near[0], 0.3)
				break
			if p.school == "water":
				water(near[0], 0.5)
				break
			blade(near[0] - UP * 0.1, near[0] + UP * 0.1, roots.girth[i] * 1.6)
			return state == "dead"
	return false


func burning_roots() -> Growth:
	return roots


func flame(at: Vector3, r: float) -> void:
	if roots != null and roots.ignite_near(at, r) > 0:
		_alight()


func _alight() -> void:
	if not told.has("alight"):
		note("alight", age)
		cue("wildfire_catch", roots.pos[0])
		roots.lit.connect(_fire_at_end)


## The flame runs both ways. At the bitten end it takes him; where the line has burnt through it parts.
func _fire_at_end(i: int) -> void:
	if i != int(cfg.links) - 1 or not held.ok():
		return
	note("fire_arrived", age)
	if held.fighter != null:
		var part := held.host as VoxelPart
		strike(held.fighter, part, held.at(), (held.at() - base.at()).normalized(), budget * float(cfg.fire_k), "fire", "burn", float(cfg.fire_heat))
		pay_off(held.fighter, (held.at() - base.at()).slide(UP).normalized() + UP * 0.15, float(cfg.recoil_mps), {"kind": "flame", "climb_s": 0.45, "burn_s": 1.1, "linger_s": 4.0}, "fire")
	else:
		var wood: Breakable = Growth.fuel_of(held.host)
		if wood != null:
			roots._catch(wood, held.at(), i)


func water(at: Vector3, r: float) -> void:
	if roots != null and roots.douse(at, r) > 0:
		note("wet", at)


func blade(a: Vector3, b: Vector3, r: float) -> void:
	if roots != null and state == "tied" and roots.cut(a, b, r) > 0:
		_die("cut")


func over() -> bool:
	return state == "dead" and (roots == null or dead_t > float(cfg.rot_s))


func retire() -> void:
	super()
	_die("replace")


func free_life_bond(f: Fighter) -> bool:
	if state != "tied" or not is_instance_valid(f) or held == null or base == null:
		return false
	if held.fighter != f and base.fighter != f:
		return false
	_die("cut")
	return true


func _let_control() -> void:
	if _cc != 0:
		RuneTrap._cc_until[_cc] = RuneTrap.clock() + Tuning.f("defense.cc_immunity_s")
		_cc = 0


## The Caster of the seat that threw it: the second tap is his.
func _hand() -> Caster:
	var c: Variant = home.room.hand(source.slot) if home.room.stands() and is_instance_valid(source) else null
	return c if is_instance_valid(c) else null


func _shut() -> void:
	window = 0.0
	var hand := _hand()
	if hand != null and hand.has_meta(&"tether_tap") and hand.get_meta(&"tether_tap") == _tap:
		hand.remove_meta(&"tether_tap")


func _exit_tree() -> void:
	_shut()
	_let_control()


## It falls where it hung, each piece to the floor under it: cord first, then rot.
func _die(why: String) -> void:
	if state == "dead":
		return
	state = "dead"
	_shut()
	_let_control()
	note("ended", why)
	if roots == null:
		return
	cue("root_snap" if why in ["cut", "strain", "dodge", "burnt"] else "root_creep", roots.pos[int(cfg.links) / 2])
	roots.fall(float(cfg.rot_s) * 0.5)
