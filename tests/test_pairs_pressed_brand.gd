extends "res://tests/force_heat_kit.gd"
const BATCH := ["pressed_brand"]


func test_pressed_brand_all_forms() -> void:
	t.eq(Pairs.forms_of(BOOK.pressed_brand), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "arcane+fire")
	await forms_on_a_man(BATCH)


func test_pressed_brand_moving_beast() -> void:
	await forms_on_a_beast(BATCH)
	await blood_beast("pressed_brand")


func test_pressed_brand_rival_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await boil_ward("pressed_brand")


func test_pressed_brand_counter() -> void:
	await stop_dart("pressed_brand", "space", "swallowed")


func test_pressed_brand_palm_contacts() -> void:
	await coat_contact("pressed_brand", "branded")


func test_pressed_brand_bot() -> void:
	await casting_reason("arcane+fire")


func test_pressed_brand_freehand() -> void:
	await noisy_bolts(BATCH)


func test_brand_real_impact_changes_skin_once_and_never_ignites() -> void:
	for wet: bool in [false, true]:
		var m := await duel()
		await lane(m, 6.0, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.pressed_brand, "bolt", f.torso.global_position)
		if boil_paid(c, "pressed_brand", "bolt"):
			var marks: Dictionary = c.told
			if wet:
				Matter.current.wet_part(f.torso, 1.0)
			if t.check(await until(HZ, func(): return marks.has("branded")) and is_instance_valid(c), "instant contact"):
				var p: VoxelPart = marks.branded
				var k := clampf(float(c.spec.power) * Tuning.f("combo.payload_share"), 0.0, 1.12) * (0.5 if wet else 1.0)
				t.check(is_equal_approx(float(marks.heat), k) and marks.has("puff") == wet, "wet target halves the thermal share exactly")
				t.check(is_equal_approx(float(marks.depth), k * Tuning.f("combo.arcane_fire.depth_cm") * 0.01), "contact depth, no fire clock")
				if not wet:
					t.check(int(marks.get("crater", 0)) > 0 and int(marks.crater) <= int(c.cfg.print_n), "a real capped skin crater")
				t.check(not ClothLayer.on_fire(f) and p.spots.is_empty() and c.plates.is_empty(), "no spot, plate or cloth front")
				var art := []
				c.paint(art)
				t.check(art.size() > 29, "the force flattened into a dark stamp")
				await Kit.steps(self, 12)
				var before := p.hp
				var cells := p.alive_count
				await Kit.steps(self, HZ / 2)
				t.check(is_equal_approx(before, p.hp) and cells == p.alive_count and not ClothLayer.on_fire(f), "without a plate there is no second tick")
		await Kit.close(self, m)


func test_brand_rune_heats_a_real_greave_until_the_wearer_sheds_it() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	var at := foot_of(f)
	f.teleport(at - Vector3.BACK * 4.4, true)
	var c := await cast_pair(m, BOOK.pressed_brand, "rune", at)
	if boil_paid(c, "pressed_brand", "rune"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(not marks.has("shield") and not marks.has("branded"), "unspent before a foot crosses")
		f.teleport(at, true)
		if t.check(await until(HZ, func(): return marks.has("shield")) and is_instance_valid(c) and c.plates.size() == 1, "a real bronze greave intercepted the heat"):
			var q: Dictionary = c.plates[0]
			var p: VoxelPart = q.p
			var old := p.hp
			await Kit.steps(self, 19)
			t.check(float(q.total) > 0.0 and p.hp < old and not marks.has("crater") and not ClothLayer.on_fire(f), "the metal conducts while it still touches the skin")
			var dodge := DuelDodge.of_fighter(f)
			if t.check(dodge != null and await until(HZ, func(): return dodge.can_dash()), "the hot plate never pins the wearer"):
				t.check(dodge.dodge(Vector3.BACK), "shake free")
				t.check(await until(11, func(): return marks.has("shed_hot")) and q.ad.on[q.ci] == 0, "the exact plate leaves the leg")
				var total := float(q.total)
				await Kit.steps(self, HZ / 3)
				t.check(is_equal_approx(float(q.total), total), "no remote heat after shedding")
	await Kit.close(self, m)


func test_brand_held_beam_never_buys_a_second_stamp_at_the_same_point() -> void:
	var m := await duel()
	await lane(m, 5.8, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.pressed_brand, "beam", f.torso.global_position)
	if boil_paid(c, "pressed_brand", "beam"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("branded")), "the first line reached skin or cloth"):
			await Kit.steps(self, HZ / 2)
			var budget: Dictionary = c.limits[f.get_instance_id()]
			t.check(int(budget.n) >= 0 and float(budget.left) >= 0.0 and budget.seen.size() <= 3, "single shared pressure allowance")
			for i in budget.seen.size():
				var a: Dictionary = budget.seen[i]
				for j in i:
					var b: Dictionary = budget.seen[j]
					t.check(a.p != b.p or (a.lp as Vector3).distance_to(b.lp) > float(c.cfg.print_m), "only a moved stroke can add a new brand")
			t.check(not ClothLayer.on_fire(f) and c._given[f.get_instance_id()] <= c.budget, "no fire or repeated body impulse")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_pressed_brand_only_replies_to_the_biting_creature() -> void:
	await boil_director_contact("pressed_brand")


func test_wet_beast_reduces_the_actual_brand_budget() -> void:
	for damp: bool in [false, true]:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var cells: int = a.visual.cell_count()
		var c := await cast_at(d, a, BOOK.pressed_brand)
		if boil_paid(c, "pressed_brand", "bolt") and t.check(_story_receipt(c, "pressed_brand", "bolt"), "one paid projectile"):
			var events: Dictionary = c.told
			if damp:
				for limb: VoxelPart in a.parts:
					if is_instance_valid(limb) and not limb.severed and not limb.missing:
						Matter.current.wet_part(limb, 1.0)
			if t.check(await until(2 * HZ, func(): return events.has("branded")) and is_instance_valid(c), "the brand reached a living creature"):
				var fraction := 1.0 - 0.5 * Tuning.f("combo.payload_share") if damp else 1.0
				var spend := float(c.budget) - float(c.left_for(a))
				t.check(a.visual.cell_count() < cells and a.last_spell_id == c.trial_id, "the director carved this impact")
				t.check(events.has("puff") == damp and is_equal_approx(spend, float(c.budget) * float(c.cfg.hit_k) * fraction), "steam removes half the hot contribution from the real strike")
		await shut(d)
