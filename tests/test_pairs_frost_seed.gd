extends "res://tests/frost_dial_kit.gd"
const ID := "frost_seed"


func test_a_seed_in_each_form() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "ice then time")
	await forms_on_a_man([ID])


func test_moving_beast_and_real_coat() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)
	await frost_story_coat(ID)


func test_rival_ward_and_friend() -> void:
	await from_the_other_seat([ID])
	await winter_ward(ID)
	await frost_friends(ID)


func test_bot_alternatives() -> void:
	await frost_bot(true)


func test_real_exit_cells_follow_the_limb_and_split_one_budget() -> void:
	for form: String in ["bolt", "burst"]:
		var m := await duel()
		await lane(m, 5.4 if form == "bolt" else 2.34, 5.0)
		var f := m.wizard(1).f
		var hits := []
		m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, res: Dictionary) -> void:
			if who == f and h.get_meta(&"pair", "") == "ice+time":
				hits.append({"event": h, "limb": p, "at": h.point, "result": res}))
		var c := await cast_pair(m, BOOK[ID], form, f.torso.global_position)
		if winter_paid(c, ID, form):
			var events: Dictionary = c.told
			var cap: float = c.budget
			if t.check(await until(HZ, func(): return events.has("seed")), "a seed in a real stab"):
				var id := f.get_instance_id()
				var link: Dictionary = c.marks[id]
				var first: Vector3 = link.stud.at()
				t.check(link.stud.holds() and link.arms == (3 if form == "burst" else 1), "one limb holds every seed")
				f.teleport(foot_of(f) + Vector3.FORWARD * 1.84, true)
				await Kit.steps(self, HZ / 2)
				t.check(hits.size() == 1 and link.stud.at().distance_to(first) > 1.1, "it moved, it did not grow early")
				await Kit.steps(self, HZ * 3 / 4)
				t.check(events.has("grown") and hits.size() == int(link.arms) + 1, "one exit or three separate exits")
				var spent := 0.0
				for q: Dictionary in hits:
					spent += q.event.momentum()
					if q.event.has_meta(&"seed_exit"):
						t.check(q.limb == events.seed and q.at.distance_to(first) > 1.0 and not q.event.can_sever and not q.result.is_empty(), "a live exit on the same moving limb")
				t.check(spent <= cap + 0.01, "all exits have one budget")
		await Kit.close(self, m)


func test_local_heat_or_chaos_erases_growth() -> void:
	await winter_burn(ID)
	for school: String in ["fire", "chaos"]:
		var m := await duel()
		await lane(m, 5.7, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if winter_paid(c, ID, "bolt"):
			var events: Dictionary = c.told
			if t.check(await until(HZ, func(): return events.has("seed")), "a live seed"):
				var link: Dictionary = c.marks[f.get_instance_id()]
				pairs_of(m).touch(school, "burn", link.stud.at() + UP * 3.0)
				t.eq(c.marks.size(), 1, "distant heat misses")
				pairs_of(m).touch(school, "burn", link.stud.at())
				await Kit.steps(self, HZ + HZ / 4)
				t.check(events.has("melted" if school == "fire" else "cancelled") and not events.has("grown"), "no wound after cancellation")
		await Kit.close(self, m)


func test_a_struck_bay_only_extends_toward_the_shooter_after_the_warning() -> void:
	var m := await duel()
	await lane(m, 8.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "wall", foot_of(f) - Vector3.RIGHT * 3.48)
	if winter_paid(c, ID, "wall"):
		await Kit.steps(self, HZ)
		if t.check(c.posts.size() >= 3, "physical ice wall"):
			var post: Dictionary = c.posts[c.posts.size() >> 1]
			var centre: Vector3 = post.at + UP * 0.96
			var way: Vector3 = c.flat_aim()
			var p := SpellPhysics.bolt({"cast": 415515, "school": "earth", "size": 1, "charge": 1.0, "from": centre + way * 1.8,
				"to": centre, "draw":false, "speed":23.0, "J":10.0, "caster":f})
			if t.check(p != null and await until(HZ / 2, func(): return post.has("due")), "a swept return primes one bay"):
				await Kit.steps(self, HZ / 2)
				t.check(not c.told.has("spines") and post.face.dot(way) > 0.8, "one full warning")
				t.check(await until(HZ, func(): return c.told.has("spines")), "real wall spines")
				t.check(c.posts.filter(func(s): return s.has("opened")).size() == 1, "adjacent posts stay quiet")
				pairs_of(m).touch("fire", "burn", centre)
				t.check(not c.posts.has(post) and c.told.has("melted"), "the struck bay opens")
	await Kit.close(self, m)


func test_a_real_lodged_edge_is_pried_loose_without_a_new_strike() -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	await lane(m, 5.4, 5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "imbue", f.torso.global_position, 0.16)
	if winter_paid(c, ID, "imbue"):
		winter_hit(me, me.torso, 7.0)
		await Kit.steps(self, 3)
		t.check(c.told.has("shed") and c.weapons.is_empty(), "a blunt strike does not forge a blade")
		var at := me.torso.global_position + Vector3.RIGHT * me.torso.half_ext.x
		var p: SolidPieces.Piece = m.court.solid.spawn({"mat": "blade", "kind": "cut", "size_m": 0.163, "mass_kg":0.2, "caster": f,
			"cast":415519, "pos":at, "vel":Vector3.LEFT * 3.0, "can_sever":false})
		m.court.solid._lodge(p, me.torso, at, Vector3.LEFT, {"kind":"lodge", "tip_m":0.163, "depth_m":0.035})
		p.hold_dv = 25.0
		if t.check(await until(HZ / 4, func(): return c.weapons.has(p.id)), "the coat recognised its actual guest"):
			t.check(p.state == SolidPieces.LODGED and p.part == me.torso, "still in that part")
			t.check(await until(HZ + HZ / 3, func(): return c.told.has("pried")), "growth released that blade")
			t.check(p.state != SolidPieces.LODGED and p.hits > 0 and c.struck.is_empty(), "no weapon reinjury or remote stab")
	await Kit.close(self, m)
