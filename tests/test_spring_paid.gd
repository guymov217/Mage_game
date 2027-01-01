extends "res://tests/root_floor_kit.gd"
## A real drawn guard of the Steel Disc, and a real drawn and paid Earth Bolt of the opponent's against it. Only the size of his square
## changes. No test projectile, manual debit, chosen collision or artificial target lock.


func _exchange(id: String, small: bool) -> void:
	var m := await lab_match(BOOK[id], {"foe": "still"})
	await lane(m, 6.2, 5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _r: Dictionary) -> void:
		if h.school == "earth":
			hits.append([h.caster_id, who.slot]))
	var disc := id == "steel_disc"
	var c := await cast_pair(m, BOOK[id], "imbue" if disc else "bolt", f.torso.global_position if disc else foot_of(me).lerp(foot_of(f), 0.5))
	if windy_paid(c, id, "imbue" if disc else "bolt"):
		var told: Dictionary = c.told
		if t.check(await until(HZ, func() -> bool: return not (c.gates if disc else c.fields).is_empty()), id + " stands"):
			var cs: Caster = m.casters[1]
			await rival_casts(m, ["square"], "bolt", "", 0.11 if small else 0.23)
			var ev := cs.last_event
			var size := RecognitionResult.Size.SMALL if small else RecognitionResult.Size.MEDIUM
			if t.check(ev != null and ev.spec.subject == "earth" and ev.spec.payload == "" and ev.spec.form == "bolt" and ev.spec.size_class == size
					and ev.stroke != null and ev.mana_before - ev.mana_after > 0.0, "the opponent drew and paid one %s stone" % ("small" if small else "medium")):
				await until(HZ * 2, func() -> bool: return told.has("banked") or not hits.is_empty())
				await Kit.steps(self, HZ / 4)
				print("ORDAN_PAID_STONE ", id, " small ", small, " told ", told.keys(), " hits ", hits)
				if disc:
					t.check(told.has("banked") and not hits.any(func(h: Array) -> bool: return h[1] == me.slot), "the guard sends the paid stone back")
				else:
					t.check(not told.has("banked") and hits.has([f.slot, me.slot]), "a pad on the floor lets the paid stone by")
	await Kit.close(self, m)


func test_small_paid_stone_against_both_orders() -> void:
	await _exchange("steel_disc", true)
	await _exchange("springboard", true)


func test_medium_paid_stone_against_both_orders() -> void:
	await _exchange("steel_disc", false)
	await _exchange("springboard", false)
