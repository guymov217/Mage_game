extends "res://tests/pair_blood_body_kit.gd"
const Guests := preload("res://scripts/duel/open_creatures.gd")
const Hunt := preload("res://scripts/duel/pairs/scent_hunt.gd")
const BATCH := ["blood_scent"]


func test_blood_scent_eight_forms_on_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK.blood_scent), Eight, "water+blood in order")
	await forms_on_a_man(BATCH)


func test_blood_scent_eight_forms_on_a_moving_toad() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("blood_scent")


func test_blood_scent_rival_ward_and_turn() -> void:
	await from_the_other_seat(BATCH)
	await ward_and_turn("blood_scent", "ice")


func test_blood_scent_sees_the_wound() -> void:
	await sensed_plan("blood_scent", "beam")


func test_blood_scent_charges_one_arm_and_tracks_the_actual_grip() -> void:
	await pay_and_grab("blood_scent")


func test_blood_scent_does_not_spend_a_return_on_a_bystander() -> void:
	await visit_robe("blood_scent", false)
	await visit_robe("blood_scent", true)


func test_clean_water_does_not_create_a_wound_for_the_hunters() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.blood_scent, "bolt", f.torso.global_position)
	if receipt(c, "blood_scent"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("soaked")), "the water hit"):
			var p: VoxelPart = marks.soaked
			t.check(p.bleed == 0.0 and p.artery == 0.0 and not marks.has("scent") and not Hunt.marked(f), "a clean fighter remains unmarked")
			t.check(marks.has("water_pool") and c.wet_at(marks.water_pool) and not marks.has("red_pool"), "water on the actual ground without blood")
	await Kit.close(self, m)


func test_only_the_nearest_open_wound_is_held_and_capped() -> void:
	for amount: float in [0.8, 2.5]:
		var m := await duel()
		await lane(m, 5.9, 5.0)
		var f := m.wizard(1).f
		var a := f.torso
		var b: VoxelPart = f.by_name.shinR
		var c := await cast_pair(m, BOOK.blood_scent, "bolt", a.global_position)
		if receipt(c, "blood_scent"):
			a.bleed = amount
			b.bleed = 1.31
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return marks.has("scent")), "a real cut took the scent"):
				var before := a.bleed
				var other := b.bleed
				var expected := minf(4.0, 3.0 * before)
				t.check(marks.scent == a and is_equal_approx(sample_flow(a), expected) and not b.has_meta(&"scented_cut"), "one nearest cut, triple flow with a hard cap")
				await Kit.steps(self, HZ / 3)
				t.check(is_equal_approx(before, a.bleed) and b.bleed < other and marks.has("red_pool"), "only this cut stops clotting")
				var hot := amount > 1.0
				pairs_of(m).touch("fire" if hot else "life", "", a.global_position)
				t.check(marks.has("sealed" if hot else "mended") and not Hunt.marked(f) and not a.has_meta(&"scented_cut"), "sealing or healing ends pursuit")
				t.check(is_zero_approx(a.bleed) and b.bleed > 0.0, "the other wound survives unchanged")
		await Kit.close(self, m)


func test_a_real_neutral_toad_prefers_the_wet_foe_until_dry() -> void:
	# Only ordinary offline duels accept the pair. Bring the normal
	# visitor and its acquisition logic to the same two-wizard court.
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var owner := m.wizard(0).f
	var c := await cast_pair(m, BOOK.blood_scent, "bolt", f.torso.global_position)
	if receipt(c, "blood_scent"):
		f.torso.bleed = 1.04
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("scent")), "scent reached the far rival"):
			var guests := Guests.new()
			m.court.add_child(guests)
			guests._setup_common(m)
			while m.protected_until.size() < m.score.size():
				m.protected_until.append(0.0)
			var a := guests._spawn(1, "alchemy_toad", foot_of(owner) + Vector3(1.74, 0.7, 0.0), 0.0, false)
			t.eq(guests.nearest(a.pos()), 0, "closer source as baseline")
			t.check(Hunt.marked(f, owner) and not Hunt.marked(f, f), "a different owner's summon keeps its own target")
			guests._drive(a, 1.0 / HZ)
			t.eq(a.memory.target_slot, 1, "the wild hunter chose the scented wizard")
			m.protected_until[1] = m.clock + 1.0
			t.eq(guests._target_slot(a, 0.0), 0, "the scent cannot overrule spawn protection")
			m.protected_until[1] = 0.0
			if t.check(is_instance_valid(Matter.current), "actual body wetness"):
				Matter.current.add_part(marks.scent, "wet", -1.0)
				t.eq(guests._target_slot(a, 0.0), 0, "drying the wound restores the nearer target")
				await Kit.steps(self, 3)
				t.check(not f.has_meta(Hunt.DYE) and not marks.scent.has_meta(&"scented_cut"), "both tags release")
			guests._retire(a)
	await Kit.close(self, m)


