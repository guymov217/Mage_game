extends "res://tests/pair_contact_kit.gd"
const BATCH := ["root_wedge"]


func test_stone_seed_every_form() -> void:
	t.eq(Pairs.forms_of(BOOK.root_wedge), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "Life leads Earth")
	await forms_on_a_man(BATCH)


func test_stone_seed_on_a_moving_creature() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("root_wedge")


func _paid(c: Node, form: String) -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after
		and c.spec.form == form and c.spec.subject == "life" and c.spec.payload == "earth", "paid delayed wedge " + form)


func test_seed_from_the_rival_and_against_a_ward() -> void:
	await from_the_other_seat(BATCH)
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.root_wedge)
	if _paid(c, "bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ * 2)
		t.check(marks.has("ward") and not marks.has("seeded") and not marks.has("gripped") and not marks.has("paid_off"), "no seed through the Ward")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_one_direct_column_comes_down_after_the_warning_unless_burned() -> void:
	for burn: bool in [true, false]:
		var m := await lab_match(BOOK.root_wedge, {"foe": "still"})
		await lane(m, 6.0, 5.0)
		var post: Breakable
		for b: Breakable in m.court.columns:
			if b.global_position.x > 0.0 and b.global_position.z > 0.0:
				post = b
		if not t.check(is_instance_valid(post), "an actual courtyard pillar"):
			await Kit.close(self, m)
			continue
		var breaches := []
		pairs_of(m).said.connect(func(_c: Node, what: String):
			if what == "breach":
				breaches.append(what))
		var c := await cast_pair(m, BOOK.root_wedge, "raise", post.global_position + UP * 1.04)
		if _paid(c, "raise") and t.check(c.told.get("wedged") == post, "the live crosshair selected that column"):
			var marks: Dictionary = c.told
			var bud: Dictionary = c.pods[0]
			var delay := Tuning.f("combo.life_earth.pry_s")
			await Kit.steps(self, floori(0.48 * HZ * delay))
			t.check(is_instance_valid(post) and not post.broken and breaches.is_empty(), "there is time to counter")
			if burn:
				pairs_of(m).touch("fire", "burn", bud.at)
			await Kit.steps(self, ceili(HZ * delay))
			if burn:
				t.check(marks.has("scorched") and breaches.is_empty() and is_instance_valid(post) and not post.broken, "fire wins before the pry")
			else:
				t.check(breaches.size() == 1 and (not is_instance_valid(post) or post.broken), "one delayed physical collapse")
		await Kit.close(self, m)


func test_move_away_or_get_grabbed_once() -> void:
	for escape: bool in [true, false]:
		var m := await duel()
		await lane(m, 6.8, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.root_wedge, "bolt", f.torso.global_position)
		if _paid(c, "bolt"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return marks.has("seeded")), "a real hit leaves a seed"):
				var bed: Vector3 = c.pods[0].foot
				t.check(not marks.has("gripped") and marks.get("husk") == f, "initial strike is not a hold")
				t.check(c.hazard(bed).is_finite(), "a bot can see the opening seed")
				var spent: float = c.left_for(f)
				if escape:
					f.teleport(bed + Vector3.LEFT * 2.63, true)
					await Kit.steps(self, HZ * 2)
					t.check(not marks.has("gripped"), "the seed cannot follow a departing victim")
				else:
					if t.check(await until(2 * HZ, func(): return marks.has("gripped")), "staying by the debris lets it take one ankle"):
						t.check(marks.gripped == f and not RuneTrap.claim_control(f, 0.1), "ordinary immunity claimed once")
						t.check(is_equal_approx(spent, c.left_for(f)), "the grip cannot charge a second hit")
						var g: Node = c.catches[0]
						pairs_of(m).touch("fire", "burn", g.anchor)
						t.check(g.done and g.why == "burned", "burn the closed grip to be free")
		await Kit.close(self, m)


func test_gust_moves_the_actual_husk_and_the_seed_follows_its_impact() -> void:
	var m := await duel()
	await lane(m, 8.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.root_wedge, "bolt", f.torso.global_position)
	if _paid(c, "bolt") and t.check(not c.thrown.is_empty(), "in flight"):
		var marks: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		var v := p.vel
		pairs_of(m).touch("air", "gust", p.pos)
		t.check(marks.has("diverted") and p.vel.angle_to(v) > 0.2, "deflectable seed")
		await Kit.steps(self, HZ)
		t.check(not marks.has("paid_off") and not marks.has("gripped"), "no rider from the original crosshair")
	await Kit.close(self, m)


func test_bark_responds_only_to_its_local_attacker() -> void:
	await story_contact("root_wedge")
	await story_contact("root_wedge", true)
	await story_contact("root_wedge", false, "shed", true)


func contact_effect(_id: String, marks: Dictionary, _cast: Node) -> void:
	t.check(marks.get("husk") == marks.paid_off and marks.has("seeded"), "the attacker's real impact leaves the waiting bed")
