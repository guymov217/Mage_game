extends "res://tests/gravity_kit.gd"
const ID := "maelstrom"
const ORDER := "water+gravity"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await gravity_bot(ORDER)


func test_the_loose_stone_is_returned() -> void:
	await well_ammo(ID)


func test_a_near_miss_turns_wet_feet_without_a_hit() -> void:
	for counter: String in ["ice", "levitation", "dry"]:
		var m := await duel()
		# Keep a visible side miss. Aim through the desired landing tile
		# because the water body's lower face contacts the floor before its centre.
		await lane(m, 4.2, 6.78)
		var f := m.wizard(1).f
		var aim := foot_of(f) + Vector3.FORWARD * 0.98 + Vector3.RIGHT * 0.54
		var hits := gravity_hits(m, f, ORDER)
		var c := await cast_pair(m, BOOK[ID], "bolt", aim)
		if windy_paid(c, ID, "bolt"):
			var marks: Dictionary = c.told
			var ready := await until(HZ, func(): return marks.get("turned")==f)
			if t.check(ready, "one wet tangent"):
				var pool: Dictionary = marks.pool
				var before := f.torso.global_position
				var offset := (before - (pool.at as Vector3)).slide(UP).length()
				t.check(offset > float(c.cfg.bolt_m) and offset <= float(pool.r), "wet feet outside the actual impact core")
				t.check(absf(f.reel_turn) > 0.001 and absf(f.reel_turn) <= deg_to_rad(Tuning.f("combo.maelstrom.spin_deg")), "bounded body turn")
				await Kit.steps(self, HZ / 6)
				var d := (before - (pool.at as Vector3)).slide(UP).normalized()
				var motion := (f.torso.global_position - before).slide(UP)
				t.check(hits.is_empty() and motion.dot(UP.cross(d)) > 0.025 and motion.dot(d) < -0.009, "wet rim draws along and inward without a second blow")
				match counter:
					"ice":
						pairs_of(m).touch("ice", "bolt", pool.at)
						t.check(marks.has("bowl") and c.ice != null and not c.ice.cells.is_empty(), "real fixed ice")
					"levitation":
						pairs_of(m).touch("levitation", "bolt", f.torso.global_position)
					"dry":
						f.teleport(aim + Vector3.BACK * 2.64, true)
				await Kit.steps(self, 4)
				t.check(marks.has("free") and (not is_instance_valid(c) or c.pulls.is_empty()), "one release by " + counter)
				t.check(f.reel_turn_t <= 0.0, "the body stops twisting after " + counter)
				await Kit.steps(self, HZ * 2)
				t.check(not pairs_of(m).water_floor.pools.has(pool) and marks.has("drained"), "owned water drains")
		await Kit.close(self, m)


func test_ice_turns_the_jet_in_flight() -> void:
	var m := await duel()
	await lane(m, 9.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1, "swept water mass"):
		var p: SolidPieces.Piece = c.thrown[0]
		var first := p.vel
		pairs_of(m).touch("ice", "bolt", p.pos)
		t.check(first.angle_to(p.vel) > 0.53 and c.told.has("deflected"), "ice turns a live jet")
	await Kit.close(self, m)


func test_both_fronts_and_all_four_fields_check_the_summoner() -> void:
	for tag: String in ["maelstrom", "deluge", "cairn", "meteor", "topple", "downburst"]:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var c := await coat_in_room(d, a, BOOK[tag])
		if windy_paid(c, tag, "imbue") and t.check(c.source == d.wizard.f and c.source.slot == 0 and c.home.can_hit(a), tag + " sees a real live creature"):
			c.source.set_meta(&"duel_players", 4)
			c.source.set_meta(&"duel_side", 0)
			for owner: int in [-1, 0, 1, 2, 3, -1]:
				a.memory["summoner"] = owner
				var allowed: bool = c.ready_for(a) if tag in ["topple", "downburst"] else c.eligible(a)
				t.eq(allowed, owner < 0 or owner >= 2, tag + " checks the present summoner")
				if tag == "deluge" and not allowed:
					# A wave on a teammate's feet cannot apply the direct
					# soaking effect before the ownership check.
					c._crest({"single":0,"at":foot_of(a),"rim":1.0}, a, 0.0)
					t.check(not c.washed.has(a.get_instance_id()) and not c.told.has("wet"), "friendly splash does not wash the leg")
				if tag in ["topple", "downburst"] and not allowed:
					t.check(not c.can_claim(a), tag + " a friendly summon cannot be tipped")
			a.memory.erase("summoner")
			t.check(c.struck.is_empty(), tag + " target checks never deliver a free hit")
		await shut(d)