func test_scent_beam_loses_a_replaced_wound() -> void:
	var m := await duel()
	await lane(m, 5.7, 5.0)
	var f := m.wizard(1).f
	var p: VoxelPart = f.by_name.shinL
	p.bleed = 3.8
	var c := await cast_pair(m, BOOK.blood_scent, "beam", f.torso.global_position)
	if receipt(c, "blood_scent", "beam"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ / 2, func(): return marks.has("washed")), "the jet held one real wound"):
			p.open_wound(Vector3.ZERO, UP, false)
			t.check(not Hunt.marked(f), "a new injury owns the limb")
			pairs_of(m).touch("life", "", p.global_position)
			await Kit.steps(self, 4)
			t.check(p.bleed > 0.0 and not p.has_meta(&"scented_cut"), "no old tag can heal the replacement")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_the_paid_bone_carrier_chooses_the_farther_wet_foe() -> void:
	var m := await lab_match(BOOK.bone_carrier, {"foe": "still"})
	await lane(m, 7.5, 5.0)
	var f := m.wizard(1).f
	# Keep the Raise gate from the lab and allow both drawings.
	m.casters[0].symbols = wide()
	var c := await cast_pair(m, BOOK.blood_scent, "bolt", f.torso.global_position)
	if receipt(c, "blood_scent"):
		f.torso.bleed = 1.36
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("scent")), "a live prior scent"):
			var foot := foot_of(f) - Vector3.RIGHT * 3.73
			var piece := m.court.solid.spawn({"cls": "bone", "school": "necromancy", "mat": "bone_chunk",
				"heat": 0.0, "size_m": 0.18, "mass_kg": 0.6, "pos": foot + Vector3.BACK * 0.53 + UP * 0.12, "vel": Vector3.ZERO})
			piece.state = SolidPieces.REST
			piece.rest_t = -10.0
			var hunter := await cast_pair(m, BOOK.bone_carrier, "raise", foot)
			if t.check(is_instance_valid(hunter) and hunter.home.room.spent(hunter.ev) and hunter.ev.stroke != null
					and hunter.spec.subject == "necromancy" and hunter.spec.payload == "blades" and hunter.spec.form == "raise"
					and piece.state == SolidPieces.GONE and is_instance_valid(hunter.walker), "paid skeleton from one real bone"):
				var guests := Guests.new()
				guests.name = "OpenCreatures"
				m.court.add_child(guests)
				guests._setup_common(m)
				var a := guests._spawn(1, "alchemy_toad", foot + Vector3(0.0, 0.65, 1.57), 0.0, false)
				if t.check(await until(HZ, func(): return is_instance_valid(hunter) and is_instance_valid(hunter.target)), "a moving skeleton acquired a target"):
					var origin: Vector3 = hunter.walker.global_position + UP
					t.check(hunter.eligible(a) and origin.distance_to(a.pos()) < origin.distance_to(f.torso.global_position), "the other real target is nearer")
					t.check(Hunt.marked(f, m.wizard(0).f) and hunter.target == f, "the caster's own skeleton preferred the marked target")
				guests._retire(a)
	await Kit.close(self, m)


func _ticket(symbols: Array, form: String, bad := false) -> SpellSpec:
	var context := CastContext.new()
	context.mana = Tuning.f("mana.max")
	context.focus = Tuning.f("focus.max")
	var stroke := RecognitionResult.new()
	stroke.ending = form
	stroke.size_class = RecognitionResult.Size.MEDIUM
	stroke.speed_class = RecognitionResult.Speed.MEDIUM
	stroke.duration_s = 0.6
	stroke.quality = RecognitionResult.Quality.BACKFIRE if bad else RecognitionResult.Quality.CLEAN
	stroke.accuracy = 0.0 if bad else 0.8
	for symbol: String in symbols:
		var g := RecognitionResult.Glyph.new()
		g.symbol = symbol
		g.school = GlyphBank.school_of(symbol)
		g.confidence = stroke.accuracy
		context.mastered.append(g.school)
		stroke.glyphs.append(g)
	return Grammar.compose(stroke, context)


func test_the_health_price_is_confined_to_two_intended_mantles() -> void:
	for first: String in ["wave", "square"]:
		var mantle := _ticket([first, "drop"], "imbue")
		t.check(mantle.form == "imbue" and mantle.blood_debt > 0.0 and is_zero_approx(mantle.mana_cost), "two-symbol mantle")
		var failed := _ticket([first, "drop"], "imbue", true)
		t.check(failed.backfire and failed.blood_debt == 0.0 and failed.mana_cost > 0.0, "backfire has no conversion")
		for old: SpellSpec in [_ticket([first, "drop"], "bolt"), _ticket([first, "drop", "triangle"], "imbue"), _ticket([first, "heart"], "imbue")]:
			t.check(old.mana_cost > 0.0 and old.blood_debt == 0.0 and not Grammar.extras(old).paid_in_blood, "the ordinary route remains mana")
		var older := _ticket(["drop", first], "bolt")
		t.check(older.blood_debt > 0.0 and is_zero_approx(older.mana_cost), "Blood still pays normally")
		t.check(mantle.blood_debt > 0.0 and mantle.mana_cost == 0.0, "later tickets cannot rewrite an earlier one")
