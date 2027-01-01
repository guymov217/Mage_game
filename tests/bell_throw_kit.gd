extends RefCounted
## Shared by the bell suites, the fun gate and the film: one wizard lifted by a direct Telekinesis Bolt and let go towards a
## chosen point. The bolt, the grip, the aim and the flight are the game's own; only the starting places are set. Not a suite.

const Kit := preload("res://tests/duel_c_kit.gd")


static func bell(m: DuelMatch, i := 0) -> Dictionary:
	return m.court.relics.props.filter(func(p): return p.kind == "bell")[i]


## From a bell towards the middle of the square, along the floor.
static func inward(p: Dictionary) -> Vector3:
	return -(p.foot as Vector3).slide(Vector3.UP).normalized()


static func yaw_to(a: Vector3, b: Vector3) -> float:
	return atan2(b.x - a.x, b.z - a.z)


## Seat `slot` looks at `at`; or, throwing `from` there, along the line his victim has to fly (a throw goes the way of the look).
static func aim(m: DuelMatch, slot: int, at: Vector3, from := -1) -> void:
	m.cams[slot].yaw = yaw_to(m.wizard(slot if from < 0 else from).f.torso.global_position, at)
	m.cams[slot].pitch = 0.0


## Places both, `far` metres of open floor between the man and the bell, the thrower beside him.
static func stand(holder: Node, m: DuelMatch, p: Dictionary, thrower: int, victim: int, far := 3.0) -> void:
	var n := inward(p)
	var side := n.cross(Vector3.UP)
	var spot: Vector3 = p.foot + n * far
	m.wizard(victim).f.teleport(spot, true)
	m.wizard(thrower).f.teleport(p.foot + n * minf(far, 3.0) + side * 1.7, true)
	await Kit.steps(holder, 36)
	aim(m, thrower, p.foot, victim)


## The solid bolt from the thrower's side. False: no grip (nobody was lifted).
static func lift(holder: Node, m: DuelMatch, thrower: int, victim: int, cast := 800007, school := "telekinesis") -> bool:
	var at := m.wizard(victim).f.torso.global_position
	var from := at + (m.wizard(thrower).f.torso.global_position - at).slide(Vector3.UP).normalized() * 1.1
	SpellPhysics.bolt({"school": school, "caster": m.wizard(thrower).f, "from": from, "to": at, "size": 2, "charge": 2.5,
		"J": 110.4, "speed": 18.0, "cast": cast})
	for tick in 50:
		await Kit.steps(holder, 1)
		if m.court.knock.grips.any(func(g): return g.f == m.wizard(victim).f and g.get("thrower", -1) == thrower):
			return true
	return false


## The whole throw, up to `n` steps or until `p` leaves READY. Returns the steps since the grip, -1 if it never rang.
static func throw_at(holder: Node, m: DuelMatch, p: Dictionary, thrower: int, victim: int, n := 150) -> int:
	if not await lift(holder, m, thrower, victim):
		return -1
	for tick in n:
		aim(m, thrower, p.foot, victim)
		await Kit.steps(holder, 1)
		if p.state != m.court.relics.READY:
			return tick
	return -1


static func rows(m: DuelMatch, what: String) -> Array:
	return m.round_log.filter(func(e): return e.what == what)


static func gag(id: String, on: bool) -> void:
	Tuning.value("party.fun")[id] = on
