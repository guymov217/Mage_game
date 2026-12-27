extends "res://tests/boil_kit.gd"
const BATCH := ["blood_bank"]


func test_blood_bank_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.blood_bank), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "telekinesis+blood")
	await forms_on_a_man(BATCH)


func test_blood_bank_moving_target() -> void:
	await forms_on_a_beast(BATCH)
	await blood_beast("blood_bank")


func test_blood_bank_other_seat_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await boil_ward("blood_bank")


func test_blood_bank_bot_tactics() -> void:
	await boil_choice("telekinesis+blood")


func test_blood_bank_first_pass() -> void:
	await noisy_bolts(BATCH)


func test_bank_a_clean_target_on_clean_floor_cannot_fill_the_wand() -> void:
	var m := await duel()
	await lane(m, 6.4, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.blood_bank, "bolt", f.torso.global_position)
	if boil_paid(c, "blood_bank", "bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("paid_off") and not marks.has("draws") and not marks.has("pool") and not marks.has("filled"), "the initial hit itself cannot be harvested")
	await Kit.close(self, m)


func _draw_two(m: DuelMatch) -> Node:
	await lane(m, 6.7, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.blood_bank, "bolt", f.torso.global_position)
	if not boil_paid(c, "blood_bank", "bolt"):
		return null
	# Stage the wounds in flight. Nothing is credited for opening them.
	var shin: VoxelPart = f.by_name.shinL
	var before := f.blood
	f.torso.artery = 1.4
	shin.artery = 0.92
	var marks: Dictionary = c.told
	if not t.check(await until(HZ, func(): return marks.has("filled")) and is_instance_valid(c), "actual loss reaches the wand"):
		return null
	t.eq(marks.get("draws", 0), 2, "one hand draws across both cuts")
	await Kit.steps(self, 20)
	t.check(marks.get("drawn_from") == f and c.stored > 0.0 and c.stored <= before - f.blood + 0.001,
		"a real debit precedes every deposit and identifies the rival")
	var cubes := []
	c.paint(cubes)
	t.check(cubes.size() > 100, "threads and full turning bead drawn at measured positions")
	return c


func test_bank_life_ends_the_draw_arcane_spills_the_reserve() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	var c := await _draw_two(m)
	if c != null:
		pairs_of(m).touch("life", "bolt", f.torso.global_position)
		pairs_of(m).touch("life", "bolt", f.by_name.shinL.global_position)
		t.check(c.links.is_empty() and c.told.has("stitched") and f.torso.artery == 0.0 and f.by_name.shinL.artery == 0.0, "Life reaches only real cuts")
		var old := float(c.stored)
		await Kit.steps(self, 20)
		t.check(is_equal_approx(c.stored, old), "no refill on a closed cut")
		pairs_of(m).touch("arcane", "bolt", c.centre())
		t.check(c.stored == 0.0 and c.closed and not c.can_spend(m.wizard(0).f), "a dropped ball cannot pay")
	await Kit.close(self, m)


func test_bank_partial_payment_is_exact_and_applies_once() -> void:
	var m := await duel()
	var c := await _draw_two(m)
	var f := m.wizard(1).f
	if c != null:
		await Kit.steps(self, 2 * HZ)
		var left := float(c.stored)
		var marks: Dictionary = c.told
		var pool: ManaPool = m.casters[0].pool
		var before := pool.blood_debt_total
		var wet := await cast_pair(m, BOOK.scald, "bolt", f.torso.global_position)
		if t.check(is_instance_valid(wet) and wet.ev.stroke != null and wet.spec.subject == "blood" and wet.spec.payload == "fire" and wet.spec.form == "bolt", "paid Scald after the collection"):
			var paid: float = wet.ev.get_meta(&"paid_from_bowl", 0.0)
			var due: float = wet.spec.blood_debt - paid
			t.check(is_equal_approx(left, paid) and due > 0.0 and is_equal_approx(float(marks.get("paid", -1)), paid), "one finite reserve was exhausted")
			t.check(is_equal_approx(wet.ev.wound_bleed, due * Tuning.f("blood.debt_bleed_per_mana")) and is_equal_approx(pool.blood_debt_total - before, due), "only the remainder reaches the arm and stats")
			await Kit.steps(self, HZ)
			var again := await cast_pair(m, BOOK.scald, "bolt", f.torso.global_position)
			if boil_paid(again, "scald", "bolt"):
				t.check(not again.ev.has_meta(&"paid_from_bowl"), "a second spell pays the ordinary price")
	await Kit.close(self, m)


func test_bank_nova_collects_a_measured_pool_and_can_fully_pay_a_blood_dart() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var me := m.wizard(0).f
	var foe := m.wizard(1).f
	var home := pairs_of(m)
	if t.check(await until(HZ, func(): return home.has_node("PairedBlood")), "the book enables physical spills"):
		var ledger := home.get_node("PairedBlood")
		me.torso.artery = 12.0
		await Kit.steps(self, 3 * HZ)
		me.torso.artery = 0.0
		await Kit.steps(self, HZ / 3)
		var on_floor := 0.0
		for q: Dictionary in ledger.pool_marks:
			on_floor += float(q.v)
		t.check(on_floor > 0.0 and on_floor <= 100.0 - me.blood + 0.01, "only actually lost blood falls")
		var c := await cast_pair(m, BOOK.blood_bank, "nova", foe.torso.global_position)
		if boil_paid(c, "blood_bank", "nova") and t.check(c.told.has("pool"), "Nova draws off the floor without hitting an opponent"):
			var left := float(c.stored)
			var on_stone := 0.0
			for q: Dictionary in ledger.pool_marks:
				on_stone += float(q.v)
			t.check(is_equal_approx(left, Tuning.f("combo.tk_blood.store_max")) and is_equal_approx(left + on_stone, on_floor), "cap and conservation on the floor")
			var old := me.blood
			var wet := await cast_pair(m, BOOK.scald, "bolt", foe.torso.global_position, 0.13)
			if t.check(is_instance_valid(wet) and wet.ev.stroke != null and wet.spec.subject == "blood" and wet.spec.payload == "fire", "the ordinary Blood cast still launches"):
				var marks: Dictionary = wet.told
				t.check(is_equal_approx(float(wet.ev.get_meta(&"paid_from_bowl", 0.0)), wet.spec.blood_debt) and wet.ev.wound_bleed == 0.0 and wet.ev.open_cut == 0.0, "the entire quote came from the reservoir")
				t.check(await until(HZ, func(): return marks.has("scalded")) and not marks.has("starved"), "fully paid blood is not an empty dart")
				t.check(is_equal_approx(me.blood, old), "no hidden fresh cut")
	await Kit.close(self, m)


func test_bank_a_live_projectile_breaks_the_reserve_but_continues() -> void:
	var m := await duel()
	var c := await _draw_two(m)
	if c != null:
		var marks: Dictionary = c.told
		var p := stone_at(m, c.centre())
		t.check(p != null and await until(HZ, func(): return marks.has("burst_ball")), "a physical stone breaks the floating target")
		t.check(not marks.has("paid") and p != null and not p.ward_hit, "never converted to a free Ward")
	await Kit.close(self, m)


func test_bank_imbue_draws_then_splashes_a_nearby_attacker() -> void:
	var m := await lab_match(BOOK.blood_bank, {"foe":"still"})
	await lane(m, 5.0, 5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	me.torso.artery = 2.0
	await Kit.steps(self, HZ)
	me.torso.artery = 0.0
	var c := await cast_pair(m, BOOK.blood_bank, "imbue", f.torso.global_position, 0.16)
	if boil_paid(c, "blood_bank", "imbue"):
		t.check(c.stored > 0.0 and c.told.has("pool"), "a real pool circles the caster")
		f.teleport(foot_of(me) + Vector3.RIGHT * 1.46, true)
		await Kit.steps(self, 9)
		boil_blow(m)
		t.check(await until(28, func(): return c.told.has("red_mark")), "a physical close blow triggers the mantle")
		t.check(c.stored == 0.0 and c.told.red_mark == f and c.told.has("shed"), "only the attacker is splashed and the reservoir is spent")
	await Kit.close(self, m)


func test_bank_second_aimed_hand_cast_hurls_the_spare_blood() -> void:
	var m := await duel()
	var c := await _draw_two(m)
	if c != null:
		var marks: Dictionary = c.told
		var f := m.wizard(1).f
		await Kit.steps(self, HZ)
		var shot := await cast_pair(m, BOOK.shadow_stake, "bolt", f.torso.global_position)
		if boil_paid(shot, "shadow_stake", "bolt"):
			t.check(marks.has("hurled") and not marks.has("paid"), "an aimed hand sends the spare dye on a real second cast")
			t.check(await until(HZ, func(): return marks.has("red_mark")) and marks.get("red_mark") == f, "the separate wet projectile met the rival")
	await Kit.close(self, m)


func test_bank_altar_does_not_pay_the_enemy_but_does_pay_a_close_ally() -> void:
	var m := await lab_match(BOOK.blood_bank, {"foe":"still", "pairs_both_seats":true})
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	f.torso.artery = 1.6
	await Kit.steps(self, HZ)
	var c := await cast_pair(m, BOOK.blood_bank, "raise", foot_of(f) - Vector3.RIGHT * 0.87)
	if boil_paid(c, "blood_bank", "raise"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ * 2, func(): return marks.has("filled")) and is_instance_valid(c), "the bowl collects a real spill"):
			f.torso.artery = 0.0
			f.teleport((c.bowl as Vector3).slide(UP) + Vector3.RIGHT * 0.38, true)
			await Kit.steps(self, 12)
			t.check(not c.can_spend(f), "a hostile hand cannot empty the altar")
			f.set_meta(&"duel_side", 0)
			f.set_meta(&"duel_players", 4)
			t.check(c.can_spend(f), "an ally in reach can use this bowl")
			var wet := await rival_casts(m, BOOK.scald, "bolt")
			t.check(is_instance_valid(wet) and wet.ev.slot == 1 and wet.spec.subject == "blood" and wet.spec.payload == "fire" and wet.ev.has_meta(&"paid_from_bowl") and marks.has("paid"), "the other pen actually spent the shared vessel")
	await Kit.close(self, m)


func test_bank_unused_ball_expires_without_a_price_or_refill() -> void:
	var m := await duel()
	var c := await _draw_two(m)
	if c != null:
		var marks: Dictionary = c.told
		var deadline := float(c.expires)
		await Kit.steps(self, HZ)
		t.check(is_equal_approx(deadline, c.expires), "more drops cannot refresh its lifetime")
		t.check(await until(ceili(Tuning.f("combo.tk_blood.store_s") * HZ), func(): return marks.has("expired")) and not marks.has("paid"), "the unspent ball fell away")
	await Kit.close(self, m)


func test_replaced_wounds_do_not_fund_the_previous_hand() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	var c := await _draw_two(m)
	if c != null and t.check(c.links.size() == 2, "both old cuts are held"):
		var reserve := float(c.stored)
		var cut: VoxelPart = f.by_name.shinL
		for p: VoxelPart in [f.torso, cut]:
			t.check(preload("res://scripts/duel/pairs/life_suture.gd").close(p), "the old cut closes")
			p.open_wound(Vector3.ZERO, UP, true, 1.35)
		pairs_of(m).touch("life", "bolt", cut.global_position)
		t.check(cut.artery > 0.0, "the stale draw cannot close an unrelated fresh injury")
		var before := f.blood
		await Kit.steps(self, 10)
		t.check(c.links.is_empty() and not cut.has_meta(&"blood_finger"), "old threads detached")
		t.check(f.blood < before and is_equal_approx(float(c.stored), reserve), "fresh blood drains without feeding the old reserve")
	await Kit.close(self, m)


func test_bank_close_coat_checks_the_creature_before_a_return() -> void:
	await boil_director_contact("blood_bank")
