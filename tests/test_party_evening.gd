extends "res://tests/pair_duel_kit.gd"
## A WHOLE EVENING IN ONE PROCESS: on each of the seven social maps one match of four rounds with everything that throws a man about, one
## after another and never a fresh process between: aimed throws, the map's special thing, a fall through the floor (Freefall), and
## rounds that end in the middle of it: in his flight, in the grip, halfway through the hole. Nothing of one round is left in the next, nobody
## dies of throws, everybody is on his feet again, and no script complains (tests/runner.gd fails a test at the first error).
## Beside the gate, not in it: several minutes. Run it alone after anything that touches throws, things, holes or the end of a round:
##   -- --test test_party_evening
const Bells := preload("res://tests/bell_throw_kit.gd")
const Things := preload("res://scripts/ordan/maps/map_things.gd")
const MAPS := ["courtyard", "library", "lake", "greenhouse", "graveyard", "bell_market", "alchemy_lab"]

var _casts := 940000
static var rung := {}      # map -> what was set off by a body
static var fell := {}      # map -> how many falls through the floor


func test_an_evening_courtyard() -> void: await _evening("courtyard")
func test_an_evening_library() -> void: await _evening("library")
func test_an_evening_lake() -> void: await _evening("lake")
func test_an_evening_greenhouse() -> void: await _evening("greenhouse")
func test_an_evening_graveyard() -> void: await _evening("graveyard")
func test_an_evening_bell_market() -> void: await _evening("bell_market")
func test_an_evening_alchemy_lab() -> void: await _evening("alchemy_lab")


## (Named so that it runs last.) What the seven evenings held: without this a check that plays nothing would pass.
func test_the_evenings_were_full() -> void:
	print("   set off by a body ", rung, ", falls ", fell)
	t.eq(fell.size(), MAPS.size(), "a fall through the floor on every map")
	t.check(rung.size() >= 3, "a special thing or a bell on at least three maps: %s" % [rung])


func _evening(map: String) -> void:
	var m := await duel({"party": true, "arena": map, "seed": 60 + MAPS.find(map), "rounds_to_win": 5, "max_rounds": 4, "between_s": 0.1})
	if not t.check(m.opts.arena == map and m.opts.party, "a social room of " + map):
		await Kit.close(self, m)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["evening", map])
	_quiet(m)
	var whole := _ties(m)
	# The first round: a throw anywhere, one into the map's own thing, and one that the round's end catches in the air.
	await _thrown(m, rng, "a throw")
	await _into_the_thing(m, map)
	if await _lifted(m, rng) and t.check(await until(2 * HZ, func() -> bool: return m.court.knock.grips.is_empty()), "he is let go"):
		await Kit.steps(self, 20)
		t.check(not m.court.knock.flights.is_empty(), "in the air")
	m.court.rules.time_up()
	if not await _next(m, 2, whole, "ended in his flight"):
		return
	# The second: it ends while he hangs.
	t.check(await _lifted(m, rng) and not m.court.knock.grips.is_empty(), "he hangs")
	m.court.rules.time_up()
	if not await _next(m, 3, whole, "ended in the grip"):
		return
	# The third: through the floor, thrown with what that left him, and the round ends with him halfway through it again.
	var c := await _through_the_floor(m)
	if c != null:
		fell[map] = true
		t.check(await until(4 * HZ, func() -> bool: return not is_instance_valid(c) or c.told.has("landed")), "he lands")
		await _up(m, "after the fall")
		await _thrown(m, rng, "a throw on a broken leg")
	c = await _through_the_floor(m)
	t.check(c != null, "through the floor again")
	m.court.rules.time_up()
	if not await _next(m, 4, whole, "ended in the hole"):
		return
	# The last: the room is as good as new, and the match ends under a thrown man.
	await _thrown(m, rng, "the last round's throw")
	await _lifted(m, rng)
	await until(2 * HZ, func() -> bool: return m.court.knock.grips.is_empty())
	m.court.rules.time_up()
	await Kit.steps(self, 4 * HZ)
	t.eq(m.phase, "match_over", "the match is over")
	t.check(_sane(m), "and everybody is somewhere")
	await Kit.close(self, m)


## The room's own pulses and weather of blows would throw him besides.
func _quiet(m: DuelMatch) -> void:
	var pulses := m.court.get_node_or_null(^"PartyRules")
	if pulses != null:
		pulses.set_physics_process(false)


## How many bodies his parts pass through.
static func _ties(m: DuelMatch) -> int:
	var n := 0
	for w: int in 2:
		for p: VoxelPart in m.wizard(w).f.parts:
			n += p.get_collision_exceptions().size()
	return n


static func _sane(m: DuelMatch) -> bool:
	for w: int in 2:
		var f := m.wizard(w).f
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or not p.global_position.is_finite() or p.global_position.length() > 60.0:
				return false
	return true


## The next round has come: a new court, and nothing of the last one on anybody.
func _next(m: DuelMatch, r: int, whole: int, what: String) -> bool:
	if not t.check(await Kit.wait_round(self, m, r, 1200), what + ": round %d comes (%s, %d)" % [r, m.phase, m.round_i]):
		await Kit.close(self, m)
		return false
	for ci: CasterInput in m.inputs:
		ci.human = false
		ci.frame_clock = true
		ci.cam.frame_clock = true
	t.check(await Kit.fight(self, m), what + ": they fight again")
	_quiet(m)
	await Kit.steps(self, 40)
	var k: Knockback = m.court.knock
	t.check(k.grips.is_empty() and k.flights.is_empty() and k.risers.is_empty() and k.skids.is_empty(), what + ": nobody hangs or flies")
	var things: Variant = m.court.things
	t.check(things == null or things.lost.is_empty() and things.things.all(func(x: Node3D) -> bool: return x.state == Things.READY), what + ": the map's thing is whole")
	for w: int in 2:
		var f := m.wizard(w).f
		t.check(f.alive and f.state == "stand" and not f.has_meta(&"smash_toll") and not f.has_meta(&"passage_y") and not f.has_meta(&"freefall_first"), what + ": man %d is a new man" % w)
	t.check(absi(_ties(m) - whole) <= 2, what + ": and his parts meet what they met: %d, %d" % [whole, _ties(m)])
	return true


