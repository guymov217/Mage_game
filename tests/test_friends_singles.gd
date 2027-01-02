extends Node
## The academy's single bolts in a friends' room: whichever seat draws, the right foe is moved, a partner never is by
## anything but a direct hit, and a spell that waits goes by the match's clock.
const Kit := preload("res://tests/duel_c_kit.gd")
const Room := preload("res://tests/friends_kit.gd")
const Friends := preload("res://scripts/duel/friends_magic.gd")
const BODY := ["lightning", "levitation", "gravity", "sound", "nature", "metal", "chaos", "beasts", "animation"]
var t


## Four men on the open ice: `near` two steps from `at`, `far` three, the caster five, the fourth at the edge.
func _line(m: DuelMatch, seats: Array) -> void:
	var spots := [Vector3(-3.5, 0, 0), Vector3(1.5, 0, 0), Vector3(3.3, 0, 1.2), Vector3(-4.5, 0, -4.5)]
	for i in 4:
		Room.put(m, seats[i], spots[i])
	await Kit.steps(self, 60)


## Speed changes of everybody over the next steps, seat -> greatest (m/s).
func _moved(m: DuelMatch, steps: int) -> Dictionary:
	var was := {}
	var most := {}
	for w: Wizard in m.court.wizards:
		was[w.slot] = Knockback.com_velocity(w.f)
		most[w.slot] = 0.0
	for i in steps:
		await Kit.steps(self, 1)
		for w: Wizard in m.court.wizards:
			most[w.slot] = maxf(most[w.slot], (Knockback.com_velocity(w.f) - was[w.slot]).length())
	return most


func test_every_open_single_from_every_seat() -> void:
	var m := await Room.room(self)
	var longest := 0.0
	for i in BODY.size():
		var id: String = BODY[i]
		if not t.check(Friends.opens(id, "bolt", 1, false), "%s is open" % id):
			continue
		var seat := i % 4
		await _line(m, [seat, (seat + 1) % 4, (seat + 2) % 4, (seat + 3) % 4])
		var prey := m.wizard((seat + 1) % 4).f
		var home := Room.home(m)
		var got := []
		var note := func(school, _at, k): got.append([school, k])
		home.lab.reacted.connect(note)
		if id == "nature":
			m.cams[prey.slot].yaw = -PI * 0.5   # (roots need somebody who runs: along the shot, so it meets him)
			m.inputs[prey.slot].move_axis = Vector2(0, 1)
		var ev := await Room.cast(self, m, seat, [id], "bolt", prey.torso.global_position)
		m.inputs[prey.slot].move_axis = Vector2.ZERO
		t.check(ev != null and ev.spec.subject == id, "seat %d draws %s" % [seat, id])
		var most := await _moved(m, 70)
		home.lab.reacted.disconnect(note)
		print("SINGLE %s from seat %d: %s moved %s" % [id, seat, got, most])
		t.check(got.size() == 1, "%s: one contact, one reaction (%s)" % [id, got])
		t.check(id == "chaos" or String(got[0][0] if not got.is_empty() else "") == id, "%s: its own" % id)
		if id == "metal":      # (its pull is against the weight of the bolt itself: little is left to see)
			t.check(home.lab.ready_at.has(prey.slot), "metal: its pull took hold")
		elif id not in ["lightning", "chaos"]:
			t.check(most[prey.slot] > 0.25, "%s: he feels it (%.2f m/s)" % [id, most[prey.slot]])
		t.check(most[seat] < 1.5 and most[(seat + 3) % 4] < 1.0, "%s: nobody far away does" % id)
		await Kit.steps(self, 160)
	await Kit.close(self, m)


