extends "res://tests/hearth_kit.gd"
const ID := "slag"


func test_all_eight_forms() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "gravity then fire")
	await forms_on_a_man([ID])


func test_moving_beast_and_real_coat() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)
	await story_contact(ID)
	await story_contact(ID, true)
	await story_contact(ID, false, "shed", true)


func test_rival_and_friend() -> void:
	await from_the_other_seat([ID])
	await quarry_friends(ID)


func test_bot_alternatives() -> void:
	await hearth_bot(false)


func test_release_beside_another_live_well() -> void:
	await free_once(ID)
	await preguarded(ID)


func test_the_visible_shadow_precedes_every_landing() -> void:
	for escape: bool in [true, false]:
		var m := await duel()
		await lane(m, 6.1, 5.0)
		var f := m.wizard(1).f
		var hits := quarry_hits(m, f, "gravity+fire")
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if winter_paid(c, ID, "bolt") and t.check(c.marks.size() == 1, "one real marker"):
			var marks: Dictionary = c.told
			var point: Dictionary = c.marks[0]
			var cap: float = c.budget
			var art := []
			c.paint(art)
			t.check(art.size() > 42 and is_equal_approx(float(point.due) - float(point.born), Tuning.f("combo.gravity_drop_delay_s")), "weight and real gravity tell")
			await Kit.steps(self, HZ / 4)
			t.check(c.wells.is_empty() and c.pulls.is_empty() and hits.is_empty(), "no early wound or pull")
			if escape:
				f.teleport(point.at + Vector3.FORWARD * 3.73, true)
			if t.check(await until(HZ, func(): return marks.has("well")), "the shadow becomes hot"):
				await Kit.steps(self, 8)
				if escape:
					t.check(hits.is_empty() and not marks.has("caught"), "a fast sidestep clears the landing")
				else:
					t.check(hits.size() == 1 and marks.has("paid_off"), "one real overhead hit")
					check_quarry_cap(hits, cap)
		await Kit.close(self, m)


func test_a_front_ward_does_not_cover_the_sky() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var me := m.wizard(0).f
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK[ID])
	if winter_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ * 2, func(): return marks.has("landed")) and marks.get("paid_off") == me and not marks.has("ward"), "the front shield leaves the ceiling open")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_heat_fades_into_the_same_cold_ammunition() -> void:
	for wet: bool in [false, true]:
		var m := await duel()
		await lane(m, 8.1, 5.0)
		var at := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
		var c := await cast_pair(m, BOOK[ID], "bolt", at)
		if winter_paid(c, ID, "bolt"):
			var events: Dictionary = c.told
			var pool: Dictionary = pairs_of(m).water_floor.lay(c.marks[0].at, 0.82, 4.3)
			t.check(not pool.is_empty(), "real water on the ground")
			if t.check(await until(HZ, func(): return events.has("lump")), "budgeted slag body"):
				var p: Breakable.Piece = events.lump
				var q: Dictionary = c.wells[0]
				var initial: float = q.hot
				t.check(p in Breakable.pieces and p.freeze and p.has_meta(&"hot_slag") and not p.is_in_group(&"ammo"), "physical and counted while hot")
				t.check(is_equal_approx(p.mass, Tuning.f("combo.furnace.slag_mass")) and events.has("steamed") and not pairs_of(m).water_floor.pools.has(pool), "a hot mass evaporates the pool")
				await Kit.steps(self, HZ / 4)
				t.check(float(q.hot) < initial and not c.sees(p.global_position - Vector3.RIGHT, p.global_position + Vector3.RIGHT), "cooling cover blocks an actual ray")
				if wet:
					pairs_of(m).touch("water", "bolt", p.global_position)
					t.check(events.has("quenched") and c.wells.is_empty() and c.pulls.is_empty(), "water kills the heat immediately")
				else:
					await Kit.steps(self, HZ * 2)
					t.check(not events.has("quenched") and events.has("cold"), "natural cooling deadline")
				t.check(events.get("ammo") == p and p.is_in_group(&"ammo") and not p.has_meta(&"hot_slag") and p in Breakable.pieces, "same piece left for either side")
		await Kit.close(self, m)


func test_a_missing_bridge_gets_a_second_warning_below() -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	await lane(m, 8.5, 5.0)
	var mid := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 0.18, 2.4)
	var b := Breakable.make(m.court, "ac_low_wall", "wood", mid, 0.0, box, UP * 0.87, [], {}, false)
	b.has_chunk_model = false
	await Kit.steps(self, 4)
	var c := await cast_pair(m, BOOK[ID], "raise", mid + UP * 0.96)
	if winter_paid(c, ID, "raise") and t.check(_story_receipt(c, ID, "raise"), "the room accepted the raised weight"):
		var events: Dictionary = c.told
		if t.check(await until(HZ, func(): return events.has("lump")), "a genuine wood support"):
			t.check(c.wells[0].get("bridge") == b and c.wells[0].at.y > 0.75, "the bridge bears the first lump")
			var first: Breakable.Piece = events.lump
			b.away()
			if t.check(await until(HZ / 3, func(): return events.has("through")), "a new lower marker"):
				t.check(c.marks.size() == 1 and c.wells.is_empty() and c.marks[0].at.y < 0.19 and not events.has("ammo"), "no suspended piece or second immediate blow")
				await Kit.steps(self, HZ)
				t.check(not is_instance_valid(first) and c.wells.size() == 1 and c.wells[0].at.y < 0.19, "the debris settled below")
	await Kit.close(self, m)


func test_an_ally_under_the_marker_is_safe_when_the_weight_actually_lands() -> void:
	var m := await duel()
	await lane(m, 6.1, 5.0)
	var f := m.wizard(1).f
	winter_friend(m.wizard(0).f)
	winter_friend(f)
	var hits := quarry_hits(m, f, "gravity+fire")
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt") and t.check(_story_receipt(c, ID, "bolt") and c.marks.size() == 1, "paid drop in an allied lane"):
		var events: Dictionary = c.told
		var initial: Vector3 = c.marks[0].at
		if t.check(await until(HZ, func(): return events.has("well")), "the real weight has landed"):
			await Kit.steps(self, 8)
			var key := f.get_instance_id()
			t.check(c.wells.size() == 1 and c.flat_gap(f, initial) < float(c.cfg.bolt_m), "the ally stayed under the falling weight")
			t.check(hits.is_empty() and not c.struck.has(key) and not c._given.has(key), "no friendly damage on landing")
			t.check(not c.pulls.has(key) and not c.burns.has(key), "no friendly pull or hot spot")
	await Kit.close(self, m)
