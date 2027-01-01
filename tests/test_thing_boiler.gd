extends "res://tests/duel_a_kit.gd"
## The copper boiler of the alchemy hall (scripts/ordan/maps/things/boiler.gd) in its own room: who is thrown into it leaves his
## outline, it climbs into the red, goes through the roof, comes back and throws whoever stands too near; the lid finds a head.
## The answers: jump off the copper, water or ice, the ring, a Ward. The same on a guest; new in every round; nowhere in ranked.

const Kit := preload("res://tests/duel_c_kit.gd")
const Bells := preload("res://tests/bell_throw_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Things := preload("res://scripts/ordan/maps/map_things.gd")
const Boiler := preload("res://scripts/ordan/maps/things/boiler.gd")


func _room(more := {}) -> DuelMatch:
	var guest: bool = more.get("replica", false)
	var o := {"mode": "net", "arena": "alchemy_lab", "party": true, "players": 4, "round_s": 60.0, "final_test_at_s": 59.0,
		"dedicated": not guest, "local_slot": 1}
	o.merge(more, true)
	var m := Kit.start(self, o)
	m._fight()
	var pulses := m.court.get_node_or_null("PartyRules")
	if pulses != null:
		pulses.set_physics_process(false)
	return m


func _b(m: DuelMatch) -> Boiler:
	return m.court.things.things[0] if m.court.things != null else null


## `who` is thrown at it by `by`, from `far` metres, from the side `turn`. True: his body set it off.
func _throw(m: DuelMatch, by := 0, who := 1, far := 2.8, turn := 0.6, cast := 810000) -> bool:
	var b := _b(m)
	var n := Vector3(sin(turn), 0, cos(turn))
	for w: Wizard in m.court.wizards:
		if w.slot != by and w.slot != who:
			w.f.teleport(b.position + n.rotated(Vector3.UP, 2.4 + 0.5 * w.slot) * 6.5, true)
	m.wizard(who).f.teleport(b.position + n * far, true)
	m.wizard(by).f.teleport(b.position + n * (far + 0.6) + n.cross(Vector3.UP) * 1.9, true)
	await Kit.steps(self, 36)
	Bells.aim(m, by, b.position, who)
	if not await Bells.lift(self, m, by, who, cast):
		return false
	for tick in 220:
		Bells.aim(m, by, b.position, who)
		await Kit.steps(self, 1)
		if b.state == Things.ACTIVE:
			return true
	return false


func _until(m: DuelMatch, age: float) -> void:
	var b := _b(m)
	while b.state == Things.ACTIVE and m.court.things.age_of(b) < age:
		await Kit.steps(self, 1)


func _off(b: Boiler, from: Vector3, J := 70.0) -> void:
	b.shells[0].struck(b.position + from + Vector3.UP * 1.2, J, -from.normalized())


func test_only_the_social_hall_has_it() -> void:
	t.check(ResourceLoader.exists(Things.DIR + "boiler.gd") and Things.SPOTS.alchemy_lab[0] == "boiler", "it is this map's thing")
	for o: Dictionary in [{"party": false, "ranked": true, "players": 2}, {"party": false, "players": 2}, {"party": true, "teams": true, "players": 4}, {"party": true, "cup": true, "players": 2}]:
		var m := Kit.start(self, {"mode": "net", "arena": "alchemy_lab", "dedicated": true, "local_slot": 1}.merged(o, true))
		t.check(m.court.things == null, "none with %s" % [o])
		await Kit.close(self, m)
	Bells.gag("boiler", false)
	var m := _room()
	t.check(m.court.things == null, "its switch takes it away")
	Bells.gag("boiler", true)
	await Kit.close(self, m)
	for seats in range(2, 9):
		m = _room({"players": seats, "open_arena": seats > 4})
		t.eq(m.court.spawns.size(), seats, "as many seats as asked for")
		var b := _b(m)
		var far := {}
		for s: Marker3D in m.court.spawns:
			far[snappedf(s.position.distance_to(b.position), 0.01)] = true
		t.check(far.size() == 1, "%d seats, each as far from it: %s" % [seats, far.keys()])
		# (Where it lands, whatever way he was thrown, stands nothing.)
		var clear := true
		for k in 12:
			b.state = Boiler.ACTIVE
			b.blow = Vector3(sin(TAU * k / 12.0), 0, cos(TAU * k / 12.0)) * 5.0
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = Boiler.drum(1.0, 2.0)
			q.transform = Transform3D(Basis.IDENTITY, b.to_global(b.landing()) + Vector3.UP * 1.1)
			q.collision_mask = VoxelPart.LAYER_WORLD
			q.exclude = [b.shells[0].get_rid(), b.shells[1].get_rid()]
			clear = clear and m.court.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
		b.state = Boiler.READY
		t.check(clear, "%d seats: free ground all round where it comes down" % seats)
		await Kit.close(self, m)


func test_he_leaves_his_outline_and_it_goes_and_comes_back() -> void:
	var m := _room()
	var b := _b(m)
	var th: Variant = m.court.things
	if not t.check(await _throw(m), "thrown into it"):
		await Kit.close(self, m)
		return
	var f := m.wizard(1).f
	var row: Dictionary = Bells.rows(m, "map_thing")[0]
	t.check(row.by == "body" and row.slot == 1 and row.thrower == 0, "%s" % [row])
	t.check(th.held(f) and not is_nan(b.roll()) and b.side().dot(Vector3(sin(0.6), 0, cos(0.6))) > 0.6, "he is in the copper, on the side he came to: %.0f degrees" % b.roll())
	await _until(m, 0.42)
	var out := {}
	for q: VoxelPart in f.parts:
		if Boiler.SPLAYED.has(String(q.part_name)):
			var spot: Vector3 = b.carrier(th.age_of(b)) * (th.holds[f.get_instance_id()].rel[q] as Transform3D).origin
			out[String(q.part_name)] = snappedf(q.global_position.distance_to(spot), 0.01)
	print("   how far each part is from its place in the outline: %s" % [out])
	t.check(float(out.torso) < 0.2 and float(out.head) < 0.35 and float(out.forearmL) < 0.45 and float(out.forearmR) < 0.45, "spread flat over it")
	await _until(m, 1.0)
	t.check(not th.held(f), "and off it by himself")
	await _until(m, float(Boiler.num("launch_s")) - 0.1)
	t.check(b.shells[0].standing(), "it still stands")
	await _until(m, float(Boiler.num("launch_s")) + 0.5)
	t.check(not b.shells[0].standing() and b.pot(Boiler.num("launch_s") + 0.5).origin.y > 1.0, "gone: %.1f m up" % b.pot(Boiler.num("launch_s") + 0.5).origin.y)
	while not th.lost.is_empty():
		await Kit.steps(self, 1)
	print("   spans %s" % [th.spans])
	t.check(th.spans.size() == 1 and float(th.spans[0].s) <= 3.4, "he was up again within the limit")
	# Out of its ring he keeps his feet, and looks up like everybody.
	f.teleport(b.position + b.landing() - b.way() * 3.2, true)
	m.wizard(2).f.teleport(b.position + b.landing() + Vector3(0.7, 0, 0.3), true)
	await _until(m, float(Boiler.num("land_s")) - 0.8)
	t.check(f.gaze != null and (f.gaze as Vector3).y > 10.0, "his eyes are on the hole")
	await _until(m, float(Boiler.num("land_s")) + 0.1)
	t.check(b.shells[0].standing() and not b.shells[1].standing(), "it is back, without its chimney")
	t.check(m.wizard(2).f.state == "down" and th.lost.has(m.wizard(2).f.get_instance_id()), "who stood under it flies")
	t.check(f.state == "stand", "who stood outside the ring does not")
	await _until(m, float(Boiler.num("lid_pick_s")) + 0.1)
	t.eq(b.wearer(), 0, "the lid is for her who threw him")
	while b.state == Things.ACTIVE:
		await Kit.steps(self, 1)
	t.check(b.state == Things.SPENT and b.shells[0].standing(), "a ruin that stands")
	var p := m.wizard(2).f.torso.global_position
	t.check(not th._inside(m.wizard(2).f, b.shells[0]), "nobody is left inside it (%.2f m from its middle)" % p.slide(Vector3.UP).distance_to(b.to_global(b.landing())))
	while not th.lost.is_empty():
		await Kit.steps(self, 1)
	t.check(th.spans.all(func(s): return s.s <= 3.4), "all within the limit: %s" % [th.spans])
	t.check(m.court.wizards.all(func(w): return w.f.gaze == null and w.f.alive), "all look where they like again, all alive")
	# It can still be beaten to pieces.
	for k in 6:
		_off(b, b.landing() + Vector3(1.0, 0, 0), 30.0)
	t.check(b.apart() and not b.shells[0].standing(), "and what is left breaks too")
	await Kit.close(self, m)


func test_hard_and_weak_and_every_seat() -> void:
	# From every side and by every seat it gives the same; a slow brush does not set it off.
	for seat in 4:
		var m := _room()
		var turn := TAU * seat / 4.0 + 0.3
		var ok := await _throw(m, seat, (seat + 1) % 4, 2.2 + 0.6 * seat, turn, 811000 + seat)
		var b := _b(m)
		t.check(ok and b.seat == (seat + 1) % 4, "seat %d throws seat %d into it" % [seat, (seat + 1) % 4])
		if ok:
			t.check(b.landing().normalized().dot(-b.way()) > 0.99 and absf(b.landing().length() - Boiler.num("back_m")) < 0.01, "it will come down a step back along the throw")
			while not m.court.things.lost.is_empty():
				await Kit.steps(self, 1)
			t.check(m.court.things.spans.all(func(s): return s.s <= 3.4), "%s" % [m.court.things.spans])
		await Kit.close(self, m)
	for mps: float in [1.2, 3.0, 9.0]:
		var m := _room()
		var b := _b(m)
		m.wizard(1).f.teleport(b.position + Vector3(0, 0, 1.45), true)
		await Kit.steps(self, 30)
		Knockback._throw(m.court.knock, m.wizard(1).f, (Vector3.FORWARD + Vector3.UP * 0.15).normalized() * mps, {"P": 0.0, "dv": mps, "tier": Knockback.DOWN,
			"dir": Vector3.FORWARD, "at": m.wizard(1).f.torso.global_position, "blast": false, "tk": true, "school": "telekinesis", "thrower": 0})
		await Kit.steps(self, 120)
		t.check((b.state == Things.ACTIVE) == (mps > 2.0), "at %.1f m/s: %s" % [mps, "off" if b.state == Things.ACTIVE else "nothing"])
		if b.state == Things.ACTIVE:
			await _until(m, 9.0)
			t.check(m.court.things.spans.all(func(s): return s.s <= 3.4), "%.1f m/s: %s" % [mps, m.court.things.spans])
		await Kit.close(self, m)


func test_a_key_takes_him_off_the_copper() -> void:
	for how: String in ["jump", "key"]:
		var m := _room()
		if t.check(await _throw(m), "in the copper"):
			await _until(m, 0.25)
			if how == "jump":
				m.inputs[1].jump()
			else:
				m.inputs[1].move_axis = Vector2(1, 0)
			await Kit.steps(self, 3)
			t.check(not m.court.things.held(m.wizard(1).f), how + ": off at once")
			m.inputs[1].move_axis = Vector2.ZERO
			while not m.court.things.lost.is_empty():
				await Kit.steps(self, 1)
			t.check(float(m.court.things.spans[0].s) <= 3.4, "%s: up after %.2f s" % [how, m.court.things.spans[0].s])
		await Kit.close(self, m)


func test_a_spell_a_dash_and_water() -> void:
	var m := _room()
	var b := _b(m)
	_off(b, Vector3(0.93, 0, 0), 26.0)
	t.check(b.state == Things.LOOSE, "one bolt loosens it")
	await Kit.steps(self, 60)
	_off(b, Vector3(0.93, 0, 0), 26.0)
	t.check(b.state == Things.ACTIVE and is_nan(b.roll()) and b.side().x > 0.95 and m.court.things.holds.is_empty(), "the second sets it off: a round dent, nobody in it")
	t.check(b.spelled("fire", 0, Vector3.ZERO, 5.0) == false, "fire is no answer")
	await _until(m, 1.5)
	t.check(b.spelled("ice", 0, Vector3.ZERO, -5.0) and b.cold(), "ice is")
	t.check(absf(m.court.things.age_of(b) - 1.5) < 0.05, "and its clock goes on")
	for w: Wizard in m.court.wizards:
		w.f.teleport(b.position + Vector3(sin(w.slot * 1.5), 0, cos(w.slot * 1.5)) * 2.6, true)
	var high := 0.0
	while b.state == Things.ACTIVE:
		await Kit.steps(self, 1)
		high = maxf(high, b.pot(m.court.things.age_of(b)).origin.y)
	t.check(high > 0.5 and high < 1.2 and b.shells[0].standing() and b.shells[1].standing(), "it hops %.2f m and stands" % high)
	t.check(m.court.wizards.all(func(w): return w.f.state == "stand") and b.wearer() < 0, "nobody is thrown, nobody gets a hat")
	await Kit.close(self, m)
	m = _room()
	b = _b(m)
	var w := m.wizard(1)
	w.f.teleport(b.position + Vector3(2.2, 0, 0), true)
	m.wizard(0).f.teleport(b.position + Vector3(-5, 0, 0), true)
	await Kit.steps(self, 60)
	DuelDodge.of(w).dodge(Vector3.LEFT)
	await Kit.steps(self, 40)
	t.check(b.state == Things.ACTIVE and b.seat == 1 and not is_nan(b.roll()), "a clumsy dash leaves an outline too")
	while not m.court.things.lost.is_empty():
		await Kit.steps(self, 1)
	t.check(m.court.things.spans.all(func(s): return s.s <= 3.4), "%s" % [m.court.things.spans])
	await Kit.close(self, m)


func test_the_ward_and_two_men_at_once() -> void:
	var m := _room()
	var b := _b(m)
	var th: Variant = m.court.things
	if not t.check(await _throw(m), "off"):
		await Kit.close(self, m)
		return
	# A second man thrown into it while it trembles: an ordinary wall to him, no second dent, no second start.
	var extra := b.extra
	var due := b.due
	await _until(m, 1.1)
	m.wizard(2).f.teleport(b.position + Vector3(-2.2, 0, 0), true)
	await Kit.steps(self, 12)
	Knockback._throw(m.court.knock, m.wizard(2).f, Vector3(6.0, 1.5, 0), {"P": 0.0, "dv": 6.2, "tier": Knockback.DOWN, "dir": Vector3.RIGHT,
		"at": m.wizard(2).f.torso.global_position, "blast": false, "tk": true, "school": "telekinesis", "thrower": 3})
	await Kit.steps(self, 100)
	t.check(b.extra == extra and b.due == due and not th.held(m.wizard(2).f), "the second man changes nothing in its play")
	t.eq(Bells.rows(m, "map_thing").size(), 1, "it went off once")
	await _until(m, float(Boiler.num("land_s")) - 1.1)
	# One stands in the ring with his Ward up and turned to it, one without.
	var at: Vector3 = b.to_global(b.landing())
	for s: int in [1, 2]:                               # (nobody else in it who could be thrown into her)
		m.wizard(s).f.teleport(at + Vector3(-6.0, 0, s * 1.5), true)
	for s: int in [0, 3]:
		m.wizard(s).f.teleport(at + Vector3(0, 0, 1.7 if s == 0 else -1.7), true)
		m.cams[s].yaw = Bells.yaw_to(m.wizard(s).f.torso.global_position, at)
	await Kit.steps(self, 20)
	var ci: CasterInput = m.inputs[0]
	ci.press(1 - ci.wand_hand())
	await _until(m, float(Boiler.num("land_s")) - 0.02)
	print("   ward %s, up %s, facing %s, she is %s off it, %s" % [DuelWard.of(m.wizard(0)).state(), DuelWard.of(m.wizard(0)).up, DuelWard.of(m.wizard(0)).facing(), m.wizard(0).f.torso.global_position - at, m.wizard(0).f.state])
	var before: int = th.log_.size()
	await _until(m, float(Boiler.num("land_s")) + 0.1)
	print("   ward %s, %s, %s" % [DuelWard.of(m.wizard(0)).state(), m.wizard(0).f.state, th.log_.slice(before)])
	t.check(m.wizard(0).f.state == "stand", "a raised Ward takes it")
	t.check(m.wizard(3).f.state == "down", "without one he is thrown")
	ci.unpress(1 - ci.wand_hand())
	while b.state == Things.ACTIVE or not th.lost.is_empty():
		await Kit.steps(self, 1)
	t.check(th.spans.all(func(s): return s.s <= 3.4), "%s" % [th.spans])
	await Kit.close(self, m)


func test_a_bot_leaves_the_ring() -> void:
	var m := _room()
	var b := _b(m)
	var bot := DuelBot.drive(m.court, m.casters[1], 4, 77)
	for s in [0, 2, 3]:
		m.wizard(s).f.teleport(b.position + Vector3(-7, 0, -2.0 + 2.0 * s), true)
	_off(b, Vector3(0, 0, 0.93))
	await _until(m, float(Boiler.num("launch_s")) + 0.1)
	m.wizard(1).f.teleport(b.to_global(b.landing()) + Vector3(0.4, 0, 0.3), true)
	t.check(not m.court.things.safe(b.to_global(b.landing())), "nobody comes back into it")
	var way := []
	while m.court.things.age_of(b) < float(Boiler.num("land_s")) - 0.05:
		await Kit.steps(self, 24)
		way.append(snappedf(m.wizard(1).f.torso.global_position.slide(Vector3.UP).distance_to(b.to_global(b.landing())), 0.01))
	print("   how far off it the bot is, every 0.2 s: %s; at %s from the middle, %s, axis %s, notes %s" % [way, m.wizard(1).f.torso.global_position - b.position, m.wizard(1).f.state,
		m.inputs[1].move_axis, bot.history.slice(-6)])
	var far := m.wizard(1).f.torso.global_position.slide(Vector3.UP).distance_to(b.to_global(b.landing()))
	t.check(far > Boiler.num("fell_m"), "the bot has left it: %.2f m" % far)
	await Kit.close(self, m)


func test_a_guest_sees_the_same_and_a_new_round_has_a_new_one() -> void:
	var sent := []
	var was := []
	var m := _room()
	t.check(await _throw(m), "off")
	for age: float in [0.3, 3.9, 7.8, 9.0]:
		var b := _b(m)
		while m.court.things.age_of(b) < age:
			await Kit.steps(self, 1)
		sent.append(Pose.new().capture(m))
		was.append([b.state, b.extra, b.pot(m.court.things.age_of(b)), b.shells[0].standing(), b.shells[1].standing(), b.wearer(), b.shells[0].global_transform])
	print("   the row: %s" % [sent[2].things])
	await Kit.close(self, m)
	m = _room({"replica": true})
	var pose := Pose.new()
	pose.freeze(m, 1)
	await Kit.steps(self, 3)
	for i in sent.size():
		var b := _b(m)
		t.check(pose.apply(m, bytes_to_var(var_to_bytes(sent[i]))), "packet %d" % i)
		var at: Vector3 = b.pot(m.court.things.age_of(b)).origin
		await Kit.steps(self, 1)
		var here := [b.state, b.extra, at, b.shells[0].standing(), b.shells[1].standing(), b.wearer(), b.shells[0].global_transform]
		t.check(here[0] == was[i][0] and here[1] == was[i][1] and here[3] == was[i][3] and here[4] == was[i][4] and here[5] == was[i][5], "the same state %s" % [here.slice(0, 2)])
		t.check(at.distance_to(was[i][2].origin) < 0.02 and (not here[3] or (here[6] as Transform3D).origin.distance_to(was[i][6].origin) < 0.05), "in the same place: %s" % [at])
	await Kit.close(self, m)
	m = _room({"round_s": 10.0, "final_test_at_s": 9.5, "between_s": 0.1, "players": 2})
	var b := _b(m)
	var id := b.get_instance_id()
	_off(b, Vector3(0, 0, 0.93))
	while b.state == Things.ACTIVE:
		await Kit.steps(self, 1)
	t.check(b.state == Things.SPENT, "spent for this round")
	m.court.rules.time_up()
	t.check(await Kit.wait_round(self, m, 2, 900), "the next round")
	t.check(_b(m).get_instance_id() != id and _b(m).state == Things.READY and _b(m).shells[0].standing() and _b(m).pot(0.0) == Transform3D.IDENTITY, "a whole one stands there")
	await Kit.close(self, m)


## Where every screen draws it: the look is built and led through its whole play without a word of complaint (no picture here).
func test_its_look_goes_through_the_whole_play() -> void:
	var m := _room()
	var b := _b(m)
	var view: Node3D = Boiler.View.new()
	b.drawn = true
	b.view = view
	b.add_child(view)
	view.setup(b)
	t.check(view.outer.cells.size() > 5000, "%d voxels outside, %d under them" % [view.outer.cells.size(), view.inner.cells.size()])
	t.check(await _throw(m), "off")
	var lid := false
	var took := {}
	for tick in 1300:
		await Kit.steps(self, 1)
		var from := Time.get_ticks_usec()
		view.draw(m.court.things.age_of(b))
		var sec := int(m.court.things.age_of(b))
		if not took.has(sec):
			took[sec] = []
		took[sec].append((Time.get_ticks_usec() - from) / 1000.0)
		lid = lid or (b.wearer() >= 0 and view._steam.visible_instance_count >= 0 and view._loose_lid.is_empty() and m.court.things.age_of(b) > float(Boiler.num("lid_s")) + 0.2
			and view.lid.global_position.distance_to(m.wizard(b.wearer()).f.by_name.head.global_position) < 0.4)
	t.check(lid, "the lid sits on her head")
	for sec: int in took:
		took[sec].sort()
		print("   second %d: drawn in %.2f ms (median), %.2f at most" % [sec, took[sec][took[sec].size() / 2], took[sec][-1]])
	m.cams[b.wearer()].current = true
	await frames(3)
	t.check(view._mine() and float(view._lid_mat.get_shader_parameter("thin")) > 0.8, "she who wears it sees through it")
	m.cams[(b.wearer() + 1) % 4].current = true
	await frames(3)
	t.check(not view._mine() and float(view._lid_mat.get_shader_parameter("thin")) == 0.0, "nobody else does")
	t.check(view._ground.visible and view._sky.visible and not view._plug.visible, "cracked stone and a hole in the roof stay")
	m.wizard(b.wearer()).f.fall(1.0, true)
	await frames(200)
	t.check(not view._loose_lid.is_empty() and view.lid.global_position.y < 0.3, "she falls: it lies on the floor")
	b.extra += Boiler.APART
	await frames(20)
	t.check(not view.pot.visible and view.has_node("Heap"), "beaten to pieces")
	await Kit.close(self, m)
