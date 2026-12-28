extends "res://tests/kiln_kit.gd"
## The first contact must come from a real wizard's paid Earth Bolt.
## Record the paid reply before any secondary material probe.


func test_bronze_face_on_the_casting_wizard() -> void:
	await _wizard_vs_coat("bronze_face")


func test_bronze_rill_on_the_casting_wizard() -> void:
	await _wizard_vs_coat("bronze_rill")


func test_clay_on_the_casting_wizard() -> void:
	await _wizard_vs_coat("clay")


func test_daub_on_the_casting_wizard() -> void:
	await _wizard_vs_coat("daub")


func test_fossil_on_the_casting_wizard() -> void:
	await _wizard_vs_coat("fossil")


func test_petrify_on_the_casting_wizard() -> void:
	await _wizard_vs_coat("petrify")


func _wizard_vs_coat(id: String) -> void:
	var m := await lab_match(BOOK[id], {"foe": "still", "pairs_both_seats": true})
	await lane(m, 1.61, 5.0)
	var owner := m.wizard(0).f
	var enemy := m.wizard(1).f
	# Both bronze orders meet an identical visible pair of greaves.
	# Use bare forearms in the four kiln cases so no ordinary plate
	# or borrowed gauntlet can account for the change in contact.
	var alloy := id in ["bronze_face", "bronze_rill"]
	enemy.set_armor_pieces(["greaves"] if alloy else [])
	var witness := _watch_sweep(pairs_of(m), m.casters[0], enemy, id, "imbue")
	var c := await cast_pair(m, BOOK[id], "imbue", enemy.torso.global_position, 0.16)
	if t.check(not witness.is_empty() and _story_receipt(c, id, "imbue") and c.source == owner
			and c.lasting and c.coat > 0.0, id + " live paid coat"):
		if not _paid_sweep(witness, m.casters[0], c, id + " Imbue"):
			await Kit.close(self, m)
			return
		if id == "fossil" or id == "daub":
			var own: Dictionary = c.stains.get(owner.get_instance_id(), {})
			t.check(not own.is_empty() and own.self and own.p.fighter == owner
					and ((id == "daub" and own.p == owner.torso)
					or (id == "fossil" and own.p.part_name in ["forearmL", "forearmR"])),
					id + " protection starts on the caster's own matching part")
		elif id == "petrify":
			t.eq(owner.get_meta(&"stone_soles", 0), c.get_instance_id(), "traction belongs to the paid coat")
		await _attack_wearer(m, c, id, witness)
	await Kit.close(self, m)


func _attack_wearer(m: DuelMatch, c: Node, id: String, witness: Dictionary) -> void:
	var ci: CasterInput = m.inputs[1]
	var rival: Caster = m.casters[1]
	var wearer := m.wizard(0).f
	var enemy := m.wizard(1).f
	var previous := rival.events.size()
	var order := GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1])
	var notes: Dictionary = c.told
	var debits: Dictionary = c._given
	var cap: float = c.budget
	var impacts := []
	var returns := []
	var taps := []
	c.body_affected.connect(func(body: Fighter): taps.append(body.get_instance_id()))
	m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, part: VoxelPart, _res: Dictionary):
		if body == wearer and h.caster_id == enemy.slot and h.school == "earth" and h.momentum() > 0.0:
			impacts.append(Engine.get_physics_frames())
		if body == enemy and h.caster_id == wearer.slot and h.get_meta(&"pair", "") == order:
			returns.append({"p":part, "at":Engine.get_physics_frames(), "J":h.momentum()}))
	# Prepare exactly one rival input with its own recognizer and hand.
	rival.symbols = ["square"]
	var pen := Guide.GuidePen.new(12)
	pen.direction = Picker.flick("square")
	var how := {"symbols":["square"], "ending":"bolt", "noise":0.0, "size":0.16,
		"speed":1.2, "events":true, "hz":HZ, "screen":get_viewport().get_visible_rect().size}
	var st := practised(rival, ["square"], "bolt", how, pen)
	aim_at(m, wearer.torso.global_position, 1)
	ci.press(ci.wand_hand())
	var point := 1
	var ticks := 0
	while true:
		ticks += 1
		var elapsed := float(ticks) / HZ
		while point < st.size() and st.times[point] <= elapsed:
			ci.look(st.points[point] - st.points[point - 1])
			point += 1
		await frames(1)
		if elapsed >= maxf(st.released_at, st.times[-1]) and point == st.size():
			break
	ci.unpress(ci.wand_hand())
	await Kit.steps(self, 6)
	if not t.check(ci.charged() and is_instance_valid(c) and c.coat > 0.0
			and impacts.is_empty() and returns.is_empty() and taps.is_empty(), id + " quiet until attack"):
		return
	var ev: CastEvent = rival.charge.ev
	aim_at(m, wearer.torso.global_position, 1)
	ci.press(ci.wand_hand())
	await frames(2)
	ci.unpress(ci.wand_hand())
	var responded := await until(2 * HZ, func(): return not taps.is_empty())
	t.check(rival.events.size() == previous + 1 and rival.events.back() == ev
			and ev.stroke != null and ev.slot == enemy.slot and ev.mana_before > ev.mana_after
			and not ev.auto_fired and ev.spec.subject == "earth" and ev.spec.payload == ""
			and ev.spec.form == "bolt" and ev.spec.quality == RecognitionResult.Quality.CLEAN,
			id + " one charged Earth Bolt released by that opponent")
	var target := enemy.get_instance_id()
	var debit := float(debits.get(target, 0.0))
	t.check(not impacts.is_empty() and not returns.is_empty() and int(returns[0].at) > int(impacts[0])
			and float(returns[0].J) > 0.0 and witness.landed and witness.affected and witness.struck.has(target)
			and debit > 0.0 and debit <= cap + 0.001, id + " real landed attack before its own bounded reply")
	t.check(notes.has("shed") and notes.get("returned") == target and notes.get("paid_off") == enemy
			and taps == [target], id + " a single reply to the actual wizard")
	if not t.check(responded and is_instance_valid(c) and not returns.is_empty() and c.coat <= 0.0,
			id + " reply still owns a visible transferred material"):
		return
	var touched: VoxelPart = returns[0].p
	if not t.check(is_instance_valid(touched) and touched.fighter == enemy,
			id + " real struck part belongs to the returning hand"):
		return
	print("AL_HAND ", id, " target=", touched.part_name, " debit=", debit, " J=", returns[0].J,
			" frames_after_attack=", int(returns[0].at) - int(impacts[0]) if not impacts.is_empty() else -1)
	if id in ["bronze_face", "bronze_rill"]:
		await _bronze_reply(c, id, enemy, touched)
	else:
		await _kiln_reply(c, id, enemy, touched)
	await Kit.steps(self, HZ / 2)
	t.check(taps == [target], id + " no repeated payoff after the material settles")