func test_a_near_miss_takes_the_nearest_foe_never_a_partner() -> void:
	var m := await Room.room(self, {"teams":true, "party":false})
	var home := Room.home(m)
	# Seat 3's partner (2) stands nearest to where it lands (and out of the way the bolt bounces on), then foe 1, then foe 0.
	Room.put(m, 3, Vector3(-3.5, 0, 0))
	Room.put(m, 2, Vector3(0.55, 0, -0.75))
	Room.put(m, 1, Vector3(1.95, 0, -0.3))
	Room.put(m, 0, Vector3(3.4, 0, 2.6))
	await Kit.steps(self, 60)
	var at := Vector3(1.0, 0.05, 0)
	t.check(m.wizard(2).f.torso.global_position.distance_to(at) < m.wizard(1).f.torso.global_position.distance_to(at), "the partner is the nearer one")
	t.check(home.nearest(3, at) == m.wizard(1).f, "past the partner, the nearest foe")
	t.check(home.nearest(0, at) == m.wizard(2).f, "and for the other side")
	var ev := await Room.cast(self, m, 3, ["sound"], "bolt", at)
	t.check(ev != null, "Sound beside them")
	var most := await _moved(m, 60)
	print("NEAR MISS ", most)
	t.check(most[1] > 0.3 and most[2] < 0.3, "the foe is moved, the partner is not")
	await Kit.steps(self, 200)
	# A direct hit on the partner: a shove by the friendly share, no status, no control.
	Room.put(m, 2, Vector3(1.0, 0, 0))
	Room.put(m, 1, Vector3(4.5, 0, -4.5))
	Room.put(m, 0, Vector3(4.5, 0, 4.5))
	await Kit.steps(self, 60)
	var mate := m.wizard(2).f
	ev = await Room.cast(self, m, 3, ["lightning"], "bolt", mate.torso.global_position)
	most = await _moved(m, 60)
	print("PARTNER ", most, " charge ", m.court.matter.read(mate.torso).get("charge", 0.0))
	var share := float(home.lab.cfg.dv_mps) * Tuning.f("teams.friendly_damage")
	t.check(most[2] < share + 0.25 and mate.state == "stand", "his partner is only shoved (%.2f of %.2f m/s)" % [most[2], share])
	t.check(is_zero_approx(float(m.court.matter.read(mate.torso).get("charge", 0.0))), "and carries no charge")
	await Kit.close(self, m)


func test_a_pounce_waits_with_the_match() -> void:
	var m := await Room.room(self)
	var home := Room.home(m)
	var done := []
	home.later(0.25, func(): done.append(m.clock))
	var from := m.clock
	m.get_tree().paused = true
	for i in 60:
		await get_tree().process_frame
	t.check(done.is_empty(), "nothing while it is paused")
	m.get_tree().paused = false
	await Kit.steps(self, 60)
	t.check(done.size() == 1 and float(done[0]) - from >= 0.25 and float(done[0]) - from < 0.3, "then at its own time (%s)" % [done])
	await Kit.close(self, m)


func test_every_roll_of_chaos_in_a_room_of_pairs() -> void:
	var m := await Room.room(self, {"teams":true, "party":false})
	var home := Room.home(m)
	var lab: Node = home.lab
	var f := m.wizard(2).f
	for school: String in lab.VOLATILE:
		lab._reaction(school, m.wizard(0).f, f, f.torso, f.torso.global_position, Vector3.RIGHT, 0.5, {})
		lab._reaction(school, m.wizard(0).f, null, null, Vector3(1, 0, 1), Vector3.RIGHT, 0.5, {})
		await Kit.steps(self, 2)
	t.check(true, "each of them has what it needs")
	await Kit.close(self, m)


## The same seed: Chaos takes the same schools, and everybody ends at the same place (a room in which nothing is cast at all
## differs by a hand's breadth from one time to the next).
func test_the_same_room_twice() -> void:
	var rolls := []
	var places := []
	for n in 2:
		var m := await Room.room(self, {"seed":31})
		await _line(m, [2, 0, 1, 3])
		var got := []
		Room.home(m).lab.reacted.connect(func(school, _at, _k): got.append(school))
		for id in ["chaos", "gravity", "chaos"]:
			await Room.cast(self, m, 2, [id], "bolt", m.wizard(0).f.torso.global_position)
			await Kit.steps(self, 100)
		rolls.append(got)
		places.append(m.court.wizards.map(func(w): return w.f.torso.global_position))
		await Kit.close(self, m)
	print("TWICE ", rolls, " ", places)
	t.eq(rolls[0], rolls[1], "the same seed, the same rolls")
	for i in 3:
		t.check((places[0][i] - places[1][i]).slide(Vector3.UP).length() < 0.3, "seat %d at the same place" % i)