func _free(m: DuelMatch, at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := CapsuleShape3D.new()
	ball.radius = 0.35
	ball.height = 1.6
	q.shape = ball
	q.transform.origin = at + UP
	q.collision_mask = VoxelPart.LAYER_WORLD
	return m.court.ward.inside(at + UP, 0.4) and m.court.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Both on free floor, the rival lifted by the player's own solid Bolt.
func _lifted(m: DuelMatch, rng: RandomNumberGenerator) -> bool:
	var w := m.court.ward
	for attempt in 3:
		await until(8 * HZ, func() -> bool: return m.court.knock.grip_guard.get(m.wizard(1).f.get_instance_id(), -1.0) <= m.court.knock.clock and not Knockback.guarded(m.wizard(1).f))
		for k in 400:
			var at := Vector3(rng.randf_range(w.x0, w.x1), 0, rng.randf_range(w.z0, w.z1))
			var way := Vector3.FORWARD.rotated(UP, rng.randf_range(-PI, PI))
			if _free(m, at) and _free(m, at - way * 1.6) and _free(m, at + way * 1.2):
				m.wizard(1).f.teleport(at, true)
				m.wizard(0).f.teleport(at - way * 1.6, true)
				await Kit.steps(self, 40)
				Bells.aim(m, 0, at + way * 5.0, 1)
				break
		_casts += 1
		if await Bells.lift(self, m, 0, 1, _casts):
			return true
	return t.check(false, "lifted")


func _up(m: DuelMatch, what: String) -> float:
	var f := m.wizard(1).f
	var n := 0
	var upright := 0
	while n < 8 * HZ and f.alive and upright < 30:
		await Kit.steps(self, 1)
		n += 1
		upright = upright + 1 if f.state == "stand" and m.court.knock.grips.is_empty() and f.torso.global_basis.y.y > 0.8 else 0
	t.check(f.alive, what + ": alive")
	t.check(upright >= 30 and f.can_stand(), what + ": on his feet again")
	return (n - upright) / float(HZ)


func _thrown(m: DuelMatch, rng: RandomNumberGenerator, what: String) -> void:
	if not await _lifted(m, rng):
		return
	var f := m.wizard(1).f
	var was := [f.torso.hp, f.head.hp]
	var s := await _up(m, what)
	print("   ", m.opts.arena, ", ", what, ": up ", snappedf(s, 0.01), " s after the grip, trunk ", snappedf(was[0], 0.1), " -> ", snappedf(f.torso.hp, 0.1), ", head ", snappedf(was[1], 0.1), " -> ", snappedf(f.head.hp, 0.1), ", blood ", snappedf(f.blood, 0.1))
	t.check(f.parts.all(func(p: VoxelPart) -> bool: return not p.severed), what + ": whole")


## Into what the map has of its own; on the market, into a bell.
func _into_the_thing(m: DuelMatch, map: String) -> void:
	await until(8 * HZ, func() -> bool: return m.court.knock.grip_guard.get(m.wizard(1).f.get_instance_id(), -1.0) <= m.court.knock.clock and not Knockback.guarded(m.wizard(1).f))
	if map == "bell_market":
		var p := Bells.bell(m)
		await Bells.stand(self, m, p, 0, 1)
		if await Bells.throw_at(self, m, p, 0, 1) >= 0:
			rung[map] = "bell"
		await _up(m, "off the bell")
		return
	var th: Variant = m.court.things
	if th == null or th.things.is_empty():
		return
	var b: Node3D = th.things[0]
	for k in 12:
		var n := UP.cross(Vector3.RIGHT).rotated(UP, k * TAU / 12.0)
		if _free(m, b.global_position + n * 2.8) and _free(m, b.global_position + n * 4.2):
			m.wizard(1).f.teleport(b.global_position + n * 2.8, true)
			m.wizard(0).f.teleport(b.global_position + n * 4.2, true)
			break
	await Kit.steps(self, 40)
	Bells.aim(m, 0, b.global_position, 1)
	_casts += 1
	if not await Bells.lift(self, m, 0, 1, _casts):
		return
	for tick in 200:
		if b.state != Things.READY:
			rung[map] = b.kind
			break
		Bells.aim(m, 0, b.global_position, 1)
		await Kit.steps(self, 1)
	await _up(m, "off the " + b.kind)
	await until(10 * HZ, func() -> bool: return b.state != Things.ACTIVE)   # (it plays to its end)


## Freefall drawn at his feet. The cast, once he is on his way through; null when it did not take him.
func _through_the_floor(m: DuelMatch) -> Node:
	await until(8 * HZ, func() -> bool: return m.wizard(1).f.state == "stand" and not Knockback.guarded(m.wizard(1).f))
	for z: float in [2.6, -2.6, 0.0]:
		if _free(m, Vector3(-2.7, 0, z)) and _free(m, Vector3(2.7, 0, z)):
			await lane(m, 5.4, z)
			break
	var c := await cast_pair(m, BOOK.freefall, "bolt", m.wizard(1).f.torso.global_position)
	if is_instance_valid(c) and await until(2 * HZ, func() -> bool: return is_instance_valid(c) and c.told.has("passes")):
		return c
	t.check(false, "the floor opens under him")
	return null
