extends "res://tests/party_furniture_kit.gd"
## Bots of the social rooms throw people on purpose (scripts/duel/bot/bot_throw.gd, fun_plan_he.md N1). The fights here are the
## game's own: the bot draws the glyph, pays for it, turns with its own speed; grips, flights and breaks are the physics'.
const Throws := preload("res://scripts/duel/bot/bot_throw.gd")


func _duel(o := {}) -> DuelMatch:
	var m := DuelMatch.start(self, {"mode": "bot", "foe": "bot", "bot_tier": 5, "seed": 31, "party": true, "headless": true, "probe": true, "max_rounds": 1,
		"round_s": 90.0, "final_test_at_s": 88.0, "first_matches": false}.merged(o, true))
	t.check(await Kit.wait_phase(self, m, "bow", 900), "the room is built")
	var ci: CasterInput = m.inputs[0]
	ci.press(ci.wand_hand())
	ci.unpress(ci.wand_hand())
	t.check(await Kit.wait_phase(self, m, "fight", int(120.0 * Tuning.f("duel.bow_timeout_s")) + 60), "both bow")
	for i in 150:      # (it looks up who it is when it has first seen the other, its reaction time later)
		if m.court.get_children().all(func(n: Node) -> bool: return not n is DuelBot or n._throws_asked):
			break
		await Kit.steps(self, 1)
	return m


## He stands before the tea table and the bot across from him, a few metres off. What it did until he was up again.
func _staged(sd: int, tier := 5) -> Dictionary:
	seed(sd)
	var m := await _duel({"seed": sd, "bot_tier": tier})
	var b := m.bot
	var tea := _find(m, "party_tea", false)
	var out := {"joined": b._throws != null, "broken": [], "gripped": false, "worst": 0, "looked": 0.0, "drew": -1.0, "walked": 0.0, "history": []}
	if not t.check(out.joined, "a bot of a social room has it in its book"):
		await Kit.close(self, m)
		return out
	var s: RefCounted = b._throws
	var him := m.wizard(0).f
	him.teleport(tea.position + Vector3(2.3, 0, 0.15))
	b.wizard.f.teleport(tea.position + Vector3(5.4, 0, 0.5))
	m.court.knock.impact.connect(func(f: Fighter, what: Object, _J: float) -> void:
		if is_same(f, him) and what is Breakable and what.broken and what.structure == null and what.model != "":
			out.broken.append(what.model))
	await Kit.steps(self, 30)
	s._ready_at = 0.0
	b._next_attack = 0.0
	var run := 0
	var from := Vector3.ZERO
	for i in 1100:
		await Kit.steps(self, 1)
		s._ready_at = 0.0 if not out.gripped and s.state == Throws.IDLE else s._ready_at
		if s.state == Throws.LOOK:
			if out.looked == 0.0:
				from = b.wizard.f.torso.global_position
				out.goal = s.goal.kind
			out.looked += 1.0 / 120.0
			out.walked = b.wizard.f.torso.global_position.distance_to(from)
			out.gaze = rad_to_deg(b.cam.look_dir().angle_to(s.goal.at - b.cam.global_position))
		out.gripped = out.gripped or m.court.knock.gripped(him)
		run = run + 1 if him.alive and (m.court.knock.gripped(him) or him.state != "stand") and him.can_stand() else 0
		out.worst = maxi(out.worst, run)
		if out.gripped and s.state == Throws.IDLE and (run == 0 or not him.alive):
			break
	out.log = s.log_.duplicate(true)
	out.rest = s._ready_at - b.clock
	out.history = b.history.map(func(e: Dictionary) -> Array: return [snappedf(e.t, 0.0001), e.what])
	out.logged = m.round_log.filter(func(e: Dictionary) -> bool: return e.what == "bot_throw").size()
	out.spared = Throws.spared(m, 0)
	out.broken_why = m.court.knock.hits.filter(func(h: Dictionary) -> bool: return h.get("f") == him and h.get("furniture", false)).size()
	print("   seed ", sd, " rank ", tier, ": ", out.get("goal", "-"), " looked ", snappedf(out.looked, 0.01), " gaze off ", snappedf(out.get("gaze", -1.0), 0.1), " gripped ", out.gripped, " broke ", out.broken, " out of control ", snappedf(out.worst / 120.0, 0.01), " s  ", out.log)
	await Kit.close(self, m)
	return out


func test_it_looks_it_draws_and_he_flies_into_the_table() -> void:
	var through := 0
	var grips := 0
	for sd: int in range(31, 39):
		var got := await _staged(sd)
		if not got.gripped:
			continue
		grips += 1
		through += int(not got.broken.is_empty())
		t.check(got.looked >= float(Tuning.value("party.bots_throw").look_s[4]) - 0.02, "it stands and looks at the thing first: %.2f s" % got.looked)
		t.check(got.walked < 0.4 and got.gaze < 12.0, "standing still, its eyes on it: %.2f m, %.1f degrees off" % [got.walked, got.gaze])
		var whats: Array = got.history.map(func(e: Array) -> String: return e[1])
		t.check(whats.find("eye_thing") >= 0 and whats.find("eye_thing") < whats.find("throw"), "the look comes before the throw: " + str(whats.slice(-8)))
		t.check(got.rest > 8.0 - 6.0 and got.logged == 1, "one throw, and then it rests")
		t.check(got.worst <= 408, "nobody is without control longer than 3.4 s: %.2f" % (got.worst / 120.0))
		t.check(got.spared, "he is left alone by bots now")
	t.check(grips >= 5, "it gets hold of a man who stands there: %d of 8" % grips)
	t.check(through >= 4, "and he goes through what it looked at, or what is beside it: %d of 8" % through)


