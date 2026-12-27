extends "res://tests/winter_bind_kit.gd"
const ID := "rime_hoop"
const Stitch := preload("res://scripts/duel/pairs/life_suture.gd")


func test_all_eight_forms() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "life+ice endings")
	await forms_on_a_man([ID])


func test_creature_forms_and_director_attack() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)
	await story_contact(ID)
	await story_contact(ID, true)


func contact_effect(_id: String, marks: Dictionary, _cast: Node) -> void:
	t.check(marks.has("shed") and marks.get("chilled") == marks.paid_off, "only the attacking creature meets the lash")


func test_rival_ward_and_burning_seed() -> void:
	await from_the_other_seat([ID])
	await winter_ward(ID)
	await winter_burn(ID)


func test_bot_aims_at_a_runner() -> void:
	await winter_bot("life+ice", true)


func test_hoop_is_on_one_ankle_and_not_a_joint_lock() -> void:
	var m := await duel()
	await lane(m, 6.4, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("hooped")), "the seed finds a grounded enemy"):
			var q: Dictionary = c.knots[f.get_instance_id()]
			t.check(q.limbs.size() == 1 and q.p in RuneTrap.shins_of(f) and not q.p.freeze, "one boot, free knee")
			winter_hit(f, f.torso, 1.8)
			t.check(f.has_meta(&"rime_hoop"), "a blow elsewhere does nothing to the hoop")
			winter_hit(f, q.p, 1.8)
			t.check(marks.has("snapped") and c.knots.is_empty() and not f.has_meta(&"rime_hoop"), "even a light knock at the ankle works")
			t.check(not RuneTrap.claim_control(f, 0.1), "breaking free does not clear immunity")
	await Kit.close(self, m)


func test_ordinary_grounded_jump_breaks_the_hoop() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("hooped") and f.on_ground), "a grounded boot"):
			t.check(m.wizard(1).jump(), "the wearer can still push off")
			t.check(marks.has("stamped") and not f.has_meta(&"rime_hoop"), "the ordinary foot plant broke the glass")
	await Kit.close(self, m)


func test_seal_halts_a_real_stump_then_fire_reopens_it() -> void:
	var m := await duel()
	await lane(m, 6.7, 5.0)
	var ally := m.wizard(1).f
	winter_friend(ally)
	var c := await cast_pair(m, BOOK[ID], "bolt", ally.torso.global_position)
	if winter_paid(c, ID, "bolt"):
		var events: Dictionary = c.told
		var gone: VoxelPart = ally.arm.L.fore
		var stump: VoxelPart = gone.parent_part
		ally.detach_limb(gone, {"removed": [], "severed": []})
		t.check(gone.severed and stump.stump, "real detached forearm")
		if t.check(await until(HZ, func(): return events.has("sealed")), "the friendly contact seeks the stump"):
			var clock_before := stump.stump_t
			await Kit.steps(self, 25)
			t.check(stump.stump_t == clock_before and gone.severed and not events.has("paid_off"), "only the stump stopped ticking and there was no hostile shove")
			pairs_of(m).touch("fire", "burn", stump.global_position)
			await Kit.steps(self, 10)
			t.check(events.has("thawed") and not stump.has_meta(&"rime_stump") and stump.stump_t > clock_before and gone.severed, "bleeding resumes after heat and the arm stays severed")
	await Kit.close(self, m)


func test_stitch_on_a_capped_stump_survives_thaw() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 5.9, 5.0)
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK[ID], "imbue", me.torso.global_position, 0.16)
	if winter_paid(c, ID, "imbue"):
		var events: Dictionary = c.told
		var gone: VoxelPart = me.arm.L.fore
		var stump: VoxelPart = gone.parent_part
		me.detach_limb(gone, {"removed": [], "severed": []})
		if t.check(await until(HZ, func(): return events.has("sealed")), "the armed sap coat responds to a new stump"):
			t.check(Stitch.close(stump), "actual shared treatment closes the paused wound")
			await Kit.steps(self, 3)
			t.check(events.has("stitched") and not stump.has_meta(&"rime_stump") and stump.stump_t >= 12.0 and gone.severed, "removing the cap cannot reopen treated tissue")
	await Kit.close(self, m)


func test_fire_releases_a_live_hoop() -> void:
	var m := await duel()
	await lane(m, 6.8, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt"):
		var events: Dictionary = c.told
		if t.check(await until(HZ, func(): return events.has("hooped")), "the ring is on the leg"):
			var q: Dictionary = c.knots[f.get_instance_id()]
			pairs_of(m).touch("fire", "burn", q.foot + UP * 0.1)
			t.check(events.has("melted") and not f.has_meta(&"rime_hoop") and c.knots.is_empty(), "flame frees the ankle immediately")
	await Kit.close(self, m)
