extends "res://tests/boil_kit.gd"
const BATCH := ["wring"]


func test_wring_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.wring), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "blood+telekinesis")
	await forms_on_a_man(BATCH)


func test_wring_moving_target() -> void:
	await forms_on_a_beast(BATCH)
	await blood_beast("wring")


func test_wring_other_seat_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await boil_ward("wring")


func test_wring_bot_tactics() -> void:
	await boil_choice("blood+telekinesis")


func test_wring_first_pass() -> void:
	await noisy_bolts(BATCH)


func _open_target(m: DuelMatch, aid: bool) -> Node:
	await lane(m, 6.1, 5.0)
	var f := m.wizard(1).f
	if aid:
		f.set_meta(&"duel_side", 0)
		f.set_meta(&"duel_players", 4)
	var c := await cast_pair(m, BOOK.wring, "bolt", f.torso.global_position)
	if not boil_paid(c, "wring", "bolt"):
		return null
	# One old artery on each target. The ally's other wound must
	# remain open and the enemy's hand must follow the actual impact.
	if aid:
		f.torso.artery = 0.5
		f.by_name.shinL.artery = 2.1
	else:
		for part: VoxelPart in f.parts:
			if not part.severed and not part.missing:
				part.artery = 0.51
	var marks: Dictionary = c.told
	if not t.check(await until(HZ, func(): return marks.has("tourniquet" if aid else "wrung")) and is_instance_valid(c), "the paid hand found a real open cut"):
		return null
	t.eq(c.holds.size(), 1, "only one wound per body")
	return c


func test_wring_the_paid_dart_squeezes_one_wound_and_arcane_releases_it() -> void:
	var m := await duel()
	var c := await _open_target(m, false)
	if c != null:
		var f := m.wizard(1).f
		var q: Dictionary = c.holds.values()[0]
		var p: VoxelPart = q.p
		var first := float(q.spurt)
		var start := f.blood
		t.check(c.told.pierced == p and c.told.wrung == p and p.has_meta(&"blood_finger"), "the dart and hand agree on the bleeding site")
		t.check(not RuneTrap.claim_control(f, 0.12), "one shared control clock")
		await Kit.steps(self, 13)
		t.check(float(q.spurt) < first and f.blood < start and f.slow_timer > 0.0 and f.slow_factor > 0.5 and f.slow_factor < 1.0, "the grip drains a pulse and hinders walking without a pin")
		var cubes := []
		c.paint(cubes)
		t.check(cubes.size() > 90, "both curled fingers follow this wound")
		var at := p.to_global(q.local)
		pairs_of(m).touch("arcane", "bolt", at + Vector3.BACK * 5.0)
		t.check(c.holds.size() == 1, "distant arcane contact misses")
		pairs_of(m).touch("arcane", "bolt", at)
		t.check(c.holds.is_empty() and c.told.has("dispelled") and not p.has_meta(&"blood_finger") and f.slow_timer <= 0.0, "the real contact gives back movement immediately")
		t.check(not RuneTrap.claim_control(f, 0.12), "no chained hold after an early counter")
	await Kit.close(self, m)


func test_wring_a_second_strike_at_the_fingers_ends_the_squeeze() -> void:
	var m := await duel()
	var c := await _open_target(m, false)
	if c != null:
		var q: Dictionary = c.holds.values()[0]
		var p: VoxelPart = q.p
		var at := p.to_global(q.local)
		pairs_of(m).touch("earth", "bolt", at + Vector3.LEFT * 1.0)
		t.check(p.has_meta(&"blood_finger"), "a hit somewhere else does not spend the grip")
		pairs_of(m).touch("earth", "bolt", at)
		t.check(not p.has_meta(&"blood_finger") and c.told.has("swatted"), "a hit on that exact grip releases it")
	await Kit.close(self, m)


func test_wring_tourniquet_stops_only_the_worst_ally_flow_and_healing_is_permanent() -> void:
	for heal: bool in [false, true]:
		var m := await duel()
		var c := await _open_target(m, true)
		if c != null:
			var f := m.wizard(1).f
			var p: VoxelPart = f.by_name.shinL
			t.check(c.struck.is_empty() and c.told.tourniquet == p and p.artery > f.torso.artery, "surgical help without an allied hit")
			# Both old wounds clot in flight until the fingers actually
			# close. Compare with the measured remainder, not the initial cut.
			var held := p.artery
			var before := f.blood
			var other := f.torso.artery
			await Kit.steps(self, 32)
			var expected := f.blood_lost((other + f.torso.artery) * 0.5, 32.0 / HZ)
			t.check(f.blood < before and absf(before - f.blood - expected) < 0.024 and p.artery == held and held > 0.0
					and f.torso.artery < other, "only the other artery drains")
			t.check(f.slow_timer == 0.0 and RuneTrap.claim_control(f, 0.1), "help uses no movement control")
			if heal:
				preload("res://scripts/duel/pairs/life_suture.gd").close(p)
			pairs_of(m).touch("arcane", "bolt", p.global_position)
			t.check(not p.has_meta(&"blood_finger"), "the bandage opens")
			before = f.blood
			await Kit.steps(self, 32)
			var after := f.blood_lost(f.torso.artery + p.artery, 32.0 / HZ)
			t.check(absf(before - f.blood - after) < 0.027 and (p.artery == 0.0) == heal, "the original leak returns only when still open")
		await Kit.close(self, m)


