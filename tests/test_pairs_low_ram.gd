extends "res://tests/gilt_kit.gd"
const ID := "low_ram"
const ORDER := "metal+air"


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
	await gilt_bot(ORDER)


func test_a_dirty_side_is_scraped_by_floor_travel_and_cannot_be_scraped_forever() -> void:
	var m := await duel()
	await lane(m, 5.4, 5.0)
	var f := m.wizard(1).f
	var active := actual_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		var totals: Dictionary = c._given
		var id := f.get_instance_id()
		var cap: float = c.budget
		var max_hits := int(c.cfg.scrape_n)
		if t.check(await until(HZ, func(): return marks.has("skid")), "one grounded shove"):
			t.check(marks.has("lodged") and marks.low.y <= sin(deg_to_rad(Tuning.f("combo.skid.max_angle_deg"))) + 0.0001, "steel impact points low")
			t.check(await until(HZ, func(): return marks.has("track")), "actual floor displacement")
			await Kit.steps(self, HZ)
			var scrapes := active.filter(func(q): return q.h.get_meta(&"ram_scrape", "") == "scrape")
			t.check(not scrapes.is_empty() and scrapes.size() <= max_hits, "bounded damage on a real contact side")
			t.check(scrapes.all(func(q): return not q.h.can_sever and q.h.has_meta(&"bone_safe")), "no scrape sever")
			t.check(not f.has_meta(&"ram_skidding") and float(totals[id]) <= cap + 0.001, "physical lease over and shared price intact")
			t.check(marks.has("weight_N") and not pairs_of(m).scar.marks.is_empty(), "iron mass and a ground scar")
	await Kit.close(self, m)


func test_earth_stops_the_skid_lightning_ejects_the_iron() -> void:
	var m := await duel()
	await lane(m, 5.5, 5.0)
	var f := m.wizard(1).f
	var pool: Dictionary = pairs_of(m).water_floor.lay(foot_of(f), 1.53, 8.0)
	t.check(not pool.is_empty(), "wet ground")
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("lodged")), "lodged"):
			t.check(marks.has("slick") and marks.slick > c.cfg.travel_s, "slick floor carries momentum longer")
			pairs_of(m).touch("earth", "bolt", f.torso.global_position)
			t.check(marks.has("anchored") and c.slides.is_empty() and c.slugs.size() == 1, "earth only ends motion")
			pairs_of(m).touch("lightning", "charge", c.slugs[0].link.at())
			t.check(marks.has("unseated") and c.slugs.is_empty() and marks.has("fallen_iron"), "lightning ejects the metal into the court")
			await Kit.steps(self, HZ)
			t.check(not marks.has("scrape"), "a grounded body is not raked by a timer")
	await Kit.close(self, m)


func test_charge_can_be_deflected_before_it_arrives() -> void:
	var m := await duel()
	await lane(m, 7.0, 5.0)
	var c := await cast_pair(m, BOOK[ID], "bolt", m.wizard(1).f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(not c.thrown.is_empty(), "real steel slug"):
		var p: SolidPieces.Piece = c.thrown[0]
		var d := p.vel.normalized()
		var marks: Dictionary = c.told
		pairs_of(m).touch("lightning", "charge", p.pos)
		t.check(marks.has("deflected") and p.vel.normalized().dot(d) < 0.72, "lightning changes the live velocity")
		await Kit.steps(self, HZ)
		t.check(not marks.has("skid"), "no free impact on the old line")
	await Kit.close(self, m)


func test_added_wall_stops_the_skid() -> void:
	var m := await duel()
	await lane(m, 5.2, 5.0)
	var f := m.wizard(1).f
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.26, 2.7, 2.8)
	Breakable.make(m.court, "ac_low_wall", "stone", foot_of(f) + Vector3.RIGHT * 0.52, 0.0, shape, UP * 1.35, [], {}, false)
	await Kit.steps(self, 4)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ, func(): return marks.has("wall_stop")), "obstacle ends the slide")
		t.check(not f.has_meta(&"ram_skidding") and not marks.has("scrape"), "no mileage through the wall")
	await Kit.close(self, m)


func test_lab_bolt_uses_one_registered_impact_instead_of_two_routes() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 5.4, 5.0)
	var c := await cast_pair(m, BOOK[ID], "bolt", m.wizard(1).f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		t.check(c.ev.has_meta(&"unique_pair") and not c.ev.has_meta(&"wind_machine"), "registered paid cast owns the order")
		t.check(await until(HZ, func(): return marks.has("lodged")), "one low ram, no extra machine")
	await Kit.close(self, m)
