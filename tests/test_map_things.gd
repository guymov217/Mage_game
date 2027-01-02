extends "res://tests/duel_a_kit.gd"
## The shared base of the social maps' special things (scripts/ordan/maps/map_things.gd, docs/tech/map_things.md), each piece on a
## bare block: where it stands and where never, the three things that set it off, the row on the wire and the guest who comes in
## the middle, the hold and the key that frees, the one limit on lost control, dangerous ground and the bots, standing again.

const Kit := preload("res://tests/duel_c_kit.gd")
const Bells := preload("res://tests/bell_throw_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Things := preload("res://scripts/ordan/maps/map_things.gd")
const Block := preload("res://tests/map_thing_block.gd")
const Look := preload("res://tests/thing_kit.gd")
const FOOT := Vector3(0, 0, 0)
const BOX := [["box", Vector3(1.4, 1.6, 1.4), Vector3(0, 0.8, 0)]]


func _room(more := {}, set_ := {}) -> DuelMatch:
	Block.solids = set_.get("solids", BOX)
	Block.lasts = set_.get("lasts", 2.0)
	Block.rides = set_.get("rides", false)
	Block.back = set_.get("back", false)
	Block.ring = set_.get("ring", 0.0)
	Things.trial = [["block", Block, set_.get("foot", FOOT)]]
	var guest: bool = more.get("replica", false)
	var o := {"mode": "net", "arena": "bell_market", "party": true, "players": 2, "round_s": 60.0, "final_test_at_s": 59.0,
		"dedicated": not guest, "local_slot": 1}
	o.merge(more, true)
	var m := Kit.start(self, o)
	m._fight()
	var pulses := m.court.get_node_or_null("PartyRules")
	if pulses != null:
		pulses.set_physics_process(false)
	return m


func _close(m: DuelMatch) -> void:
	await Kit.close(self, m)
	Things.trial = []


func _block(m: DuelMatch) -> Block:
	return m.court.things.things[0]


## Seat 0 throws seat 1 at it from `far` metres, `aside` off the line through its middle. The steps from the grip to the touch, or -1.
func _throw(m: DuelMatch, far := 3.0, turn := 0.6) -> int:
	var t := _block(m)
	var n := Vector3(sin(turn), 0, cos(turn))
	m.wizard(1).f.teleport(t.position + n * far, true)
	m.wizard(0).f.teleport(t.position + n * (far + 0.4) + n.cross(Vector3.UP) * 1.7, true)
	await Kit.steps(self, 36)
	Bells.aim(m, 0, t.position, 1)
	if not await Bells.lift(self, m, 0, 1):
		return -1
	for tick in 220:
		Bells.aim(m, 0, t.position, 1)
		await Kit.steps(self, 1)
		if t.state == Things.ACTIVE:
			return tick
	return -1


## Until everybody a thing took is on his feet again (at most `n` steps). The spans it wrote.
func _until_up(m: DuelMatch, n := 700) -> Array:
	for tick in n:
		if m.court.things.lost.is_empty() and tick > 2:
			break
		await Kit.steps(self, 1)
	return m.court.things.spans


func test_only_social_rooms_have_one_and_each_has_its_switch() -> void:
	Things.trial = [["block", Block, FOOT]]
	var c := Courtyard.new()
	add_child(c)
	for o: Dictionary in [{}, {"party": true, "ranked": true}, {"party": true, "teams": true}, {"party": true, "cup": true}, {"party": true, "coop": true}, {"party": true, "school_lab": true}]:
		t.check(Things.place(c, o) == null and c.things == null, "none with %s" % [o])
	Things.trial = []
	for arena: String in Things.SPOTS:
		var kind: String = Things.SPOTS[arena][0]
		t.check(kind in Things.KINDS and (Tuning.value("party.fun") as Dictionary).has(kind), arena + ": " + kind + " has its number and its switch")
		if not ResourceLoader.exists(Things.DIR + kind + ".gd"):
			t.check(Things.place(c, {"party": true, "arena": arena}) == null, arena + ": not built yet, so nothing stands there")
	t.check(Things.place(c, {"party": true, "arena": "bell_market"}) == null, "the market has its bells")
	c.free()
	t.eq(DuelArenas_VERSION() >= 14, true, "an older room is refused")
	await frames(1)


func DuelArenas_VERSION() -> int:
	return preload("res://scripts/duel/duel_arenas.gd").VERSION


func test_a_thrown_body_sets_it_off_and_he_is_up_in_time() -> void:
	var m := _room()
	var b := _block(m)
	var hits := await _throw(m)
	if not t.check(hits >= 0, "his body set it off"):
		await _close(m)
		return
	var row: Dictionary = Bells.rows(m, "map_thing")[0]
	t.check(row.by == "body" and row.slot == 1 and row.thrower == 0 and float(row.speed) > 1.9, "who, by whom, how fast: %s" % [row])
	t.check(b.seat == 1 and b.way().dot(-Vector3(sin(0.6), 0, cos(0.6))) > 0.9, "it knows the way he came")
	t.check(absf(b.due - m.clock - b.play_s()) < 0.02 and b.extra > 0.0, "its clock runs, its own number is set")
	t.check(b.cells.gone.size() >= 1, "and voxels are out of it where he struck: %d" % b.cells.gone.size())
	t.check(not m.court.knock.hits.any(func(h): return h.get("slam", false)), "no wall's bounce besides")
	var spans := await _until_up(m)
	print("   touch %d steps after the grip at %.2f m/s, on his feet %s" % [hits, row.speed, spans])
	t.check(spans.size() == 1 and float(spans[0].s) <= 3.4, "from the touch to standing within the limit")
	while b.state == Things.ACTIVE:
		await Kit.steps(self, 1)
	t.check(b.state == Things.SPENT and b.seen == [[2, 0], [3, 2]] and not b.shells[0].standing(), "then a ruin, once")
	t.check(not m.court.things.set_off(b, {"by": "body", "incoming": Vector3.RIGHT, "speed": 5.0, "at": Vector3.ZERO}), "that nothing sets off again")
	await _close(m)


func test_it_carries_him_and_a_key_frees_him() -> void:
	for how: String in ["ride", "jump", "key", "held key", "throw back"]:
		var m := _room({}, {"rides": true, "lasts": 1.8, "back": how == "throw back"})
		var b := _block(m)
		var f := m.wizard(1).f
		var ci: CasterInput = m.inputs[1]
		if how == "held key":
			ci.move_axis = Vector2(0, 1)   # (his finger was on it before he was even thrown)
		if not t.check(await _throw(m) >= 0 and m.court.things.held(f), how + ": it has him"):
			await _close(m)
			continue
		var from := Knockback.com(f)
		var t0 := m.clock
		var worst := 0.0
		var top := 0.0
		var gone_at := INF
		var ticks := 0
		while m.court.things.held(f) and m.clock - t0 < 3.0:
			var h: Dictionary = m.court.things.holds[f.get_instance_id()]
			await Kit.steps(self, 1)
			ticks += 1
			if m.court.things.held(f):
				var spot: Vector3 = b.carrier(m.court.things.age_of(b)) * (h.rel[f.torso] as Transform3D).origin
				worst = maxf(worst, spot.distance_to(f.torso.global_position))
				top = maxf(top, Knockback.com(f).y - from.y)
			else:
				gone_at = m.clock - t0
			if how == "jump" and ticks == 60:
				ci.jump()
			if how == "key" and ticks == 60:
				ci.move_axis = Vector2(1, 0)
		ci.move_axis = Vector2.ZERO
		await Kit.steps(self, 2)
		var speed := Knockback.com_velocity(f)
		var spans := await _until_up(m)
		print("   %s: %.2f m up, his trunk at most %.2f m from its place, let go after %.2f s at %.1f m/s, up again %s" % [how, top, worst, gone_at, speed.length(), spans])
		t.check(worst < 0.3, how + ": he goes with it, %.2f m off at the most" % worst)
		if how in ["ride", "held key"]:
			t.check(top > 0.9 and gone_at > 1.0 and b.free_ones == 0, how + ": carried up, not freed by a key he was already holding")
		elif how in ["jump", "key"]:
			t.check(absf(gone_at - 0.5) < 0.05 and b.free_ones == 1, how + ": free at once, %.2f s" % gone_at)
		else:
			t.check(speed.dot(-b.way()) > 2.0 and absf(gone_at - 0.9) < 0.05, "thrown home the way he came, %s" % speed)
		t.check(spans.size() == 1 and float(spans[0].s) <= 3.4, how + ": standing within the limit, %s" % [spans])
		await _close(m)


func test_a_stray_spell_only_loosens_it() -> void:
	var m := _room()
	var b := _block(m)
	var th: Variant = m.court.things
	var at := b.position + Vector3(0.7, 1.0, 0)
	b.shells[0].struck(at, 9.0, Vector3.LEFT)
	t.check(b.state == Things.READY and b.cells.gone.size() > 0, "a crumb takes its voxels and nothing more")
	await Kit.steps(self, 60)
	b.shells[0].struck(at, 26.0, Vector3.LEFT)
	t.check(b.state == Things.LOOSE, "the first bolt loosens it")
	b.shells[0].struck(at, 20.0, Vector3.LEFT)
	t.check(b.state == Things.LOOSE, "the same cast's second stone is the same blow")
	await Kit.steps(self, 60)
	b.shells[0].struck(at, 26.0, Vector3.LEFT)
	t.check(b.state == Things.ACTIVE and b.way().dot(Vector3.LEFT) > 0.99 and b.strength() > 2.0, "a second one sets it off, the way it went")
	await _close(m)
	m = _room()
	b = _block(m)
	b.shells[0].struck(at, 61.0, Vector3.LEFT)
	t.check(b.state == Things.ACTIVE and m.court.things.lost.is_empty(), "a strong one sets it off at once, with nobody in it")
	await _close(m)
	# The game's own bolts, by the way every bolt goes.
	m = _room()
	b = _block(m)
	th = m.court.things
	m.wizard(0).f.teleport(b.position + Vector3(3.4, 0, 0), true)
	m.wizard(1).f.teleport(b.position + Vector3(0, 0, 4.5), true)
	await Kit.steps(self, 30)
	for go in 2:
		SpellPhysics.bolt({"school": "earth", "caster": m.wizard(0).f, "from": b.position + Vector3(2.6, 1.1, 0), "to": b.position + Vector3(0, 1.0, 0),
			"size": 1, "charge": 1.0, "J": 30.0, "speed": 18.0, "cast": 900100 + go})
		await Kit.steps(self, 90)
		print("   earth bolt %d: %.1f N s, state %d, cast by %s, voxels %d" % [go + 1, b.sum_J, b.state, b.get_meta(&"last_cast", -9), b.cells.gone.size()])
		t.check(b.state == (Things.LOOSE if go == 0 else Things.ACTIVE), "real bolt %d" % (go + 1))
	t.eq(b.seat, 0, "and it knows whose the bolt was")
	await _close(m)


func test_a_clumsy_dash_sets_it_off() -> void:
	var m := _room()
	var b := _block(m)
	var w := m.wizard(1)
	w.f.teleport(b.position + Vector3(2.6, 0, 1.4), true)
	m.wizard(0).f.teleport(b.position + Vector3(-5, 0, 0), true)
	await Kit.steps(self, 30)
	DuelDodge.of(w).dodge(Vector3.LEFT)   # (past its side: 1.4 m from the middle, 0.7 from the face)
	await Kit.steps(self, 60)
	t.check(b.state == Things.READY, "a dash past it does nothing")
	w.f.teleport(b.position + Vector3(2.4, 0, 0), true)
	await Kit.steps(self, 200)
	DuelDodge.of(w).dodge(Vector3.LEFT)
	await Kit.steps(self, 40)
	t.check(b.state == Things.ACTIVE and b.seat == 1, "a dash into it does")
	t.eq(Bells.rows(m, "map_thing").map(func(e): return e.by), ["dash"], "once")
	await _close(m)


func test_one_loss_of_control_at_a_time() -> void:
	var m := _room({"players": 4}, {"lasts": 1.0})
	var th: Variant = m.court.things
	for s in 4:
		m.wizard(s).f.teleport(Vector3(-3.0 + 2.0 * s, 0, 3.5), true)
	await Kit.steps(self, 30)
	var f := m.wizard(2).f
	t.eq(th.push(f, Vector3(3.0, 1.5, 0), Vector3.ZERO, true), "fell", "he is felled")
	t.eq(th.push(f, Vector3(3.0, 1.5, 0), Vector3.ZERO, true), "nudge", "not twice")
	t.check(not th.may_take(f) and not th.hold(th.things[0], m.wizard(2).f) or th.held(f), "and nobody else's hold")
	th.release(f)
	t.eq(th.push(m.wizard(1).f, Vector3(1.5, 0, 0), Vector3(-9, 1, 3.5)), "push", "a push that fells nobody")
	t.check(m.wizard(1).f.state == "stand" and not th.lost.has(m.wizard(1).f.get_instance_id()), "leaves him his control")
	var spans := await _until_up(m)
	print("   felled by a push: ", spans)
	t.check(spans.size() == 1 and float(spans[0].s) <= 3.4, "up again within the limit")
	await _close(m)


## He lies across something and cannot get up by himself. At the limit he is set on his feet with his back still level: it comes up,
## and he does not tip over again the same moment (that cost another three seconds).
func test_set_on_his_feet_at_the_limit_he_stays_on_them() -> void:
	var m := _room({"players": 2}, {"lasts": 1.0})
	var th: Variant = m.court.things
	var f := m.wizard(1).f
	f.teleport(Vector3(-3.0, 0, 3.5), true)
	m.wizard(0).f.teleport(Vector3(3.0, 0, 3.5), true)
	await Kit.steps(self, 30)
	t.eq(th.push(f, Vector3(3.0, 1.5, 0), Vector3.ZERO, true), "fell", "he is felled")
	var since: float = th.now()
	var fixed := false
	while f.state != "stand" and th.now() - since < 5.0:
		await Kit.steps(self, 1)
		var gone: float = th.now() - since
		if not fixed and gone < 3.0 and f.torso.global_basis.y.y < 0.3:
			fixed = true
		for q: VoxelPart in f.parts:
			q.freeze = fixed and gone < 3.36
		if fixed:
			f.jolt_t = f.time                     # (somebody stumbles over him)
	t.check(fixed and f.state == "stand" and f.torso.global_basis.y.y < 0.5, "he lay there till the limit: %s, %.2f upright" % [fixed, f.torso.global_basis.y.y])
	t.check(th.now() - since < 3.42, "on his feet at the limit: %.2f s" % (th.now() - since))
	var downs := 0
	for tick in 240:
		await Kit.steps(self, 1)
		downs += int(f.state != "stand")
	t.eq(downs, 0, "and he stays on them")
	t.check(f.torso.global_basis.y.y > 0.85, "upright: %.2f" % f.torso.global_basis.y.y)
	await _close(m)


## Coming down from a thing's throw, or under a thing's ruin, tears at his spine and never takes his legs: not then, and not at the
## next scratch there either. A rival's own cut takes them as ever.
func test_his_landing_never_cuts_his_spine() -> void:
	for how: String in ["landing", "strip", "ruin"]:       # (strip: what hangs off his back is out of it and told only later)
		var m := _room()
		var b := _block(m)
		var f := m.wizard(1).f
		var levels := {}
		for i in f.torso.organ.size():
			if f.torso.organ[i] == Anatomy.SPINE:
				levels.get_or_add(f.torso.fy[i], []).append(i)
		var rows: Array = levels.values().filter(func(r: Array) -> bool: return r.size() >= 4)
		await Kit.steps(self, 20)
		if how != "ruin":
			m.court.things._lose(f, "block")
			f.torso.remove_voxels(rows[2].slice(0, 3), true, how == "landing")
			t.check(f.cord_legs == (0.0 if how == "landing" else 1.0), "the blow alone would have taken his legs")
			m.court.knock.impact.emit(f, null, 30.0)
			m.court.things.lost.clear()
		else:
			for blow in 6:
				var ev := HitEvent.new()
				ev.kind = "blunt"
				ev.part = "torso"
				ev.can_sever = false
				ev.point = f.torso.global_transform * (f.torso.local_of(rows[2][0]) + Vector3(0, 0, -0.02))
				ev.velocity = f.torso.global_basis.z.normalized() * 24.0
				ev.mass_kg = 36.0 / 24.0
				ev.normal = -ev.velocity.normalized()
				ev.set_meta(&"wreck", true)
				SpellHits.apply(ev, f, f.torso)
			t.check(f.cord_torn.size() > 0, "the ruin reached his spine: %d voxels" % f.cord_torn.size())
		t.check(f.cord_legs == 1.0 and f.cord_arms == 1.0, "%s: his cord carries all it did: %.2f" % [how, f.cord_legs])
		var left: Array = rows[2].filter(func(i: int) -> bool: return f.torso.alive[i])
		if not left.is_empty():
			f.torso.remove_voxels(left.slice(0, 1))
			t.check(f.cord_legs >= 0.79, "%s: a scratch in the same place is a scratch: %.2f" % [how, f.cord_legs])
		f.torso.remove_voxels(rows[3].filter(func(i: int) -> bool: return f.torso.alive[i]))
		t.check(f.cord_legs >= 0.59, "%s: a blade through the hole weakens them, no more: %.2f" % [how, f.cord_legs])
		f.torso.remove_voxels(rows[-1].filter(func(i: int) -> bool: return f.torso.alive[i]))
		t.check(f.cord_legs == 0.0, "%s: a rival's cut through it elsewhere takes them: %.2f" % [how, f.cord_legs])
		await _close(m)


## Any thing that carries somebody as the last round of a match ends: he is let go and stands in time, and its clock never runs back.
func test_the_match_ends_while_it_carries_him() -> void:
	var m := _room({"max_rounds": 1}, {"lasts": 3.0, "rides": true})
	var b := _block(m)
	var th: Variant = m.court.things
	var who: int = await _throw(m)
	var f := m.wizard(1).f
	await Kit.steps(self, 24)
	t.check(who >= 0 and th.held(f), "it carries him")
	var was: float = th.age_of(b)
	var t0: float = th.now() - float(th.lost[f.get_instance_id()].t0)
	m.court.rules.time_up()
	var steady := true
	var up := -1.0
	for tick in 480:
		await Kit.steps(self, 1)
		steady = steady and th.age_of(b) > was
		was = th.age_of(b)
		if up < 0.0 and f.state == "stand" and not th.held(f):
			up = t0 + (tick + 1) / 120.0
	t.check(m.phase == "match_over" and steady and was > 3.5, "its time went on through the end: %.2f s" % was)
	t.check(not th.held(f) and th.lost.is_empty() and up > 0.0 and up <= 3.41, "he is let go and on his feet after %.2f s" % up)
	await _close(m)


## On a guest too the thing goes on after the round and the match are over, by his own time: no more poses come then.
func test_a_guest_sees_it_to_its_end() -> void:
	var host := _room({}, {"lasts": 2.0})
	var b := _block(host)
	b.shells[0].struck(b.position + Vector3(0, 1, 0.7), 70.0, Vector3.FORWARD)
	await Kit.steps(self, 30)
	var row: PackedFloat32Array = host.court.things.capture()
	var clock := host.clock
	await _close(host)
	var guest := _room({"replica": true}, {"lasts": 2.0})
	guest.clock = clock
	guest.court.things.restore(row)
	var g := _block(guest)
	var was: float = guest.court.things.age_of(g)
	t.check(g.state == Things.ACTIVE and was > 0.1, "it plays on the guest's screen (%.2f s)" % was)
	guest._set_phase("over")
	await Kit.steps(self, 40)
	var mid: float = guest.court.things.age_of(g)
	guest._set_phase("match_over")
	await Kit.steps(self, 80)
	var end: float = guest.court.things.age_of(g)
	t.check(absf(mid - was - 40.0 / 120.0) < 0.03, "it goes on in over: %.2f s" % (mid - was))
	t.check(absf(end - mid - 80.0 / 120.0) < 0.03, "and on in match_over: %.2f s" % (end - mid))
	await _close(guest)


func test_dangerous_ground_and_the_bot_that_leaves_it() -> void:
	t.check(Things._leave({"at": Vector3.ZERO, "r": 3.0}, Vector3(1, 0, 0), 0.0).is_equal_approx(Vector3(2, 0, 0)), "out of a disc")
	t.check(Things._leave({"at": Vector3.ZERO, "r": 3.0, "inner": 1.0}, Vector3(1.2, 0, 0), 0.0).x < 0.0, "into the ring's middle where that is nearer")
	t.check(Things._leave({"from": Vector3.ZERO, "to": Vector3(0, 0, 5), "r": 1.0}, Vector3(0.4, 1, 3), 0.0).is_equal_approx(Vector3(0.6, 0, 0)), "aside from a strip")
	t.check(Things._leave({"at": Vector3.ZERO, "r": 3.0}, Vector3(3.1, 0, 0), 0.0) == Vector3.ZERO, "nothing where it is safe")
	var m := _room({}, {"lasts": 2.5, "ring": 3.2})
	var b := _block(m)
	var bot := DuelBot.drive(m.court, m.casters[1], 4, 77)
	m.wizard(0).f.teleport(b.position + Vector3(-7, 0, 0), true)
	m.wizard(1).f.teleport(b.position + Vector3(1.6, 0, 0.6), true)
	await Kit.steps(self, 40)
	t.check(m.court.things.safe(b.position + Vector3(1.6, 0, 0)), "quiet ground")
	b.shells[0].struck(b.position + Vector3(0, 1, 0.7), 70.0, Vector3.FORWARD)
	t.check(not m.court.things.safe(b.position + Vector3(1.6, 0, 0)) and m.court.things.safe(b.position + Vector3(5, 0, 0)), "nobody returns inside it, anybody beyond")
	var out_after := INF
	for tick in 290:
		await Kit.steps(self, 1)
		var p := m.wizard(1).f.torso.global_position
		if out_after == INF and Vector2(p.x - b.position.x, p.z - b.position.z).length() > 3.2:
			out_after = tick / 120.0
	print("   the bot is out after %.2f s, notes %s" % [out_after, bot.history.filter(func(e): return e.what in ["leave_thing", "dodge", "free"]).map(func(e): return [e.what, snappedf(e.t, 0.01)])])
	t.check(out_after < 2.2 and out_after >= float(bot.brain.rank.reaction_s), "he saw it, and left")
	await _close(m)


func test_the_arenas_pulses_wait() -> void:
	var m := _room({}, {"lasts": 2.0})
	var b := _block(m)
	while m.clock < 3.0:
		await Kit.steps(self, 1)
	t.check(Things.Rules.current(m).id != "", "a pulse is announced for the fourth second")
	b.shells[0].struck(b.position + Vector3(0, 1, 0.7), 70.0, Vector3.FORWARD)
	var heard := []
	while m.clock < 5.5:
		await Kit.steps(self, 1)
		heard.append(Things.Rules.current(m))
	t.check(heard.all(func(e): return e.id == "" or e.index > 0), "it is not given while the thing plays, nor late")
	t.check(heard.back().index == 1 and heard.back().id != "", "the next one is")
	await _close(m)


func test_a_guest_in_the_middle_sees_the_same() -> void:
	var m := _room({"players": 4}, {"lasts": 2.0, "rides": true})
	t.check(await _throw(m) >= 0, "set off")
	await Kit.steps(self, 40)
	var b := _block(m)
	var sent := Pose.new().capture(m)
	var was := [b.state, b.due, b.blow, b.seat, b.extra, m.court.things.age_of(b)]
	print("   the row: %s, %d bytes" % [sent.things, var_to_bytes(sent.things).size()])
	await _close(m)
	m = _room({"players": 4, "replica": true}, {"lasts": 2.0, "rides": true})
	b = _block(m)
	var pose := Pose.new()
	pose.freeze(m, 1)
	await Kit.steps(self, 3)
	t.check(pose.apply(m, bytes_to_var(var_to_bytes(sent))), "today's packet carries it")
	t.check(b.state == was[0] and absf(b.due - was[1]) < 0.001 and b.blow.distance_to(was[2]) < 0.001 and b.seat == was[3] and absf(b.extra - was[4]) < 0.001, "the same row")
	t.check(absf(m.court.things.age_of(b) - was[5]) < 0.001 and b.seen == [[2, 0]], "at the same moment of its play")
	b.shells[0].told(b.position + Vector3.UP, 90.0, Vector3.LEFT, true)
	t.check(b.state == Things.ACTIVE and b.shells[0].standing() and b.cells.gone.size() > 0, "a blow the host tells of bites, and decides nothing")
	var good: PackedFloat32Array = m.court.things.capture()
	t.check(m.court.things.valid(good), "its own row is a good one")
	for i in good.size():
		for bad: float in [NAN, -2.0 if i != 3 else 9.0, 1.0e6]:
			var v := good.duplicate()
			v[i] = bad
			t.check(not m.court.things.valid(v), "refused: %s at %d" % [bad, i])
	t.check(not m.court.things.valid(good.slice(1)) and not m.court.things.valid(null), "and a short one, and none")
	var bare := sent.duplicate()
	bare.erase("things")
	t.check(not pose.apply(m, bare), "a room without the thing is another room")
	await _close(m)


## Whom a thing lets through its solids (to get him out of them) it stops again: however often it said so, if it never took it back
## before its tail was over, with the bell in the middle, and as it stands whole again.
func test_whom_it_let_through_it_stops_again() -> void:
	for how: String in ["said twice", "never taken back", "the bell", "the bell after its play", "whole again"]:
		var m := _room({"max_rounds": 1}, {"lasts": 0.4})
		var b := _block(m)
		var th: Variant = m.court.things
		var f := m.wizard(1).f
		b.tail_s = 0.6
		await Kit.steps(self, 30)
		if how != "said twice":
			b.shells[0].struck(b.position + Vector3(0, 1, 0.7), 70.0, Vector3.FORWARD)
		if how == "the bell":
			m.court.rules.time_up()
			await Kit.steps(self, 3)
		for i in 3:
			th._through(f, b.shells[0], true)
			if how == "said twice" and i == 0:
				th._apart.append([f, b.shells[0]])
		t.check(Look.let_through(m).has(1), how + ": he passes it now")
		if how == "the bell after its play":
			while b.state == Things.ACTIVE:
				await Kit.steps(self, 1)
			m.court.rules.time_up()
		elif how == "whole again":
			while b.state == Things.ACTIVE:
				await Kit.steps(self, 1)
			th._stage(b, Things.READY, 0.0)
		await Kit.steps(self, 8 if how in ["said twice", "whole again"] else 150)
		t.check(Look.let_through(m).is_empty(), how + ": and then no more: %s" % [Look.let_through(m)])
		await _close(m)


func test_it_stands_again_in_the_open_arena_on_empty_ground() -> void:
	var set_: Dictionary = Tuning.value("party.things")
	var plain: float = set_.rearm_s
	t.check(plain >= 50.0 and plain <= 70.0, "after about a minute, %.0f s" % plain)
	set_.rearm_s = 1.0
	var m := _room({"players": 4, "open_arena": true, "round_s": 480.0}, {"lasts": 0.5})
	var b := _block(m)
	b.shells[0].struck(b.position + Vector3(0, 1, 0.7), 70.0, Vector3.FORWARD)
	t.check(b.state == Things.ACTIVE, "off it goes")
	while b.state == Things.ACTIVE:
		await Kit.steps(self, 1)
	m.wizard(1).f.teleport(b.position, true)
	await Kit.steps(self, 170)
	t.check(b.state == Things.SPENT, "not under a man's feet")
	m.wizard(1).f.teleport(b.position + Vector3(4, 0, 4), true)
	await Kit.steps(self, 170)
	t.check(b.state == Things.READY and b.shells[0].standing() and b.cells.gone.is_empty(), "whole again when he has gone")
	b.shells[0].struck(b.position + Vector3(0, 1, 0.7), 70.0, Vector3.FORWARD)
	t.check(b.state == Things.ACTIVE, "and it goes off again")
	set_.rearm_s = plain
	await _close(m)


func test_a_new_round_has_a_new_one() -> void:
	var m := _room({"round_s": 6.0, "final_test_at_s": 5.0, "between_s": 0.1}, {"lasts": 0.5})
	var b := _block(m)
	var id := b.get_instance_id()
	b.shells[0].struck(b.position + Vector3(0, 1, 0.7), 70.0, Vector3.FORWARD)
	while b.state == Things.ACTIVE:
		await Kit.steps(self, 1)
	t.check(b.state == Things.SPENT, "spent for this round")
	m.court.rules.time_up()
	t.check(await Kit.wait_round(self, m, 2, 900), "the next round")
	var fresh := _block(m)
	t.check(fresh.get_instance_id() != id and fresh.state == Things.READY and fresh.shells[0].standing() and m.court.things.lost.is_empty(), "whole, and nothing left of the last one")
	await _close(m)