func _bronze_reply(c: Node, id: String, enemy: Fighter, part: VoxelPart) -> void:
	var strip := id == "bronze_rill"
	var notes: Dictionary = c.told
	if not t.check(c.hot.size() == 1 and c.hot[0].p == part and not c.hot[0].cell.is_empty()
			and notes.get("weighted") == part and part in RuneTrap.shins_of(enemy), id + " one weighted greave"):
		return
	var q: Dictionary = c.hot[0]
	var plate: Dictionary = q.cell.ad
	var intact := int(plate.alive)
	var amount := float(q.kg)
	var loaded := part.mass
	var other: VoxelPart
	for shin: VoxelPart in RuneTrap.shins_of(enemy):
		if shin != part:
			other = shin
	if not t.check(is_instance_valid(other) and not other.get_meta(&"armor", []).is_empty()
			and int(plate.get("forge_owner", 0)) == c.get_instance_id() and intact > 1 and amount > 0.0,
			id + " contact wore but did not remove the whole plate"):
		return
	var spare: Dictionary = other.get_meta(&"armor")[0]
	var kept := int(spare.alive)
	if not t.check(await until(HZ, func(): return q.began), id + " material changes only after the warning"):
		return
	t.check(notes.has("seam") and (Fire.is_burning(enemy) or ClothLayer.burning(enemy)),
			id + " real fire reached the casting wizard")
	t.check(int(plate.alive) == (0 if strip else intact) and notes.has("melted") == strip
			and int(spare.alive) == kept and not spare.has("forge_owner"), id + " only the selected greave changes")
	if strip:
		t.check(int(notes.get("melted", {}).get("cells", 0)) == intact
				and not plate.has("forge_owner") and is_zero_approx(float(q.kg)),
				"the flowing metal has shed exactly the surviving piece")
	else:
		t.check(plate.has("forge_owner") and is_equal_approx(float(q.kg), amount),
				"the localized hot spot keeps its load until removed")
		c.unmake(q.at, 0.10)
	t.check(not plate.has("forge_owner") and is_equal_approx(part.mass, maxf(0.05, loaded - amount)),
			id + " borrowed mass removed exactly once")


func _kiln_reply(c: Node, id: String, enemy: Fighter, part: VoxelPart) -> void:
	var wet := id in ["clay", "daub"]
	var whole := id in ["daub", "petrify"]
	var target := enemy.get_instance_id()
	var notes: Dictionary = c.told
	var s: Dictionary = c.stains.get(target, {})
	if not t.check(not s.is_empty() and not s.self and s.p == part and s.a.is_empty()
			and part.part_name in ["forearmL","forearmR"] and part.has_meta(&"kiln_skin") and part.get_meta(&"kiln_skin") == c
			and float(s.mass) > 0.0 and c.accepted_hits.has(target), id + " enemy forearm owns this deposit"):
		return
	t.check(notes.has("soaked") == wet and (not wet or notes.soaked == part),
			id + " wet transfer and stone remain distinct")
	if id == "daub":
		t.check(notes.has("coat_dent"), "the same incoming Bolt struck wet cloth")
	await Kit.steps(self, 9)
	if not t.check(is_instance_valid(c) and c.stains.has(target) and is_instance_valid(part)
			and not part.missing and not part.severed, id + " deposit outlived the single impact"):
		return
	var at := part.to_global(s.lp)
	# This probe only checks the subsequent material. Neither the paid
	# outgoing event nor the earlier incoming Bolt can be replaced by it.
	var response := kiln_blow(part, at, "edge", 0.22)
	t.check(not s.dents.is_empty() and notes.has("glanced") == (not wet)
			and bool(response.get("blocked", false)) == (not wet) and not part.stone,
			id + " clay dents and a stone skin turns the edge")
	var mass := part.mass
	var cells := part.alive_count
	var load_r := float(c.cfg.load_r)
	var near_edge := load_r * (1.0 + Tuning.f("combo.payload_share")) * 0.5
	# Same spatial probe on a bare forearm in both orders. A whole
	# deposit reaches the rim. A local patch needs a closer reversal.
	c.unmake(at + UP * (near_edge + 0.02), 0.02)
	t.check(c.stains.has(target) == (not whole), id + " off-centre reversal respects physical reach")
	if not whole:
		c.unmake(at, 0.02)
	t.check(not c.stains.has(target) and not part.has_meta(&"kiln_skin") and notes.has("restored")
			and is_equal_approx(part.mass, maxf(0.01, mass - float(s.mass))) and part.alive_count == cells,
			id + " one load released without repairing a wound")