func test_wring_life_on_its_own_price_disarms_a_paid_dart() -> void:
	var m := await duel()
	await lane(m, 8.2, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.wring, "bolt", f.torso.global_position)
	if boil_paid(c, "wring", "bolt") and t.check(not c.thrown.is_empty(), "a real dart"):
		var p: SolidPieces.Piece = c.thrown[0]
		var marks: Dictionary = c.told
		pairs_of(m).touch("life", "bolt", f.torso.global_position)
		t.check(p.in_flight() and c.ev.open_cut > 0.0, "the opposite arm is untouched")
		pairs_of(m).touch("life", "bolt", c.casting_arm().global_position)
		t.check(c.ev.open_cut == 0.0 and marks.has("sealed") and not p.in_flight(), "true closure starves the Blood body")
		await Kit.steps(self, HZ)
		t.check(not marks.has("pierced") and not marks.has("paid_off") and not marks.has("wrung"), "no phantom grip after the release")
	await Kit.close(self, m)


func test_wring_imbue_clamps_a_worse_cut_without_refunding_the_cast() -> void:
	var m := await lab_match(BOOK.wring, {"foe":"still"})
	await lane(m, 5.0, 5.0)
	var me := m.wizard(0).f
	var p: VoxelPart = me.by_name.shinL
	p.artery = 2.63
	var c := await cast_pair(m, BOOK.wring, "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if boil_paid(c, "wring", "imbue"):
		t.check(c.told.get("tourniquet") == p and c.casting_arm().bleed > 0.0, "the shin gets the hand, the casting cut remains")
		boil_blow(m)
		await Kit.steps(self, 8)
		t.check(c.told.has("shed") and c.struck.is_empty() and c.holds.size() == 1, "the coat answers without biting the attacker or stacking")
		var marks: Dictionary = c.told
		t.check(await until(3 * HZ, func(): return not p.has_meta(&"blood_finger")) and p.artery > 0.0 and marks.has("opened"), "the unhealed artery is free when the coat expires")
	await Kit.close(self, m)


func test_a_fresh_cut_inherits_neither_pressure_nor_a_bandage() -> void:
	for help: bool in [false, true]:
		var m := await duel()
		var c := await _open_target(m, help)
		if c != null and t.check(c.holds.size() == 1, "one actual wound held"):
			var q: Dictionary = c.holds.values()[0]
			var p: VoxelPart = q.p
			t.check(preload("res://scripts/duel/pairs/life_suture.gd").close(p), "old cut closed")
			p.open_wound(Vector3.ZERO, UP, true, 1.7)
			t.check(is_zero_approx(c.vein_flow(p, p.bleed, p.artery, 1.0 / HZ)), "replacement has no modifier in the current tick")
			var events: Dictionary = c.told
			await Kit.steps(self, 3)
			t.check(events.has("opened") and p.artery > 0.0 and not p.has_meta(&"blood_finger"), "the new artery is free")
		await Kit.close(self, m)


func test_a_paid_tourniquet_takes_a_creature_hit_without_squeezing_the_toad() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var me := d.wizard.f
	var shin: VoxelPart = me.by_name.shinL
	shin.artery = 2.63
	var c := await coat_in_room(d, a, BOOK.wring)
	if boil_paid(c, "wring", "imbue"):
		var marks: Dictionary = c.told
		t.check(marks.get("tourniquet") == shin and c.coat > 0.0, "the real coat is holding one shin")
		me.untouchable = false
		d.strike(a, "earth", 0.4)
		d.yard.hits.drain()
		await Kit.steps(self, 3)
		t.check(marks.has("shed") and c.struck.is_empty() and not marks.has("paid_off"), "no counterhit on a defensive hold")
		t.check(c.holds.size() <= 1 and c.casting_arm().bleed > 0.0, "no duplicate bandage and no refund")
	await shut(d)
