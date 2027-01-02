extends "res://tests/duel_a_kit.gd"
## The old cactus of the greenhouse (scripts/ordan/maps/things/cactus.gd) in its own room: who is thrown into it sticks, leans back
## with it, and is sent home, often to the one who threw him; the top comes down on the far side; the flower finds a head. The
## answers: a key, a step, a dash, a Ward, fire. The same on a guest; new in every round; nowhere in ranked.
## Many throws and many people under it: test_thing_cactus_many.gd.
const Kit := preload("res://tests/duel_c_kit.gd")
const Bells := preload("res://tests/bell_throw_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Things := preload("res://scripts/ordan/maps/map_things.gd")
const Cactus := preload("res://scripts/ordan/maps/things/cactus.gd")
const Look := preload("res://tests/thing_kit.gd")


static var arrived_mps := 0.0      # how fast he still was with a part of him at its tub (hurl)


static func room(holder: Node, more := {}) -> DuelMatch:
	var guest: bool = more.get("replica", false)
	var o := {"mode": "net", "arena": "greenhouse", "party": true, "players": 4, "round_s": 60.0, "final_test_at_s": 59.0,
		"dedicated": not guest, "local_slot": 1}
	o.merge(more, true)
	var m := Kit.start(holder, o)
	m._fight()
	var pulses := m.court.get_node_or_null("PartyRules")
	if pulses != null:
		pulses.set_physics_process(false)
	return m


static func cactus(m: DuelMatch) -> Cactus:
	return m.court.things.things[0] if m.court.things != null else null


## `who` stands `far` m from it on the side `turn` and flies at it at `mps`; `by` behind him, `behind` m further, `aside` m off the line.
static func hurl(holder: Node, m: DuelMatch, who := 1, by := 0, turn := 0.6, far := 2.4, mps := 7.0, behind := 1.6, aside := 0.3, miss := 0.0) -> void:
	var b := cactus(m)
	var n := Vector3(sin(turn), 0, cos(turn))
	var side := n.cross(Vector3.UP)
	for w: Wizard in m.court.wizards:
		if w.slot != by and w.slot != who:
			w.f.teleport(b.position - n.rotated(Vector3.UP, 0.9 * (w.slot - 2.5)) * 5.5, true)
	m.wizard(who).f.teleport(b.position + n * far + side * miss, true)
	m.wizard(by).f.teleport(b.position + n * (far + behind) + side * aside, true)
	m.cams[by].yaw = Bells.yaw_to(m.wizard(by).f.torso.global_position, b.position)
	m.cams[who].yaw = m.cams[by].yaw
	await Kit.steps(holder, 30)
	if m.protected_until.size() > who:
		m.protected_until[who] = 0.0
		m.protected_until[by] = 0.0
	m.wizard(who).f.untouchable = false
	m.wizard(by).f.untouchable = false
	var dir := -n
	Knockback._throw(m.court.knock, m.wizard(who).f, dir * mps + Vector3.UP * 1.2, {"P": 0.0, "dv": mps, "tier": Knockback.DOWN, "dir": dir, "at": m.wizard(who).f.torso.global_position,
		"blast": false, "tk": true, "school": "telekinesis", "thrower": by})
	arrived_mps = 0.0
	for tick in 160:
		if cactus(m).state == Cactus.ACTIVE:
			break
		for q: VoxelPart in m.wizard(who).f.parts:
			if (q.global_position - b.position).slide(Vector3.UP).length() - q.half_ext.x < Cactus.FOOT + 0.1:
				arrived_mps = maxf(arrived_mps, Knockback.com_velocity(m.wizard(who).f).slide(Vector3.UP).length())
		await Kit.steps(holder, 1)


static func until(holder: Node, m: DuelMatch, age: float) -> void:
	while cactus(m).state == Cactus.ACTIVE and m.court.things.age_of(cactus(m)) < age:
		await Kit.steps(holder, 1)


static func off(b: Cactus, from: Vector3, J := 70.0) -> void:
	b.shells[1].struck(b.position + from + Vector3.UP * 1.1, J, -from.normalized())


func test_only_the_social_greenhouse_has_it() -> void:
	t.check(ResourceLoader.exists(Things.DIR + "cactus.gd") and Things.SPOTS.greenhouse[0] == "cactus", "it is this map's thing")
	for o: Dictionary in [{"party": false, "ranked": true, "players": 2}, {"party": false, "players": 2}, {"party": true, "teams": true, "players": 4}, {"party": true, "cup": true, "players": 2}]:
		var m := Kit.start(self, {"mode": "net", "arena": "greenhouse", "dedicated": true, "local_slot": 1}.merged(o, true))
		t.check(m.court.things == null, "none with %s" % [o])
		await Kit.close(self, m)
	Bells.gag("cactus", false)
	var m := room(self)
	t.check(m.court.things == null, "its switch takes it away")
	Bells.gag("cactus", true)
	await Kit.close(self, m)
	for hall: Array in [[2, false], [3, false], [4, false], [4, true], [5, true], [6, true], [7, true], [8, true]]:
		var seats: int = hall[0]
		m = room(self, {"players": seats, "open_arena": hall[1]})
		var b := cactus(m)
		# (Nobody is hidden behind it as they start: half of everybody at least is seen from every seat, by his eye and by his camera.)
		await Kit.steps(self, 30)
		Look.mark(b)
		await Kit.steps(self, 1)
		var views := Look.views(m, 0.11)      # (its needles)
		print("   %s seats: of the one least seen %.2f is seen" % [hall, Look.least(views)])
		t.check(views.size() == seats * (seats - 1) and Look.least(views) >= 0.5, "%s seats: everybody sees everybody: %s" % [hall, views.filter(func(r): return minf(r[2], r[3]) < 0.5)])
		Look.mark(b, false)
		var far := {}
		for s: Marker3D in m.court.spawns:
			far[snappedf(s.position.distance_to(b.position), 0.01)] = true
		t.check(far.keys().max() - far.keys().min() <= 4.0 and far.keys().max() / far.keys().min() < 1.25, "%s seats, each about as far from it: %s" % [hall, far.keys()])
		# (Where its rounds come to lie, whatever way it falls, stands nothing that was built there.)
		var hit := {}
		b.state = Cactus.SPENT
		for k in 16:
			b.blow = Vector3(sin(TAU * k / 16.0), 0, cos(TAU * k / 16.0)) * 6.0
			b.extra = 7.0
			for i in 5:
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = Cactus.drum(0.34, 0.4)
				q.transform = b.global_transform * b.piece(i, 9.0) * Transform3D(Basis.IDENTITY, Vector3(0, (Cactus.ROUNDS[i][0] + Cactus.ROUNDS[i][1]) * 0.5 + 0.05, 0))
				q.collision_mask = VoxelPart.LAYER_WORLD
				var own: Array[RID] = []
				for s: Breakable in b.shells:
					own.append(s.get_rid())
				q.exclude = own
				for r: Dictionary in m.court.get_world_3d().direct_space_state.intersect_shape(q, 4):
					if r.collider is Breakable:
						hit["round %d, %.1f m out: %s %.1f %.1f" % [i, q.transform.origin.slide(Vector3.UP).length(), r.collider.get_script().get_global_name() if r.collider.get_script() != null else r.collider.name, r.collider.position.x - b.position.x, r.collider.position.z - b.position.z]] = true
		b.state = Cactus.READY
		b.blow = Vector3.ZERO
		b.extra = 0.0
		t.check(hit.is_empty(), "%d seats: free ground all round where it comes down: %s" % [seats, hit.keys()])
		await Kit.close(self, m)


func test_he_sticks_leans_and_comes_home() -> void:
	var m := room(self)
	var b := cactus(m)
	var th: Variant = m.court.things
	await hurl(self, m)
	if not t.check(b.state == Cactus.ACTIVE, "thrown into it"):
		await Kit.close(self, m)
		return
	var f := m.wizard(1).f
	var she := m.wizard(0).f
	t.check(th.held(f) and b.pricked(1) and b.seat == 1, "he sticks")
	var blood: float = f.blood
	await until(self, m, 0.35)
	var out := {}
	for q: VoxelPart in f.parts:
		if Cactus.HUG.has(String(q.part_name)) and th.holds[f.get_instance_id()].rel.has(q):
			out[String(q.part_name)] = snappedf(q.global_position.distance_to(b.carrier(th.age_of(b)) * (th.holds[f.get_instance_id()].rel[q] as Transform3D).origin), 0.01)
	print("   how far each part is from its place on it: %s" % [out])
	t.check(out.values().max() < 0.4 and float(out.torso) < 0.15, "every part of him is on it")
	await until(self, m, 0.6)
	var mid := Knockback.com(f)
	var tip: Vector3 = b.at(Cactus.H, 0.6).origin
	await until(self, m, 1.1)
	t.check(mid.distance_to(Knockback.com(f)) < 0.12 and tip.distance_to(b.at(Cactus.H, 1.1).origin) < 0.22, "then nothing moves: he %.2f m, its tip %.2f m in half a second" % [mid.distance_to(Knockback.com(f)), tip.distance_to(b.at(Cactus.H, 1.1).origin)])
	t.check(tip.dot(b.way()) > 1.2 and (mid - b.position).dot(b.way()) > -0.35, "leant far back: the tip %.2f m, he %.2f m from the middle" % [tip.dot(b.way()), (mid - b.position).dot(b.way())])
	await until(self, m, b.release_s() + 0.1)
	t.check(not th.held(f) and Knockback.com_velocity(f).dot(b.home_way()) > 4.0, "and home he goes: %.1f m/s" % Knockback.com_velocity(f).dot(b.home_way()))
	await until(self, m, 2.0)
	t.check(Bells.rows(m, "cactus_met").size() == 1 and b.pricked(0) and she.state != "stand", "he meets her who threw him: %s, she is %s" % [Bells.rows(m, "cactus_met"), she.state])
	await until(self, m, float(Cactus.num("land_s")) + 0.1)
	t.check(not b.shells[3].standing() and b.shells[1].standing(), "its top is off, its stump stands")
	while not th.lost.is_empty():
		await Kit.steps(self, 1)
	print("   spans %s, log %s" % [th.spans, th.log_])
	t.check(th.spans.size() >= 2 and th.spans.all(func(s): return s.s <= 3.41), "both were up again within the limit")
	await until(self, m, 4.85)
	t.eq(b.wearer(), 1, "the flower is his")
	while b.state == Cactus.ACTIVE:
		await Kit.steps(self, 1)
	await Kit.steps(self, 60)
	t.check(b.state == Cactus.SPENT and b.shells[6].standing() and b.shells[7].standing(), "its rounds lie there and are solid")
	t.check(m.court.wizards.all(func(w): return w.f.alive and w.f.state == "stand" and w.f.can_stand()), "all alive, on their feet")
	print("   blood %.1f to %.1f, cord %s" % [blood, f.blood, f.cord_mark()])
	var d := 0
	for w: Wizard in m.court.wizards:
		for s: Breakable in b.shells:
			d += 1 if th._inside(w.f, s) else 0
	t.eq(d, 0, "nobody stands in any of it")
	await Kit.close(self, m)


func test_every_side_seat_and_speed() -> void:
	for row: Array in [[0, 1, 0.3, 2.0, 5.0], [1, 2, 1.9, 2.6, 6.5], [2, 3, 3.5, 3.2, 7.0], [3, 0, 5.0, 2.2, 9.0], [0, 3, 2.7, 1.6, 2.6]]:
		var m := room(self)
		await hurl(self, m, row[1], row[0], row[2], row[3], row[4])
		var b := cactus(m)
		t.check(b.state == Cactus.ACTIVE and b.seat == row[1], "%s: off" % [row])
		if b.state == Cactus.ACTIVE:
			t.check(b.lean_deg() >= 46.0 and b.lean_deg() <= 66.0 and b.home_way().angle_to(-b.way()) < 0.38, "it leans %.0f degrees" % b.lean_deg())
			await until(self, m, 3.0)
			while not m.court.things.lost.is_empty():
				await Kit.steps(self, 1)
			t.check(m.court.things.spans.all(func(s): return s.s <= 3.41), "%s" % [m.court.things.spans])
		await Kit.close(self, m)


func test_the_answers() -> void:
	# He: a key. Off at once, and it swings back empty.
	for how: String in ["jump", "key"]:
		var m := room(self)
		await hurl(self, m)
		await until(self, m, 0.3)
		if how == "jump":
			m.inputs[1].jump()
		else:
			m.inputs[1].move_axis = Vector2(1, 0)
		await Kit.steps(self, 3)
		t.check(not m.court.things.held(m.wizard(1).f), how + ": off at once")
		m.inputs[1].move_axis = Vector2.ZERO
		await until(self, m, 2.4)
		t.check(Bells.rows(m, "cactus_met").is_empty() and m.wizard(0).f.state == "stand", how + ": nobody comes home, she stands")
		while not m.court.things.lost.is_empty():
			await Kit.steps(self, 1)
		t.check(m.court.things.spans.all(func(s): return s.s <= 3.41), "%s: %s" % [how, m.court.things.spans])
		await Kit.close(self, m)
	# She: a step aside, or the Ward turned to it.
	for how: String in ["step", "ward"]:
		var m := room(self)
		await hurl(self, m)
		var b := cactus(m)
		var she := m.wizard(0).f
		if how == "step":
			await until(self, m, 0.3)
			t.check(not m.court.things.safe(she.torso.global_position), "she stands on the line")
			she.teleport(she.torso.global_position * Vector3(1, 0, 1) + b.home_way().cross(Vector3.UP) * 1.4, true)
		else:
			m.cams[0].yaw = Bells.yaw_to(she.torso.global_position, b.position)
			m.inputs[0].press(1 - m.inputs[0].wand_hand())
		await until(self, m, 2.2)
		t.check(she.state == "stand" and not b.pricked(0), "%s: she keeps her feet (%s)" % [how, she.state])
		t.check(m.court.things.log_.any(func(e): return e.what == "release"), "and he was sent")
		if how == "ward":
			m.inputs[0].unpress(1 - m.inputs[0].wand_hand())
		while not m.court.things.lost.is_empty():
			await Kit.steps(self, 1)
		t.check(m.court.things.spans.all(func(s): return s.s <= 3.41), "%s: %s" % [how, m.court.things.spans])
		await Kit.close(self, m)
	# Fire: no needles, nobody thrown.
	var m := room(self)
	var b := cactus(m)
	t.check(b.spelled("fire", 2, b.position + Vector3(0.4, 1.2, 0), 3.0) and b.state == Cactus.ACTIVE and b.burnt(), "fire sets its needles off")
	t.check(b.danger(0.5).is_empty(), "and it is no danger to anybody")
	while b.state == Cactus.ACTIVE:
		await Kit.steps(self, 1)
	t.check(b.at(Cactus.H, 9.0).origin.y < 2.6 and m.court.things.spans.is_empty(), "it hangs its head: the tip at %.1f m" % b.at(Cactus.H, 9.0).origin.y)
	t.check(not b.spelled("fire", 2, b.position, 3.0), "once")
	await Kit.close(self, m)


func test_a_spell_and_a_dash() -> void:
	var m := room(self)
	var b := cactus(m)
	off(b, Vector3(0.42, 0, 0), 26.0)
	t.check(b.state == Cactus.LOOSE, "one bolt: it stands crooked")
	await Kit.steps(self, 60)
	off(b, Vector3(0.42, 0, 0), 26.0)
	t.check(b.state == Cactus.ACTIVE and not b.pricked(0) and not b.pricked(1) and m.court.things.holds.is_empty() and b.way().x < -0.9, "the second bends it over with nobody on it")
	m.wizard(2).f.teleport(b.position + b.way() * 1.7 + Vector3(0, 0, 0.1), true)
	m.wizard(3).f.teleport(b.position + b.way() * 4.2, true)
	while b.state == Cactus.ACTIVE and m.court.things.age_of(b) < 2.45:
		await Kit.steps(self, 1)
	t.check(m.wizard(2).f.state == "down" and b.pricked(2), "who ran behind it gets the top: %s" % m.wizard(2).f.state)
	t.check(m.wizard(3).f.state == "stand", "who stood clear of it does not")
	while b.state == Cactus.ACTIVE or not m.court.things.lost.is_empty():
		await Kit.steps(self, 1)
	t.check(m.court.things.spans.all(func(s): return s.s <= 3.41), "%s" % [m.court.things.spans])
	await Kit.close(self, m)
	m = room(self)
	b = cactus(m)
	m.wizard(1).f.teleport(b.position + Vector3(1.9, 0, 0), true)
	m.wizard(0).f.teleport(b.position + Vector3(-5, 0, 0), true)
	await Kit.steps(self, 60)
	DuelDodge.of(m.wizard(1)).dodge(Vector3.LEFT)
	await Kit.steps(self, 40)
	t.check(b.state == Cactus.ACTIVE and b.seat == 1 and b.pricked(1), "a clumsy dash sticks too")
	while b.state == Cactus.ACTIVE or not m.court.things.lost.is_empty():
		await Kit.steps(self, 1)
	t.check(m.court.things.spans.all(func(s): return s.s <= 3.41), "%s" % [m.court.things.spans])
	await Kit.close(self, m)


func test_a_bot_leaves_the_line() -> void:
	var m := room(self)
	var b := cactus(m)
	await hurl(self, m, 1, 2, 0.6, 2.4, 7.0, 1.8, 0.0)
	var bot := DuelBot.drive(m.court, m.casters[2], 4, 77)
	await until(self, m, float(b.release_s()) + 0.35)
	var d := (m.wizard(2).f.torso.global_position - b.position).slide(Vector3.UP)
	t.check(d.slide(b.home_way()).length() > 0.5 or m.court.things.safe(m.wizard(2).f.torso.global_position), "the bot has stepped off the line: %.2f m (%s)" % [d.slide(b.home_way()).length(), bot.history.slice(-3)])
	await Kit.close(self, m)


func test_a_guest_sees_the_same_and_a_new_round_has_a_new_one() -> void:
	var sent := []
	var was := []
	var ages := [0.3, 0.9, 1.3, 1.8, 2.6, 4.2, 5.5]
	var m := room(self)
	await hurl(self, m)
	t.check(cactus(m).state == Cactus.ACTIVE, "off")
	for age: float in ages:
		var b := cactus(m)
		while m.court.things.age_of(b) < age:
			await Kit.steps(self, 1)
		sent.append(Pose.new().capture(m))
		var now: float = m.court.things.age_of(b)
		was.append([b.state, b.extra, b.at(Cactus.H, now), b.top(now), b.piece(3, now), b.flower(now), b.shells.map(func(s): return s.standing())])
	print("   the row: %s" % [sent[-1].things])
	await Kit.close(self, m)
	for late: int in [0, 4]:                       # (a guest from the beginning, and one who comes in the middle)
		m = room(self, {"replica": true})
		var pose := Pose.new()
		pose.freeze(m, 1)
		await Kit.steps(self, 3)
		for i in range(late, sent.size()):
			var b := cactus(m)
			t.check(pose.apply(m, bytes_to_var(var_to_bytes(sent[i]))), "packet %d" % i)
			var now: float = m.court.things.age_of(b)
			var here := [b.state, b.extra, b.at(Cactus.H, now), b.top(now), b.piece(3, now), b.flower(now)]
			await Kit.steps(self, 1)
			t.check(here[0] == was[i][0] and here[1] == was[i][1], "the same row %s" % [here.slice(0, 2)])
			for k in range(2, 6):
				t.check((here[k] as Transform3D).origin.distance_to(was[i][k].origin) < 0.02 and (here[k] as Transform3D).basis.y.distance_to(was[i][k].basis.y) < 0.02, "at %.1f s the same place (%d)" % [ages[i], k])
			t.check(b.shells.slice(0, 6).map(func(s): return s.standing()) == was[i][6].slice(0, 6), "at %.1f s the same solids" % ages[i])
		await Kit.close(self, m)
	m = room(self, {"round_s": 10.0, "final_test_at_s": 9.5, "between_s": 0.1, "players": 2})
	var b := cactus(m)
	var id := b.get_instance_id()
	off(b, Vector3(0, 0, 0.42))
	while b.state == Cactus.ACTIVE:
		await Kit.steps(self, 1)
	m.court.rules.time_up()
	t.check(await Kit.wait_round(self, m, 2, 900), "the next round")
	t.check(cactus(m).get_instance_id() != id and cactus(m).state == Cactus.READY and cactus(m).shells[3].standing() and not cactus(m).shells[7].standing(), "a whole one stands there")
	await Kit.close(self, m)


## Where every screen draws it: the look is built and led through its whole play without a word of complaint (no picture here).
func test_its_look_goes_through_the_whole_play() -> void:
	var m := room(self)
	var b := cactus(m)
	var from := Time.get_ticks_usec()
	var view: Node3D = Cactus.View.new()
	b.drawn = true
	b.view = view
	b.add_child(view)
	view.setup(b)
	var n := 0
	var deep := 0
	for p: Dictionary in view.parts:
		n += p.skin.cells.size()
		deep += p.flesh.cells.size()
	print("   %d voxels outside, %d inside, %d needles; grown in %.0f ms" % [n, deep, view.parts.reduce(func(a, p): return a + p.rows.size(), 0), (Time.get_ticks_usec() - from) / 1000.0])
	t.check(n > 6000 and deep > 2500, "it is full")
	await hurl(self, m)
	var took := {}
	var worn := false
	for tick in 120 * 6:
		await Kit.steps(self, 1)
		from = Time.get_ticks_usec()
		view.draw(m.court.things.age_of(b))
		view._process(1.0 / 120.0)
		var sec := int(m.court.things.age_of(b))
		if not took.has(sec):
			took[sec] = []
		took[sec].append((Time.get_ticks_usec() - from) / 1000.0)
		var head: VoxelPart = m.wizard(1).f.by_name.head
		worn = worn or (b.wearer() == 1 and m.court.things.age_of(b) > Cactus.num("flower_s") and view.flower.global_position.distance_to(head.global_position) < 0.75)
	for sec: int in took:
		took[sec].sort()
		print("   second %d: drawn in %.2f ms (median), %.2f at most" % [sec, took[sec][took[sec].size() / 2], took[sec][-1]])
	t.check(worn, "the flower sits on his head")
	t.check(view._worn.has(1) and view._worn.has(0) and not (view._worn[1].nodes as Array).is_empty(), "he and she are full of needles: %s" % [view._worn.keys()])
	t.check(view.parts.slice(1).all(func(p): return p.flesh.visible), "the rounds are open and full")
	off(b, Vector3(0.42, 0, 0), 30.0)
	t.check(view.parts[0].skin.gone.size() > 0, "a blow still bites into the stump")
	m.court.things._stage(b, Cactus.READY, 0.0)
	t.check(view._worn.is_empty() and view.parts[0].skin.gone.is_empty() and not view.parts[2].flesh.visible, "whole again")
	b.spelled("fire", 2, b.position, 3.0)
	for tick in 120 * 3:
		await Kit.steps(self, 1)
		view.draw(m.court.things.age_of(b))
	await Kit.close(self, m)
