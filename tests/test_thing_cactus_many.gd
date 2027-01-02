extends "res://tests/duel_a_kit.gd"
## The old cactus (scripts/ordan/maps/things/cactus.gd) many times: sixty throws into it from everywhere in rooms of 2, 4 and 6
## seats, its top on people who walk, stand and lie, and a round that ends in the middle, the last one of the match as well.
## THROWS=n: so many in each room; LANDINGS=n. The rest of it: test_thing_cactus.gd.
const Kit := preload("res://tests/duel_c_kit.gd")
const Bells := preload("res://tests/bell_throw_kit.gd")
const One := preload("res://tests/test_thing_cactus.gd")
const Cactus := preload("res://scripts/ordan/maps/things/cactus.gd")


## Whole again: everybody new, the cactus too.
func _anew(m: DuelMatch, seats: int) -> void:
	var th: Variant = m.court.things
	for s in seats:
		m.respawn(s, Vector3(sin(TAU * s / seats), 0, cos(TAU * s / seats)) * 5.5, 0.0)
	th._stage(th.things[0], Cactus.READY, 0.0)
	th.spans.clear()
	th.log_.clear()


func _hurt(f: Fighter) -> String:
	if not f.alive:
		return "dead"
	for q: VoxelPart in f.parts:
		if not is_instance_valid(q) or q.severed:
			return "a limb off"
	if f.cord_legs < 0.99 or not f.can_stand():
		return "legs %.2f %s" % [f.cord_legs, f.can_stand()]
	return ""


func test_sixty_throws() -> void:
	var n := int(OS.get_environment("THROWS")) if OS.get_environment("THROWS") != "" else 22
	var all := []
	var none := []
	var hurt := []
	var far := []
	var seen := {"thrown": 0, "stuck": 0, "sent": 0, "met": 0, "met her": 0, "flower": 0}
	for seats: int in [2, 4, 6]:
		var rng := RandomNumberGenerator.new()
		rng.seed = 40 + seats
		for i in n:
			# (A room of its own for each throw: whole people, a whole cactus; six seats are an open arena.)
			var m := One.room(self, {"players": seats, "open_arena": seats > 4})
			var b := One.cactus(m)
			var th: Variant = m.court.things
			var who := rng.randi() % seats
			var by := (who + 1 + rng.randi() % (seats - 1)) % seats
			var row := [who, by, TAU * (i + rng.randf()) / n, rng.randf_range(1.5, 4.0), rng.randf_range(3.5, 9.0), rng.randf_range(1.2, 3.0), rng.randf_range(-0.7, 0.7), rng.randf_range(-0.28, 0.28)]
			await One.hurl(self, m, row[0], row[1], row[2], row[3], row[4], row[5], row[6], row[7])
			seen.thrown += 1
			if b.state != Cactus.ACTIVE:
				# (A screen caught him, or he came down before it and only slid against its foot: slower than `body_mps` is no throw.)
				print("   not reached: %s, he was at it at %.1f m/s" % [[seats, i, row, Knockback.com(m.wizard(who).f) - b.position], One.arrived_mps])
				if One.arrived_mps > float(Tuning.value("party.things").body_mps):
					none.append([seats, i, row, One.arrived_mps])
				else:
					seen.thrown -= 1
				await Kit.close(self, m)
				continue
			seen.stuck += 1 if th.held(m.wizard(who).f) else 0
			var up := {}
			while b.state == Cactus.ACTIVE or not th.lost.is_empty():
				await Kit.steps(self, 1)
				for w: Wizard in m.court.wizards:
					var at := w.f.torso.global_position
					if at.y < -0.1 or at.slide(Vector3.UP).length() > 19.0:
						far.append([seats, i, w.slot, at])
			seen.sent += 1 if th.log_.any(func(e): return e.what == "release") else 0
			var met: Array = th.log_.filter(func(e): return e.what == "met")
			seen.met += 1 if not met.is_empty() else 0
			seen["met her"] += 1 if met.any(func(e): return e.slot == by) else 0
			seen.flower += 1 if b.wearer() >= 0 else 0
			for s: Dictionary in th.spans:
				all.append(float(s.s))
				if s.s > 3.41:
					print("   late: %s %s" % [[seats, i, row], s])
			for w: Wizard in m.court.wizards:
				var h := _hurt(w.f)
				if h != "":
					hurt.append([seats, i, w.slot, h])
			await Kit.close(self, m)
	all.sort()
	print("   %s" % [seen])
	print("   %d times somebody was without control: %.2f / %.2f / %.2f s" % [all.size(), all[0], all[all.size() / 2], all[-1]])
	t.check(seen.thrown >= n * 3 - 4 and none.is_empty(), "each body thrown at it sets it off: %s" % [none])
	t.check(seen.stuck == seen.thrown and seen.sent == seen.stuck, "and sticks, and is sent home: %s" % [seen])
	t.check(all[-1] <= 3.41, "nobody over the limit: %.2f s" % all[-1])
	t.check(hurt.is_empty(), "nobody dead, maimed or lame: %s" % [hurt])
	t.check(far.is_empty(), "nobody in the floor or through the wall: %s" % [far.slice(0, 4)])
	t.check(seen["met her"] * 3 >= seen.thrown, "he comes home to who threw him often enough: %d of %d" % [seen["met her"], seen.thrown])


