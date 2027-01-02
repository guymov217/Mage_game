extends "res://tests/duel_a_kit.gd"
## A slam is a cosmetic on the guest. Only the host decides who hit what.

const Kit := preload("res://tests/duel_c_kit.gd")
const World := preload("res://scripts/duel/duel_world.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Toss := preload("res://scripts/duel/party_throw.gd")
const POINT := Vector3(1.0, 1.2, -3.0)


func test_slam_survives_simultaneous_cover_hits_and_resumes_without_echo() -> void:
	var wire := World.new()
	var m := Kit.start(self, {"mode": "net", "party": true})
	wire.bind(m, true)
	var wall: Breakable = m.court.low_walls[0]
	wall.struck(wall.global_position + Vector3.UP * 0.6, 25.0, Vector3.BACK)
	m.court.knock.wall_slam.emit(POINT, Vector3.BACK, 7.5)
	wire.bind(m, true)
	var normal := wire.drain()
	t.check(normal.any(func(a): return a[0] == "hit") and not normal.any(func(a): return a[0] == "slam"),
		"old clients receive the real cover hit separately")
	wire._pending.append(["end", 8])
	var cue := wire.drain()
	t.eq(cue, [["slam", 0, POINT, Vector3.BACK, 7.5]], "one cue even if regular events keep arriving")
	t.eq(wire.drain(), [["end", 8]], "ordinary effects survive the one-tick delay")
	t.check(wire.drain().is_empty() and not wire.apply(cue), "the host never accepts or repeats a cue")
	var old := wire._generation
	m.court.knock.wall_slam.emit(POINT, Vector3.RIGHT, 2.0)
	await Kit.close(self, m)
	m = Kit.start(self, {"mode": "net", "party": true, "replica": true, "local_slot": 1})
	Pose.new().freeze(m, 1)
	wire.bind(m, false)
	var f := m.wizard(1).f
	var before := f.torso.global_transform
	t.check(wire.apply(bytes_to_var(var_to_bytes(cue))), "replica accepts the host's contact")
	t.check(f.torso.global_transform == before and m.court.knock.flights.is_empty(), "no second throw")
	t.check(wire._slams.is_empty() and wire.drain().is_empty(), "no old cue or return traffic")
	await Kit.close(self, m)
	m = Kit.start(self, {"mode": "net", "party": true})
	wire.bind(m, true)
	wire._slam(POINT, Vector3.BACK, 3.0, old)
	t.check(wire.drain().is_empty(), "a late signal from the previous court has no effect")
	for i in World.MAX_SLAMS + 5:
		wire._slam(POINT, Vector3.BACK, 3.0, wire._generation)
	t.eq(wire.drain().size(), World.MAX_SLAMS, "bounded queue during a stall")
	await Kit.close(self, m)


func test_malformed_slam_rejects_the_batch_before_other_effects() -> void:
	var wire := World.new()
	var m := Kit.start(self, {"mode": "net", "party": true, "replica": true})
	wire.bind(m, false)
	var wall: Breakable = m.court.low_walls[0]
	var index := wire._props.find(wall)
	t.check(index >= 0, "real prop in the packet")
	for cue in [
		["slam", 0], ["slam", 0, POINT, Vector3.LEFT, 2.0, 1],
		["slam", 1, POINT, Vector3.LEFT, 2.0], ["slam", 0, Vector3.INF, Vector3.LEFT, 2.0],
		["slam", 0, POINT, Vector3.UP, 2.0], ["slam", 0, POINT, Vector3.ZERO, 2.0],
		["slam", 0, POINT, Vector3.LEFT * 2.0, 2.0], ["slam", 0, POINT, Vector3.INF, 2.0],
		["slam", 0, POINT, 1, 2.0], ["slam", 0, POINT, Vector3.LEFT, "3"],
		["slam", 0, POINT, Vector3.LEFT, NAN], ["slam", 0, POINT, Vector3.LEFT, 0.09],
		["slam", 0, POINT, Vector3.RIGHT, 40.01]]:
		t.check(not wire.apply([["gone", index, false], cue]), "invalid slam discarded")
	t.check(not wall.broken, "a rejected batch never changes cover")
	var flood := []
	flood.resize(World.MAX_SLAMS + 1)
	flood.fill(["slam", 0, POINT, Vector3.LEFT, 5.0])
	t.check(not wire.apply(flood), "reject a batch exceeding the authority's cue limit")
	t.check(wire.apply([["slam", 0, POINT, Vector3.LEFT, 0.1], ["slam", 0, POINT, Vector3.RIGHT, 40.0]]),
		"both speed limits are inclusive")
	await Kit.close(self, m)


func test_regular_and_ranked_courts_reject_slam_events() -> void:
	for ranked in [false, true]:
		var m := Kit.start(self, {"mode": "net", "ranked": ranked})
		m.opts.party = ranked # Also reject a contradictory ranked/party flag.
		var wire := World.new()
		wire.bind(m, true)
		m.court.knock.wall_slam.emit(POINT, Vector3.LEFT, 5.0)
		t.check(wire.drain().is_empty(), "no authority broadcast outside Party")
		wire.bind(m, false)
		t.check(not wire.apply([["slam", 0, POINT, Vector3.LEFT, 5.0]]), "no replica effects outside Party")
		await Kit.close(self, m)


## Who meets the stone with his head or his shoulders sees stars, and nobody else; the guests are told whose head.
func test_stars_go_round_a_struck_head_only() -> void:
	var wire := World.new()
	var m := Kit.start(self, {"mode": "net", "party": true})
	wire.bind(m, true)
	var f := m.wizard(1).f
	var head := f.head.global_position
	t.check(Toss.on_the_head(f, {"part": f.head, "at": head}), "his head")
	t.check(Toss.on_the_head(f, {"part": f.by_name.upperArmL, "at": head + Vector3(0.2, -0.3, 0)}), "his shoulder")
	t.check(not Toss.on_the_head(f, {"part": f.torso, "at": head + Vector3.DOWN * 0.7}), "not his belly")
	t.check(not Toss.on_the_head(f, {"part": f.by_name.shinR, "at": head + Vector3.DOWN * 0.3}), "not a shin, however high")
	m.court.knock.saw_stars.emit(1)
	var cue := wire.drain()
	t.eq(cue, [["stars", 1]], "told once")
	f.alive = false
	t.check(not Toss.on_the_head(f, {"part": f.head, "at": head}), "the dead see none")
	f.alive = true
	await Kit.close(self, m)
	m = Kit.start(self, {"mode": "net", "party": true, "replica": true, "local_slot": 1})
	wire.bind(m, false)
	t.check(wire.apply(bytes_to_var(var_to_bytes(cue))), "a guest takes it")
	for bad: Array in [["stars", 2], ["stars", -1], ["stars", 1, 0], ["stars", "1"]]:
		t.check(not wire.apply([bad]), "refused: %s" % [bad])
	var stars := Toss.Stars.new()
	stars.f = m.wizard(1).f
	m.court.add_child(stars)
	t.check(stars.get_child_count() == 4 and (stars.get_child(0) as MeshInstance3D).mesh.get_aabb().size.x > 0.22, "four of them, big enough to read")
	await Kit.steps(self, 60)
	t.check(is_instance_valid(stars) and stars.global_position.distance_to(stars.f.head.global_position) < 0.5, "round his head")
	await Kit.steps(self, 90)
	t.check(not is_instance_valid(stars), "gone within the second")
	await Kit.close(self, m)
