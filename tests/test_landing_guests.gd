extends "res://tests/duel_a_kit.gd"
## The deciding round for guests (fun_plan_he.md H2; scripts/duel/landing_beat.gd): in a social room over the network the phase
## stays "over" until the last landing is done, at most duel.landing_max_s, and as long as it does the poses go out: a guest,
## and one who came late, sees him land. Ranked, the public queue and everybody who leaves keep today's clock.
const Kit := preload("res://tests/duel_c_kit.gd")
const Beat := preload("res://scripts/duel/landing_beat.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Commands := preload("res://scripts/duel/duel_commands.gd")
const Pair := preload("res://scripts/duel/duel_pair.gd")
const World := preload("res://scripts/duel/duel_world.gd")
const Frames := preload("res://scripts/duel/duel_frames.gd")
const NET := {"mode": "net", "party": true, "probe": true, "clear_lane": true, "max_rounds": 1, "round_s": 60.0, "final_test_at_s": 50.0}


## What the host's line carries, kept as bytes, as the guest would have got it.
class Line extends RefCounted:
	var ping_ms := 0.0
	var out: Array = []
	var m: DuelMatch

	func send_to(_to: int, _kind: String, d: Dictionary, reliable := true) -> void:
		if d.get("op") in ["state", "part"]:
			out.append([m.phase, m.phase_t, reliable, var_to_bytes(d)])


func _start(o := {}) -> DuelMatch:
	var m := Kit.start(self, NET.merged(o, true))
	t.check(await Kit.fight(self, m), "the fight is on")
	await Kit.steps(self, 40)
	return m


func _fling(f: Fighter, v: Vector3, after: int) -> void:
	f.fall(2.0, true)
	for p: VoxelPart in f.parts:
		p.apply_central_impulse(v * p.mass)
	await Kit.steps(self, after)
	f.die("heart")


## Plays on till the match is over. The last pose that went out while it was not (DuelPair, LeagueServer: none after that).
func _last_pose(m: DuelMatch, recipient: int) -> Dictionary:
	var pose := Pose.new()
	var out := {"steps": 0, "pose": {}}
	for i in 400:
		if m.phase == "match_over":
			break
		out.pose = pose.capture(m, recipient)
		out.pose.merge({"phase": m.phase, "last": m.last, "winner": m.winner, "seq": i}, true)
		await Kit.steps(self, 1)
		out.steps += 1
	return out


func test_a_guest_sees_the_last_landing() -> void:
	for dedicated: bool in [false, true]:
		var m := await _start({"dedicated": dedicated})
		var f := m.wizard(1).f
		var ended := []
		m.match_ended.connect(func(w: int, s: Array) -> void: ended.append([w, s]))
		t.check(m.beat != null and m.beat.waits(), "the referee waits, whether it has a picture or not")
		await _fling(f, Vector3(-3.4, 3.4, 0.0), 14)
		t.check(await Kit.wait_phase(self, m, "over", 10) and m.decided, "the last round is decided in the air")
		var info := JSON.stringify([m.rounds, m.score, m.winner])
		t.check(not Beat.on_floor(f), "he is still flying")
		var got := await _last_pose(m, 0)
		t.check(Beat.on_floor(f) and f.torso.linear_velocity.length() < 2.5, "the match is over when he lies there, %.2f s after the verdict (%s)" % [got.steps / 120.0, m.beat.falls[1].how])
		t.check(got.steps > 62 and got.steps <= int(Tuning.f("duel.landing_max_s") * 120.0) + 3, "longer than the beat, never longer than the cap: %d steps" % got.steps)
		t.eq(JSON.stringify([m.rounds, m.score, m.winner]), info, "the result is what it was")
		t.eq(ended.size(), 1, "told once")
		# What a guest is left with, one who sat there and one who has only just come in.
		var lies := f.torso.global_position
		var bytes := var_to_bytes(got.pose)
		await Kit.close(self, m)
		var g := Kit.start(self, NET.merged({"replica": true, "local_slot": 0}))
		t.check(await Kit.wait_phase(self, g, "bow", 240), "a guest's court")
		var pose := Pose.new()
		pose.freeze(g, 0)
		if t.check(pose.apply(g, bytes_to_var(bytes)), "takes the last picture"):
			await Kit.steps(self, 2)
			var his := g.wizard(1).f
			t.check(his.torso.global_position.distance_to(lies) < 0.06 and Beat.on_floor(his), "and there he lies on the floor, %.2f m" % his.torso.global_position.y)
		await Kit.close(self, g)


func test_a_man_who_never_settles_is_not_waited_for() -> void:
	var m := await _start({"dedicated": true})
	var f := m.wizard(1).f
	f.die("heart")
	t.check(await Kit.wait_phase(self, m, "over", 10), "over")
	var n := 0
	while m.phase == "over" and n < 600:
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed:
				p.linear_velocity = Vector3(2.5 if (n / 20) % 2 == 0 else -2.5, 0.0, 0.0)
		await Kit.steps(self, 1)
		n += 1
	t.check(m.phase == "match_over" and absi(n - int(Tuning.f("duel.landing_max_s") * 120.0)) <= 4, "1.6 s and no more: %d steps" % n)
	await Kit.close(self, m)


func test_ranked_and_the_public_queue_keep_todays_clock() -> void:
	for o: Dictionary in [{"party": false, "ranked": true, "dedicated": true}, {"party": false, "dedicated": true}, {"dedicated": true, "public": true}]:
		var m := await _start(o)
		t.check(m.beat == null, "no landing beat: %s" % str(o))
		await _fling(m.wizard(1).f, Vector3(-3.4, 3.4, 0.0), 14)
		await Kit.wait_phase(self, m, "over", 10)
		var got := await _last_pose(m, 0)
		t.check(got.steps in range(59, 63), "the half second, then the end: %d steps" % got.steps)
		await Kit.close(self, m)


func _wire(m: DuelMatch, host: bool) -> Pair:
	var wire := Pair.new()
	wire.process_mode = Node.PROCESS_MODE_DISABLED
	wire.host = host
	wire.waiting = false
	wire.party = m.opts.party
	wire.peer = 7 if host else 0
	wire.local_seat = 0 if host else 1
	wire.m = m
	wire._first = false
	wire.commands = Commands.new()
	wire.pose = Pose.new()
	wire.world = World.new()
	wire.net = Line.new()
	wire._ready_round = m.round_i
	if host:
		wire.net.m = m
		wire.world.bind(m, true)
	return wire


func _cut(wire: Pair) -> void:
	wire.m = null
	wire.net = null
	wire.free()


## The winner himself lies when it is over, and gets up after it: at the guest's he stands in the end too.
func test_a_guest_sees_everybody_get_up_after_the_end() -> void:
	for party: bool in [true, false]:
		var m := await _start({"party": party})
		var wire := _wire(m, true)
		await _fling(m.wizard(1).f, Vector3(-3.4, 3.4, 0.0), 14)
		await Kit.wait_phase(self, m, "over", 10)
		var f := m.wizard(0).f
		var lay := false
		for i in 800:
			if m.phase == "over":
				f.fall(0.5, true)
			elif i % 120 == 0 and wire._tail < 0.0:
				break
			lay = lay or m.phase == "match_over" and f.state != "stand"
			wire._physics_process(1.0 / 120.0)
			await Kit.steps(self, 1)
		t.check(lay and f.state == "stand", "he lay when it was over and stands now (%s)" % f.state)
		var late: Array = wire.net.out.filter(func(e: Array) -> bool: return e[0] == "match_over")
		var at := f.torso.global_position
		var said: Array = wire.net.out.duplicate()
		_cut(wire)
		await Kit.close(self, m)
		if not party:
			t.eq(late.size(), 1, "elsewhere the end is the last picture, as before")
			continue
		t.check(late[-1][2] and late[-1][1] <= Tuning.f("duel.landing_up_s") + 0.02, "the last one goes reliably, %.2f s after the end" % late[-1][1])
		var g := Kit.start(self, NET.merged({"replica": true, "local_slot": 1}))
		if not t.check(await Kit.wait_phase(self, g, "bow", 240), "a guest's court"):
			return
		var his := _wire(g, false)
		his.pose.freeze(g, 1)
		var over := []
		g.match_ended.connect(func(_w: int, _s: Array) -> void: over.append(1))
		var parts := Frames.new()
		var down := false
		for e: Array in said:
			var d: Dictionary = bytes_to_var(e[3])
			var frame: Dictionary = d.frame if d.op == "state" else parts.accept(d)
			if not frame.is_empty():
				his._apply_pose(frame)
				down = down or g.phase == "match_over" and g.wizard(0).f.state != "stand"
		await Kit.steps(self, 2)
		var him := g.wizard(0).f
		t.check(down and him.state == "stand" and him.torso.global_position.distance_to(at) < 0.1, "the guest saw him lie at the end, and now he stands (%s, %.2f m off)" % [him.state, him.torso.global_position.distance_to(at)])
		t.check(over.size() == 1 and g.winner == 0, "told once who won")
		_cut(his)
		await Kit.close(self, g)


## Somebody who never comes to his feet does not keep the line busy.
func test_the_poses_after_the_end_have_an_end() -> void:
	var m := await _start()
	var wire := _wire(m, true)
	m.wizard(1).f.die("heart")
	await Kit.wait_phase(self, m, "match_over", 400)
	var n := 0
	while wire._tail >= 0.0 and n < 700:
		m.wizard(0).f.fall(0.5, true)
		wire._physics_process(1.0 / 120.0)
		await Kit.steps(self, 1)
		n += 1
	t.check(absi(n - int(Tuning.f("duel.landing_up_s") * 120.0)) <= 3, "4 s and no more: %d steps" % n)
	var sent: int = wire.net.out.size()
	for i in 30:
		wire._physics_process(1.0 / 120.0)
	t.eq(wire.net.out.size(), sent, "and nothing after it")
	_cut(wire)
	await Kit.close(self, m)


## Whoever leaves while only the landing is awaited ends it: the result stands, nobody waits for him to come back.
func test_leaving_ends_it() -> void:
	var m := await _start()
	await _fling(m.wizard(1).f, Vector3(-3.4, 3.4, 0.0), 14)
	t.check(await Kit.wait_phase(self, m, "over", 10), "over")
	var wire := Pair.new()
	wire.host = true
	wire.waiting = false
	wire.peer = 7
	wire.m = m
	await Kit.steps(self, 4)
	wire._left(7)
	t.check(m.phase == "match_over" and m.winner == 0 and not wire.waiting, "the end at once: %s, winner %d, waiting %s" % [m.phase, m.winner, wire.waiting])
	wire.m = null
	wire.free()
	await Kit.close(self, m)


## A guest's own eyes, when he is the one who fell: they stay with him for as long as that takes, then go on.
func test_a_guests_eyes_stay_with_the_man_who_fell() -> void:
	var m := Kit.start(self, {"mode": "net", "party": true, "replica": true, "local_slot": 1, "players": 3, "arena": "library"})
	t.check(await Kit.wait_phase(self, m, "bow", 600), "a guest's court for three")
	var gone := {}
	t.check(not Beat.guest_holds(m, 1, gone, 0.1), "he still plays")
	m.court.rules.out[m.wizard(1).get_instance_id()] = "heart"
	var torso := m.wizard(1).f.torso
	torso.global_position += Vector3.UP * 2.0
	var s := 0.0
	while s < 3.0 and Beat.guest_holds(m, 1, gone, 1.0 / 60.0):
		s += 1.0 / 60.0
		torso.global_position.y -= 0.004
	t.check(absf(s - Tuning.f("duel.landing_max_s")) < 0.05, "in the air: the longest it may take, %.2f s" % s)
	torso.global_position.y = m.wizard(1).f.ground_level + 0.15
	gone.clear()
	s = 0.0
	while s < 3.0 and Beat.guest_holds(m, 1, gone, 1.0 / 60.0):
		s += 1.0 / 60.0
	t.check(s < 0.5, "he lies still: %.2f s" % s)
	m.opts.public = true
	gone.clear()
	t.check(not Beat.guest_holds(m, 1, gone, 0.1), "not in the public queue")
	m.opts.public = false
	m.opts.party = false
	t.check(not Beat.guest_holds(m, 1, gone, 0.1), "nowhere else")
	await Kit.close(self, m)
