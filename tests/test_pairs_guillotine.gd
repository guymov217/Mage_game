extends "res://tests/gravity_kit.gd"
const ID := "guillotine"
const ORDER := "gravity+blades"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await gravity_bot(ORDER)



func test_warn_step_roof_levitate_and_pay_once() -> void:
	await gravity_warning(ID, ORDER)


func test_intercept_the_warning_with_earth_or_ice() -> void:
	for school: String in ["earth", "ice"]:
		var m := await duel()
		await lane(m, 6.0, 5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m, f, ORDER)
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt") and t.check(c.marks.size() == 1, "warning"):
			var marks: Dictionary = c.told
			pairs_of(m).touch(school, "bolt", c.marks[0].at + UP * 1.72)
			t.check(marks.has("broken") and c.marks.is_empty(), "cut off by " + school)
			await Kit.steps(self, HZ)
			t.check(hits.is_empty() and not marks.has("paid_off"), "no drop through cover")
		await Kit.close(self, m)


func test_a_large_standing_strike_alone_cannot_open_stage_one() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position, 0.44)
	if windy_paid(c, ID, "bolt"):
		t.eq(c.spec.size_class, RecognitionResult.Size.LARGE, "large hand")
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return not hits.is_empty()), "real overhead cut"):
			var h: HitEvent = hits[0].h
			var p: VoxelPart = hits[0].part
			t.check(h.has_meta(&"drop_limit") and h.has_meta(&"bone_safe") and not h.can_sever, "event scoped guard")
			t.check(marks.has("weighted") and not marks.has("qualified") and not marks.has("finished"), "knockdown cannot qualify its own strike")
			t.check(not p.severed and not f._stage_one(p, p.to_local(h.point)) and f.alive, "no fracture or opening from the blade payload")
	await Kit.close(self, m)


func test_down_and_prepared_require_a_real_large_fall() -> void:
	for big: bool in [false, true]:
		var m := await lab_match(BOOK[ID], {"foe":"still"})
		await lane(m, 6.0, 7.25)
		var f := m.wizard(1).f
		var hits := gravity_hits(m, f, ORDER)
		var ci := m.court.caster
		var size := 0.44 if big else 0.22
		await draw_until(m.court, m.casters[0], BOOK[ID], "bolt", func(first: int) -> Stroke: return pair_stroke(m, BOOK[ID], "bolt", size, first))
		if t.check(ci.charged(), "real loaded blade"):
			# A fallen duellist with an old fracture, as in test_hook. The
			# stroke, target ray, landing and second stage all run in game.
			f.fall(2.0)
			await Kit.steps(self, HZ)
			var p: VoxelPart = f.by_name.shinR
			if p.global_position.y < f.by_name.shinL.global_position.y:
				p = f.by_name.shinL
			f._fracture(p, Vector3.ZERO, 13.0, {}, 1)
			t.check(f.state == "down" and not p.severed and p.fracture == 1, "only the first stage predates the strike")
			# Aim at the ground outside the exposed shin. A reticle on the
			# near face can miss as the fallen body rolls during the warning.
			var other: VoxelPart = f.by_name.shinR if p==f.by_name.shinL else f.by_name.shinL
			var outward := (p.global_position-other.global_position).slide(UP).normalized()
			var mark := p.global_position.slide(UP) + outward * 0.20
			aim_at(m, mark)
			await tap(m.court, ci.wand_hand())
			await Kit.steps(self, 1)
			var c: Node = pairs_of(m).last
			if windy_paid(c, ID, "bolt"):
				var marks: Dictionary = c.told
				t.check((c.spec.size_class == RecognitionResult.Size.LARGE) == big, "size read from the real stroke")
				if t.check(await until(HZ, func(): return not hits.is_empty()), "queued cut lands"):
					var h: HitEvent = hits[0].h
					t.check(hits.size() == 1 and hits[0].part == p and not h.can_sever, "the exposed shin receives one cut")
					t.check(marks.has("marker") and mark.distance_to(marks.marker)<0.04, "a fixed mark rather than a tracking blade")
					if big:
						t.check(marks.get("finished") == p and p.severed and h.has_meta(&"prior_stage"), "only the marked prior injury can finish")
						t.check(f.alive and not f.head.severed and not f.torso.severed, "one part")
					else:
						t.check(not marks.has("qualified") and not marks.has("finished") and not p.severed, "ordinary blade remains depth only")
		await Kit.close(self, m)
