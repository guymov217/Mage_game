extends "res://tests/pair_contact_kit.gd"
const BATCH := ["ball_chain"]


func test_living_stone_every_form() -> void:
	t.eq(Pairs.forms_of(BOOK.ball_chain), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "Earth leads Life")
	await forms_on_a_man(BATCH)


func test_living_stone_on_a_moving_creature() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("ball_chain")


func test_living_stone_from_the_rival_and_against_a_ward() -> void:
	await from_the_other_seat(BATCH)
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.ball_chain)
	if _paid(c, "bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("bound") and not marks.has("paid_off"), "stone stopped before the vine is born")
		t.check(not m.wizard(0).f.has_meta(&"ball_chain_owner"), "no hidden dash block")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func _paid(c: Node, form: String) -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after
		and c.spec.form == form and c.spec.subject == "earth" and c.spec.payload == "life", "paid living weight " + form)


func test_actual_mass_resists_a_shove_then_the_cut_restores_dash() -> void:
	var m := await duel()
	await lane(m, 6.3, 5.0)
	var f := m.wizard(1).f
	var dash := DuelDodge.of_fighter(f)
	t.check(dash.can_dash(), "the ankle starts free")
	var c := await cast_pair(m, BOOK.ball_chain, "bolt", f.torso.global_position)
	if _paid(c, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("bound")), "a stone was fastened"):
			var bond: Dictionary = c.chains[0]
			var p: SolidPieces.Piece = bond.weights[0].p
			var start := p.pos
			var charges := dash.charges
			t.check(p in m.court.solid.pieces and is_equal_approx(p.mass_kg, Tuning.f("combo.ball_chain.mass_kg")), "a real weight in this yard")
			t.check(bond.f == f and not dash.dodge(Vector3.RIGHT) and dash.charges == charges, "cannot spend a dash through the tether")
			t.check(not RuneTrap.claim_control(f, 0.1), "shared control immunity")
			for part: VoxelPart in f.parts:
				if is_instance_valid(part) and not part.severed and not part.freeze:
					part.apply_central_impulse(Vector3.RIGHT * part.mass * 3.7)
			if t.check(await until(HZ, func(): return marks.has("groove")), "link tensions and rock actually rolls"):
				t.check(marks.has("taut") and p.pos.distance_to(start) > 0.13, "an impulse reached the mass")
				var joint: Vector3 = p.pos.lerp(bond.leg.global_position, 0.5)
				pairs_of(m).touch("blades", "cut", joint, 6.0, joint + UP * 0.25)
				t.check(marks.has("cut") and not f.has_meta(&"ball_chain_owner") and not p.has_meta(&"ball_chain"), "cut releases both ends")
				t.check(await until(HZ, func(): return dash.can_dash()), "dash is available after the cut")
	await Kit.close(self, m)


func test_three_short_weights_share_a_single_control_and_one_budget() -> void:
	var m := await duel()
	await lane(m, 2.3, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.ball_chain, "burst", f.torso.global_position)
	if _paid(c, "burst") and t.check(c.chains.size() == 1, "three lines, one control"):
		var q: Dictionary = c.chains[0]
		var kg := 0.0
		for w: Dictionary in q.weights:
			kg += w.p.mass_kg
		t.check(q.weights.size() == 3 and is_equal_approx(kg, Tuning.f("combo.ball_chain.mass_kg")), "no mass multiplication")
		t.check(c.left_for(f) >= 0.0 and c.struck.size() == 1, "one blunt hit")
		pairs_of(m).touch("fire", "burn", q.weights[0].p.pos)
		t.check(c.chains.is_empty() and c.told.has("burned") and not f.has_meta(&"ball_chain_owner"), "fire releases the bundle")
	await Kit.close(self, m)


func test_weight_can_be_blown_off_course() -> void:
	var m := await duel()
	await lane(m, 8.0, 5.0)
	var c := await cast_pair(m, BOOK.ball_chain, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c, "bolt") and t.check(not c.thrown.is_empty(), "swept stone"):
		var p: SolidPieces.Piece = c.thrown[0]
		var v := p.vel
		pairs_of(m).touch("air", "gust", p.pos)
		t.check(c.told.has("diverted") and v.angle_to(p.vel) > 0.2 and is_equal_approx(v.length(), p.vel.length()), "gust changes heading without adding energy")
	await Kit.close(self, m)


func test_moss_sutures_one_small_wound_without_erasing_an_artery() -> void:
	var m := await lab_match(BOOK.ball_chain, {"foe": "still"})
	await lane(m, 5.4, 5.0)
	var f := m.wizard(0).f
	var a: VoxelPart = f.by_name.forearmL
	var b: VoxelPart = f.by_name.shinL
	a.bleed = 0.72
	b.bleed = 0.37
	b.artery = 0.12
	var c := await cast_pair(m, BOOK.ball_chain, "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if _paid(c, "imbue"):
		t.check(c.told.get("mended") == a and a.bleed <= 0.001 and b.artery > 0.0, "only the ordinary cut closed")
		t.check(c.coat > 0.0 and c.struck.is_empty(), "no free attack on release")
	await Kit.close(self, m)


func test_moss_responds_only_to_the_local_creature_that_hit_it() -> void:
	await story_contact("ball_chain")
	await story_contact("ball_chain", true)
	await story_contact("ball_chain", false, "shed", true)


func contact_effect(_id: String, marks: Dictionary, _cast: Node) -> void:
	t.check(marks.get("husk") == marks.paid_off, "the same attacker takes the blunt reply")


## Compare the same aimed release with a real lateral dash on the same
## open lane. The stone must get there before it can lock a dodge.
func test_dash_before_the_weight_lands() -> void:
	for evade in [false, true]:
		var m := await duel()
		await lane(m, 6.3, 5.0)
		var f := m.wizard(1).f
		var dash := DuelDodge.of_fighter(f)
		var c := await cast_pair(m, BOOK.ball_chain, "bolt", f.torso.global_position)
		if _paid(c, "bolt") and t.check(not c.thrown.is_empty(), "a live travelling weight"):
			var marks: Dictionary = c.told
			var ledger: Dictionary = c._given
			var start := f.torso.global_position
			var stone: SolidPieces.Piece = c.thrown[0]
			t.check(stone.in_flight() and not marks.has("bound") and dash.can_dash(), "no lock before contact")
			if evade:
				t.check(dash.dodge(Vector3.BACK), "a sideways dash can start while the stone travels")
			await Kit.steps(self, HZ)
			if evade:
				t.check(absf(f.torso.global_position.z - start.z) > 0.55, "the target actually left the line")
				t.check(not marks.has("bound") and not f.has_meta(&"ball_chain_owner"), "the weight cannot track a dodge")
				t.check(not ledger.has(f.get_instance_id()), "no phantom hit after a clean escape")
			else:
				t.check(marks.get("bound") == f and ledger.has(f.get_instance_id()), "the same shot catches the stationary opponent")
		await Kit.close(self, m)