## Its top comes down on people: who walks, who stands, who lies there already.
func test_twenty_times_on_people() -> void:
	var n := int(OS.get_environment("LANDINGS")) if OS.get_environment("LANDINGS") != "" else 21
	var all := []
	var hurt := []
	var inside := []
	var felled := {"walks": 0, "stands": 0}
	var lay := []
	var m := One.room(self, {"players": 4, "open_arena": true, "round_s": 2000.0, "final_test_at_s": 1999.0})
	var b := One.cactus(m)
	var th: Variant = m.court.things
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in n:
		_anew(m, 4)
		await Kit.steps(self, 40)
		var a := TAU * rng.randf()
		One.off(b, Vector3(sin(a), 0, cos(a)) * 0.42)
		var how: String = ["walks", "stands", "lies"][i % 3]
		var spot := b.position + b.way() * rng.randf_range(0.9, 2.7) + b.way().cross(Vector3.UP) * rng.randf_range(-0.6, 0.6)
		var f := m.wizard(1).f
		m.protected_until[1] = 0.0
		f.untouchable = false
		await One.until(self, m, float(Cactus.num("land_s")) - 0.56)
		if how == "walks":
			var from := b.way().cross(Vector3.UP) * 1.1
			f.teleport(spot + from, true)
			m.cams[1].yaw = Bells.yaw_to(spot + from, spot)
			m.inputs[1].move_axis = Vector2(0, 1)
		else:
			f.teleport(spot, true)
			m.cams[1].yaw = TAU * rng.randf()
			if how == "lies":
				f.fall(1.4, true)
		await One.until(self, m, float(Cactus.num("land_s")) + 0.06)
		m.inputs[1].move_axis = Vector2.ZERO
		if felled.has(how):
			felled[how] += 1 if th.lost.has(f.get_instance_id()) else 0
		var t0 := m.clock
		# (He who lay there by himself is not on the board's clock: he is given the same time before he counts as late.)
		while b.state == Cactus.ACTIVE or not th.lost.is_empty() or (how == "lies" and t0 > 0.0 and m.clock - t0 < 5.0):
			await Kit.steps(self, 1)
			if how == "lies" and f.state == "stand" and t0 > 0.0:
				lay.append(m.clock - t0)
				t0 = -1.0
		await Kit.steps(self, 90)
		for s: Dictionary in th.spans:
			all.append(float(s.s))
			if s.s > 3.41:
				print("   late: %s %s %s" % [i, how, s])
		var h := _hurt(f)
		if h != "":
			hurt.append([i, how, h])
		for s in b.shells.size():
			if th._inside(f, b.shells[s]):
				inside.append([i, how, s])
	all.sort()
	print("   felled %s of %d each; %.2f / %.2f / %.2f s" % [felled, n / 3, all[0], all[all.size() / 2], all[-1]])
	t.check(felled.values().all(func(k): return k * 2 >= n / 3), "it fells who is under it: %s" % [felled])
	print("   who lay there already stood again after %s s" % [lay])
	t.check(all[-1] <= 3.41 and lay.size() == n / 3 and lay.max() <= 3.41, "nobody over the limit")
	t.check(hurt.is_empty(), "nobody dead, maimed or lame: %s" % [hurt])
	t.check(inside.is_empty(), "nobody is left in a round of it: %s" % [inside])
	await Kit.close(self, m)


## The bell rings while he hangs there, flies, or the top falls; once a round, once the match. It plays to its end and holds nobody.
func test_the_round_or_the_match_ends_in_the_middle() -> void:
	for last: bool in [false, true]:
		for at: float in [0.7, 1.3, 1.7]:
			var m := One.room(self, {"players": 2, "between_s": 6.0}.merged({"max_rounds": 1} if last else {}, true))
			await One.hurl(self, m)
			var b := One.cactus(m)
			if not t.check(b.state == Cactus.ACTIVE, "off"):
				await Kit.close(self, m)
				continue
			await One.until(self, m, at)
			m.court.rules.time_up()
			for tick in 120 * 5:
				await Kit.steps(self, 1)
				if m.phase not in ["over", "match_over"]:
					break
			var what := "%s ends at %.1f s (%s)" % ["the match" if last else "the round", at, m.phase]
			t.check(m.phase == ("match_over" if last else "over") and m.court.things.age_of(b) > b.play_s() and m.court.things.holds.is_empty() and b.shells[1].standing() and not b.shells[3].standing() and b.shells[10].standing(), what + ": it came to its end, holds nobody")
			var f := m.wizard(1).f
			t.check(f.alive and f.state == "stand", what + ": he is %s" % f.state)
			await Kit.close(self, m)
