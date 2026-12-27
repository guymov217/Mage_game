extends "res://tests/red_gust_kit.gd"
const ID := "red_mist"
const Decoy := preload("res://scripts/duel/mirage_art.gd")


func test_all_eight_in_the_school_yard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "Blood then Air endings")
	await forms_on_a_man([ID])


func test_all_eight_on_a_moving_creature() -> void:
	await forms_on_a_beast([ID])
	await blood_beast(ID)


func test_counter_from_each_seat() -> void:
	await from_the_other_seat([ID])
	await boil_ward(ID)
	await rain_guard(ID)
	await rain_beast(ID, false)
	await rain_beast(ID, true)


func test_no_offer_when_the_arm_is_hurt() -> void:
	await rain_bot("blood+air")
	for row: Dictionary in Pairs.table()["blood+air"].bot:
		t.check("healthy_arm" in row["when"], "every tactic protects the casting arm")


func test_a_paid_wet_point_and_washable_dry_paint() -> void:
	var m := await duel()
	await lane(m, 7.2, 5.0)
	var f := m.wizard(1).f
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _result: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "blood+air":
			blows.append(h))
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if boil_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		if t.check(not c.thrown.is_empty(), "real swept dart in flight"):
			var dart: SolidPieces.Piece = c.thrown[0]
			t.check(dart.in_flight() and dart.kind == "cut" and is_equal_approx(dart.mass_kg, 0.2) and not dart.can_sever, "a light cutting dart")
		var fore: VoxelPart = c.casting_arm()
		var paid := float(c.ev.blood_debt)
		pairs_of(m).touch("life", "", fore.global_position)
		t.check(marks.has("sealed") and is_zero_approx(c.ev.open_cut) and c.ev.blood_debt == paid, "the arm can be tended without refunding the price")
		if t.check(await until(HZ, func(): return marks.has("fanned")) and is_instance_valid(c), "the fan starts on contact"):
			await Kit.steps(self, 6)
			t.check(blows.size() == 1 and blows[0].kind == "cut" and blows[0].wet > 0.0 and not blows[0].can_sever, "only the dart makes a wet cut")
			t.check(c.marked(f) and not c.marked(m.wizard(0).f), "the caster and the hit body stay distinct")
			pairs_of(m).touch("water", "", f.torso.global_position + UP * 3.0)
			pairs_of(m).touch("ice", "", f.torso.global_position)
			t.check(c.marked(f), "a missed wash and a freeze leave paint alone")
			pairs_of(m).touch("water", "", f.torso.global_position)
			t.check(not c.marked(f) and marks.get("washed") == f, "water must touch his body to wash it clean")
			await Kit.steps(self, 12)
			t.eq(blows.size(), 1, "the trailing fan cannot spend the wound twice")
	await Kit.close(self, m)


func test_a_solid_body_beyond_the_dart_is_painted_by_the_fan() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var c := await cast_at(d, a, BOOK[ID])
	if boil_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		var b := d.spawn("alchemy_toad", a.pos() + c.ev.aim_dir.slide(UP).normalized() * 2.28)
		if t.check(is_instance_valid(b), "a second real toad is standing beyond the first"):
			var id := b.get_instance_id()
			var cells: int = b.visual.cell_count()
			var hits: Dictionary = c.struck
			t.check(await until(2 * HZ, func(): return hits.has(id) and (not is_instance_valid(b) or not b.alive or b.visual.cell_count() < cells)),
				"the second creature loses its own cells to the follow-through")
			t.check(hits.size() == 2 and marks.has("pierced") and marks.has("fanned") and marks.has("stained"), "the one point and one fan struck two bodies")
	await shut(d)


func test_an_image_stays_clean_and_a_mist_does_not_soak() -> void:
	var m := await duel()
	await lane(m, 2.58, 5.0)
	var f := m.wizard(1).f
	var image := Decoy.new()
	m.court.add_child(image)
	image.place(f, f.torso.global_position + Vector3.BACK * 0.57, 7.0)
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "blood+air":
			blows.append(h))
	var c := await cast_pair(m, BOOK[ID], "burst", f.torso.global_position)
	if boil_paid(c, ID, "burst"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("stained")), "a paid spray reached him"):
			await Kit.steps(self, 9)
			image.track(5.0)
			t.check(c.stains.size() == 1 and c.marked(f) and not image.has_meta(c.STAIN), "an illusion beside the body stays clean")
			t.check(blows.size() == 1 and blows[0].kind == "blunt" and is_zero_approx(blows[0].wet) and is_zero_approx(ClothLayer.soak_k(f)), "the fan cannot set up a wet strike")
			await Kit.steps(self, ceili(HZ * Tuning.f("combo.red_mist.stain_s")) + 10)
			t.check(not f.has_meta(&"red_mist_painter"), "the paint also wears off naturally")
	await Kit.close(self, m)