func test_the_same_seed_does_the_same() -> void:
	var a := await _staged(31, 3)
	var b := await _staged(31, 3)
	t.eq(JSON.stringify(a.history), JSON.stringify(b.history), "the same looks, strokes and shots on the same steps")
	# (A second court in one process is not the first to the last bit: its bodies stand a tenth of a millimetre elsewhere.)
	if t.check(a.log.size() == 1 and b.log.size() == 1, "one throw each"):
		for key: String in ["t", "victim", "kind", "result"]:
			t.eq(a.log[0][key], b.log[0][key], "the same throw: " + key)
		t.check(absf(a.log[0].aimed - b.log[0].aimed) < 0.02 and (a.log[0].at as Vector3).distance_to(b.log[0].at) < 0.01, "to the same place")


## Who may be thrown, and by whom: the room's own record.
func test_nobody_twice_running() -> void:
	var m := await _duel({"training": true, "players": 3, "arena": "graveyard", "bot_tier": 4})
	var him := m.wizard(1).f
	t.check(not Throws.spared(m, 1), "nobody has flown yet")
	m.court.knock.pushed.emit(him, {"grip": true, "thrower": 2})
	t.check(Throws.spared(m, 1) and not Throws.spared(m, 0), "who flew last is spared, the others not")
	m.round_i += 1
	t.check(Throws.spared(m, 1), "in a group over the next round too")
	t.check(Throws.spares(m, 2, him), "a bot's own Bolt that meets him does not throw him")
	t.check(not Throws.spares(m, 0, him), "a person's does")
	m.court.knock.pushed.emit(m.wizard(0).f, {"grip": true, "thrower": 1})
	t.check(not Throws.spared(m, 1) and Throws.spared(m, 0), "until somebody else has flown, whoever threw him")
	var s: RefCounted = null
	for n in m.court.get_children():
		if n is DuelBot and n.wizard.slot == 1:
			s = n._throws
	if t.check(s != null, "the group's bots have it too"):
		t.check(s._ready_at - s.bot.clock >= 9.9, "ten seconds of rest after its own throw: %.1f" % (s._ready_at - s.bot.clock))
		var me: Dictionary = {"pos": Vector3(3, 0, 0), "floor_y": 0.0, "down": false, "airborne": false, "mana": 100.0}
		var foe := {"slot": 0, "pos": Vector3(6, 0, 0), "down": false, "airborne": false, "ward": false, "orb": {}, "colors": []}
		s._ready_at = 0.0
		t.check(not s.plan(me, foe), "it does not even look where the last one stands")
		t.check(Throws.spares(m, 1, m.wizard(2).f), "and while it rests no Bolt of its own lifts anybody")
		s._threw_at = s.bot.clock - 10.1
		t.check(not Throws.spares(m, 1, m.wizard(2).f), "ten seconds later it does again")
	await Kit.close(self, m)


## A violet orb before him: he walks out of the line. Any other: as ever.
func test_a_bot_steps_out_of_the_line() -> void:
	var m := await _duel()
	var s: RefCounted = m.bot._throws
	m.bot.set_physics_process(false)
	var me := {"pos": Vector3(6, 0, 0), "floor_y": 0.0, "down": false, "airborne": false}
	var foe := {"slot": 0, "pos": Vector3(1, 0, 0), "orb": {"school": "fire", "hand": "R"}, "colors": []}
	for i in 12:
		t.check(not s.step_aside(me, foe), "fire is no business of this")
	foe.orb.school = "telekinesis"
	var n := 0
	for i in 40:
		m.bot.input.move_axis = Vector2.ZERO
		if s.step_aside(me, foe):
			n += 1
			var axis: Vector2 = m.bot.input.move_axis
			var way: Vector3 = m.bot.cam.flat_right() * axis.x + m.bot.cam.flat_forward() * axis.y
			t.check(absf(way.x) < 0.05 and absf(way.z) > 0.9, "across the line, not along it")
	t.check(n > 4 and n < 30, "now and then, by its rank: %d of 40" % n)
	me.down = true
	t.check(not s.step_aside(me, foe), "not from the floor")
	await Kit.close(self, m)


## Every other room: no such bot there. (That a fight there is the same to the last stroke with the switch on and off needs a
## process each: bots_census with PARTY=0.)
func test_ranked_lessons_and_the_public_queue_stay_as_they_are() -> void:
	var m := await _duel()
	t.check(Throws.room(m), "a social room")
	for key: String in ["ranked", "cup", "teams", "coop", "school_lab", "scroll_trial", "rival_lesson", "replica", "public"]:
		m.opts[key] = true
		t.check(not Throws.room(m), "not " + key)
		m.opts[key] = false
	m.opts.party = false
	t.check(not Throws.room(m), "not without a party (campaign, trials, the public casual queue)")
	m.court.knock.pushed.emit(m.wizard(0).f, {"grip": true, "thrower": 1})
	t.check(not Throws.spares(m, 1, m.wizard(0).f), "nor is anybody spared there")
	m.opts.party = true
	m.rector = true
	t.check(not Throws.room(m), "not the Rector")
	m.rector = false
	await Kit.close(self, m)
	for o: Dictionary in [{"party": false}, {"ranked": true, "party": false}]:
		m = await _duel(o)
		await Kit.steps(self, 60)
		t.check(m.bot._throws_asked and m.bot._throws == null, "no throws in its book: %s" % str(o))
		await Kit.close(self, m)
