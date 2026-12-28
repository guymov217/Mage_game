extends "res://tests/mouth_kit.gd"
const ID := "rear_edge"
const ORDER := "space+blades"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await mouth_ward(ID, ORDER)
	await mouth_warning(ID, ORDER)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await mouth_bot(ORDER)
	await friendly_flue(ID, ORDER)



func test_a_large_cut_from_behind_does_not_open_a_first_stage() -> void:
	var m := await duel()
	await lane(m, 6.12, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position, 0.44)
	if windy_paid(c, ID, "bolt") and t.check(c.marks.size() == 1, "one rear signal"):
		var q: Dictionary = c.marks[0]
		var notes: Dictionary = c.told
		var cap: float = c.budget * Tuning.f("combo.payload_share")
		var aim: Vector3 = c.flat_aim()
		t.eq(c.spec.size_class, RecognitionResult.Size.LARGE, "large active hand")
		t.check((q.exit - q.at).dot(aim) > 1.99, "on the far side of the opponent")
		if t.check(await until(HZ, func(): return notes.has("whistle")), "the edge leaves with a whistle"):
			t.check(hits.is_empty(), "short flight before contact")
			if t.check(await until(HZ / 2, func(): return not hits.is_empty()), "rear hit"):
				var p: VoxelPart = hits[0].part
				var h: HitEvent = hits[0].h
				t.check(h.velocity.normalized().dot(aim) < -0.79 and h.momentum() <= cap + 0.001, "motion back toward the caster")
				t.check(h.kind == "cut" and h.has_meta(&"drop_limit") and h.has_meta(&"bone_safe") and not h.can_sever, "guarded payload")
				t.check(not f._stage_one(p, p.to_local(h.point)) and not p.severed and f.alive, "does not stage a new injury")
				t.check(RuneTrap.claim_control(f, 0.09), "no control lease")
	await Kit.close(self, m)


func test_stone_and_ice_shatter_a_whistling_blade() -> void:
	for school: String in ["earth", "ice"]:
		var m := await duel()
		await lane(m, 6.0, 5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m, f, ORDER)
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return notes.has("whistle")), "in flight"):
				var q: Dictionary = c.fields[0]
				pairs_of(m).touch(school, "bolt", q.exit.lerp(q.to, 0.46))
				await Kit.steps(self, HZ)
				t.check(notes.has("shattered") and not notes.has("pressure") and hits.is_empty(), "stopped by " + school)
		await Kit.close(self, m)


func test_an_existing_wound_is_still_never_finished_by_this_order() -> void:
	var m := await duel()
	await lane(m, 5.8, 5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)
	var hits := gravity_hits(m, f, ORDER)
	f.teleport(at + Vector3.BACK * 3.6, true)
	var c := await cast_pair(m, BOOK[ID], "rune", at)
	if windy_paid(c, ID, "rune"):
		var notes: Dictionary = c.told
		await Kit.steps(self, HZ)
		var p: VoxelPart = c.leg(f)
		f._fracture(p, Vector3.ZERO, 13.0, {}, 1)
		# Reset the whole stance at entry. Anchors left at the waiting spot
		# pull the feet away while the delayed blade is still opening.
		var shift := at - foot_of(f)
		f.teleport(at, true)
		for pose: Variant in f.feet.values():
			if pose != null:
				for point: String in ["anchor", "from", "land"]:
					pose[point] += shift
		if t.check(await until(2 * HZ, func(): return not hits.is_empty()), "actual floor trigger"):
			t.check(notes.has("sprung") and hits.size() == 1 and hits[0].part == p and hits[0].h.velocity.y > 0.0, "targeted heel")
			t.check(not p.severed and not SpellHits.severed_once(hits[0].h), "the existing stage remains attached")
	await Kit.close(self, m)


func test_rear_edge_cannot_cut_through_cover_raised_after_the_whistle() -> void:
	for blocked: bool in [false, true]:
		var m := await duel()
		await lane(m, 6.0, 5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m, f, ORDER)
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			var struck: Dictionary = c.struck
			if t.check(await until(HZ, func(): return notes.has("whistle")), "the paid blade has reached the open exit"):
				var q: Dictionary = c.fields[0]
				var start: Vector3 = q.exit
				var chest := f.torso.global_position
				t.check(not q.spent and hits.is_empty() and c.sees(start, chest), "there is a clear path before the cut")
				if blocked:
					flue_cover(m.court, start.lerp(chest, 0.5), Vector3(0.22, 2.6, 2.84))
					await Kit.steps(self, 2)
					t.check(not q.spent and not c.sees(start, f.torso.global_position), "real cover intercepts the return path in time")
				await Kit.steps(self, HZ)
				t.check(q.spent and q.gate.passes == 1, "the blade made the same single passage")
				if blocked:
					t.check(hits.is_empty() and struck.is_empty() and not notes.has("paid_off")
						and not notes.has("pressure"), "the intervening wall prevents both cut and impulse")
				else:
					t.check(hits.size() == 1 and struck.has(f.get_instance_id()) and notes.get("paid_off") == f,
						"the unobstructed blade actually cuts the target")
		await Kit.close(self, m)
