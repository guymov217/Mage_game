extends "res://tests/pair_wave_kit.gd"
## Two paid runes on one leg. The second can leave a seam or a seal even
## though Clot already owns the control. Only a blow that reaches it counts.
const Cuff := preload("res://scripts/duel/pairs/clot_cuff.gd")
const ClothKit := preload("res://tests/cloth_kit.gd")


func _knock(m: DuelMatch, p: VoxelPart, impulse: float, id: int) -> HitEvent:
	var at := ClothKit.face(p, p.global_position - Vector3.RIGHT, p.half_ext.y * 0.52)
	var h := ClothKit.ev("blunt", "earth", at, Vector3.RIGHT * 12.0, impulse / 12.0)
	h.caster_id = 0
	h.normal = -Vector3.RIGHT
	h.spell_name = "bolt"
	m.court.hits.push(h, p.fighter as Fighter, p, h.momentum(), at, id, Vector3.RIGHT)
	await Kit.steps(self, 5)
	return h


func _layers(m: DuelMatch, id: String) -> void:
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)
	f.teleport(at + Vector3.FORWARD * 4.4, true)
	var first := await cast_pair(m, BOOK.clot, "rune", at)
	if not t.check(is_instance_valid(first) and not first.trap.is_empty() and first.ev.stroke != null
			and first.ev.blood_debt > 0.0 and first.ev.wound_bleed > 0.0, "paid Clot waits for a foot"):
		return
	var clot: Dictionary = first.told
	at = first.trap.at
	await Kit.steps(self, HZ)
	var caster: Caster = m.casters[0]
	await draw_until(m.court, caster, BOOK[id], "rune", func(hand: int) -> Stroke:
		return pair_stroke(m, BOOK[id], "rune", 0.23, hand))
	if not t.check(caster.charge != null, id + " charged before stepping into Clot"):
		return
	var ev: CastEvent = caster.charge.ev
	f.teleport(at, true)
	if not t.check(await until(HZ / 2, func(): return clot.has("locked")), "one knee wears the cuff"):
		return
	var p: VoxelPart = clot.locked
	await Kit.steps(self, 24)
	# Centre the second rune just outside this foot. Rivet takes the nearer calf.
	var across := (p.global_position - f.torso.global_position).slide(UP).normalized()
	if not t.check(caster.fire({"point": p.global_position.slide(UP) + across * 0.16}), "cast beside the braced foot"):
		return
	var pair: Node = pairs_of(m).last
	if not t.check(is_instance_valid(pair) and pair.ev == ev and ev.stroke != null and ev.mana_after < ev.mana_before
			and pair.spec.form == "rune", id + " spends its own mana"):
		return
	var told: Dictionary = pair.told
	var frost := id == "frostbite"
	var ready := "frozen" if frost else "sealed"
	if not t.check(await until(HZ * 2, func(): return told.has(ready)), id + " triggered"):
		return
	if frost:
		await Kit.steps(self, 22)
		var exposed := func(s): return s.part == p and s.valid() and not s.locked and s.t >= float(pair.cfg.show_s)
		if not t.check(is_instance_valid(pair) and pair.seams.any(exposed), "a seam on that shin without a second lock"):
			return
	elif not t.check(is_instance_valid(pair) and pair.seals.any(func(s): return s.part == p and s.flush and s.holds()),
			"a closed seal on that shin"):
		return
	if not t.check(p.has_meta(Cuff.MARK), "the brace still covers the wound"):
		return
	var landed := []
	m.court.hits.landed.connect(func(h: HitEvent, _who: Fighter, part: VoxelPart, res: Dictionary) -> void:
		if part == p and h.kind == "blunt" and h.school == "earth":
			landed.append(res.get("clot", false)))
	var impulse := float(pair.cfg.medium_J) if frost else 7.2
	var cells := p.alive_count
	var blocked := await _knock(m, p, impulse, 961)
	t.eq(landed, [true], "the first knock hit only the cuff")
	t.check(clot.has("knocked") and not p.has_meta(Cuff.MARK), "the brace came away")
	t.check(not SpellHits.severed_once(blocked) and not p.severed and p.alive_count == cells, "no secondary injury")
	if not t.check(not told.has("snapped") and not told.has("burst") and not told.has("splintered"),
			"the absorbed knock left the other spell intact"):
		return
	var through := await _knock(m, p, impulse, 962)
	t.eq(landed, [true, false], "a later blow reaches the exposed shin")
	if frost:
		t.check(told.has("snapped") and p.severed and SpellHits.severed_once(through), "a fresh blow snaps the seam")
	else:
		t.check(told.has("burst") and float(told.get("splintered", 0.0)) > 0.0, "a fresh blow bursts the seal")


func test_a_consumed_blow_cannot_snap_a_frostbite_seam() -> void:
	var m := await duel()
	await _layers(m, "frostbite")
	await Kit.close(self, m)


func test_a_consumed_blow_cannot_burst_a_rivet() -> void:
	var m := await duel()
	await _layers(m, "rivet")
	await Kit.close(self, m)
