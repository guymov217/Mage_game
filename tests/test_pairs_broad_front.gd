extends "res://tests/size_wind_kit.gd"
const ID := "broad_front"
const ORDER := "size+air"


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
	await gauge_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_the_same_push_travels_narrow_or_wide() -> void:
	for back in [false,true]:
		var drives := []
		var widths := []
		for gap: float in [2.85,9.3]:
			var m := await lab_match(BOOK[ID])
			await lane(m,gap,5.0)
			var f := m.wizard(1).f
			var aim := f.torso.global_position
			var hits := gravity_hits(m,f,ORDER)
			var c := await small_cast(m, ID, aim) if back else await cast_pair(m, BOOK[ID], "bolt", aim)
			if windy_paid(c, ID, "bolt"):
				var notes: Dictionary = c.told
				t.check(not notes.has("pressure"), "before the front arrives")
				if t.check(await until(HZ, func(): return hits.size() == 1), "the travelled front actually hits"):
					t.check(notes.has("cloud_lane") and not f.has_meta(&"measure_owner"), "clears air without resizing a body")
					t.check(float(notes.drive) > 0.0 and float(notes.drive) <= Tuning.f("combo.max_push"), "bounded impulse")
					widths.append(float(notes.scale_hit))
					drives.append(float(notes.drive))
			await Kit.close(self,m)
		if t.check(drives.size() == 2, "both distances"):
			t.eq(widths[1] > widths[0], not back, "polarity changes the radius profile")
			t.eq(drives[1] > drives[0], back, "narrower means stronger at that same distance")


func test_size_pinches_the_wall_but_the_centre_still_pushes() -> void:
	var m := await lab_match(BOOK.broad_front)
	await lane(m, 8.0, 5.0)
	var f := m.wizard(1).f
	var mid := foot_of(m.wizard(0).f).lerp(foot_of(f), 0.5)
	var hits := gravity_hits(m, f, "size+air")
	var c := await cast_pair(m, BOOK.broad_front, "wall", mid)
	if windy_paid(c, "broad_front", "wall") and t.check(await until(HZ, func(): return is_instance_valid(c) and c.fields.size() >= 3), "paid gust spanning the crossing"):
		var rows: Array = c.fields
		var strip: Dictionary = rows[rows.size() >> 1]
		for q: Dictionary in rows:
			pairs_of(m).touch("size", "bolt", q.at)
		await Kit.steps(self, 5)
		t.check(c.told.has("narrowed") and float(strip.r) < float(strip.peak) * 0.8 and hits.is_empty(), "narrower strip, no pressure at the old range")
		f.teleport(strip.at, true)
		if t.check(await until(24, func(): return not hits.is_empty()), "the pinched centre remains a physical jet"):
			t.check(is_equal_approx(float(c.told.scale_hit), Tuning.f("size.min_scale")), "contact from the smaller core")
			await Kit.steps(self, 8)
			t.check(hits.size() == 1 and float(c.told.drive) <= Tuning.f("combo.max_push"), "one capped gust")
	await Kit.close(self, m)
