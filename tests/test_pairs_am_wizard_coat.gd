extends "res://tests/lime_kit.gd"
## One match per direction, two real draws, two receipts. The material and
## the spent reply must refer to the very same HitEvent and original caster.


func test_winnow_answers_the_wizard_who_fired() -> void:
	await _wizard_vs_coat("winnow")


func test_plumage_answers_the_wizard_who_fired() -> void:
	await _wizard_vs_coat("plumage")


func test_sight_glass_answers_the_wizard_who_fired() -> void:
	await _wizard_vs_coat("sight_glass")


func test_glass_run_answers_the_wizard_who_fired() -> void:
	await _wizard_vs_coat("glass_run")


func test_birdlime_answers_the_wizard_who_fired() -> void:
	await _wizard_vs_coat("birdlime")


func test_resin_crust_answers_the_wizard_who_fired() -> void:
	await _wizard_vs_coat("resin_crust")


func _wizard_vs_coat(id: String) -> void:
	var m := await lab_match(BOOK[id], {"foe": "still", "pairs_both_seats": true})
	await lane(m, 1.61, 5.0)
	var owner := m.wizard(0).f
	var enemy := m.wizard(1).f
	# A manica is real armour on the wand arm. Compare the same outfit in
	# both wind orders. Leave both hands bare for glass and sticky resin.
	enemy.set_armor_pieces(["manica"] if id in ["winnow", "plumage"] else [])
	var witness := _watch_sweep(pairs_of(m), m.casters[0], enemy, id, "imbue")
	var c := await cast_pair(m, BOOK[id], "imbue", enemy.torso.global_position, 0.16)
	if t.check(not witness.is_empty() and _story_receipt(c, id, "imbue") and c.source == owner
			and c.lasting and c.coat > 0.0 and c.ev == m.casters[0].events.back(), id + " live paid coat"):
		if not _paid_sweep(witness, m.casters[0], c, id + " Imbue"):
			await Kit.close(self, m)
			return
		var hand: VoxelPart = c.casting_arm()
		match id:
			"plumage":
				var hem: Dictionary = c.mantles.get(owner.get_instance_id(), {})
				t.check(hem.get("f") == owner and not hem.get("glide", true)
						and owner.has_meta(&"ord_feather_hem") and owner.get_meta(&"ord_feather_hem") == c, "own mantle, no free Nova glide")
			"sight_glass", "glass_run":
				var guard := id == "sight_glass"
				t.check(is_instance_valid(hand) and hand.has_meta(&"ord_glass_plate") == guard
						and c.shells.size() == int(guard) and (not guard or (c.shells[0].guard
						and c.shells[0].p == hand and c.shells[0].f == owner)), id + " only the needle order shields the drawing arm")
			"birdlime", "resin_crust":
				var held := m.wizard(0).held_wand()
				var side := m.wizard(0).wand_side()
				t.check(is_instance_valid(held) and c.clasp.get("weapon") == held and c.clasp.get("side") == side
						and owner.fixed_hand[side] and c.clasp.get("id") == c.get_instance_id(), id + " real equipped hand sealed")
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
	var receipts := []
	var tag := c.get_instance_id()
	var owner_key := &"gluing_cast" if id in ["birdlime", "resin_crust"] else &"transmute_owner"
	var calls := (m.casters[0] as Caster).events.size()
	var side := m.wizard(0).wand_side()
	# The paid mark exists only until the delayed dress() step. Keep its
	# reference while the actor still owns it, before checking the lease.
	c.home.said.connect(func(who: Node, what: String):
		if what != "returned" or who.get_instance_id() != tag:
			return
		for q: Dictionary in who.stamps:
			if q.get("paid", false) and q.get("f") == enemy:
				receipts.append(q))
	c.body_affected.connect(func(body: Fighter): taps.append(body.get_instance_id()))
	m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, part: VoxelPart, _res: Dictionary):
		if body == wearer and h.caster_id == enemy.slot and h.school == "earth" and h.momentum() > 0.0:
			impacts.append(Engine.get_physics_frames())
		if body == enemy and h.caster_id == wearer.slot and h.get_meta(&"pair", "") == order:
			returns.append({"hit":h, "p":part, "at":Engine.get_physics_frames(), "J":h.momentum()}))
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
	t.check(not impacts.is_empty() and returns.size() == 1 and int(returns[0].at) > int(impacts[0])
			and float(returns[0].J) > 0.0 and witness.landed and witness.affected and witness.struck.has(target)
			and debit > 0.0 and debit <= cap + 0.001, id + " real landed attack before its own bounded reply")
	t.check(notes.has("shed") and notes.get("returned") == target and notes.get("paid_off") == enemy
			and taps == [target], id + " a single reply to the actual wizard")
	if not t.check(responded and is_instance_valid(c) and not returns.is_empty() and c.coat <= 0.0,
			id + " the responding coat is spent"):
		return
	var touched: VoxelPart = returns[0].p
	if not t.check(is_instance_valid(touched) and touched.fighter == enemy,
			id + " real struck part belongs to the returning hand"):
		return
	var trigger: HitEvent = returns[0].hit
	if not t.check(receipts.size() == 1 and receipts[0].ticket == trigger and receipts[0].ready
			and receipts[0].p == touched and trigger.get_meta(owner_key, 0) == tag
			and notes.get("pressure") == target and notes.get("contact") == touched
			and trigger.school == c.spec.subject and is_equal_approx(trigger.momentum(), debit),
			id + " only the accepted hit from this coat bought the pressure"):
		return
	print("AM_HAND ", id, " target=", touched.part_name, " debit=", debit, " J=", returns[0].J,
			" frames_after_attack=", int(returns[0].at) - int(impacts[0]) if not impacts.is_empty() else -1)
	var stamp: Dictionary = receipts[0]
	match id:
		"winnow":
			await _plucked_cell(c, stamp)
		"plumage":
			t.check(not c.mantles.has(target) and not enemy.has_meta(&"ord_feather_hem")
					and c.mantles.has(wearer.get_instance_id()) and not notes.has("marked_plate")
					and trigger.kind == "blunt", "the pressure goes back but the sail stays with its owner")
			var hem: Vector3 = c._hem(wearer)
			c.unmake(hem, 0.14)
			t.check(notes.get("undone") == wearer.get_instance_id() and not wearer.has_meta(&"ord_feather_hem"),
					"reversal strips the actual wearer's mantle")
		"sight_glass", "glass_run":
			t.check(trigger.kind == "stab" and trigger.heat < 0.0 and trigger.get_meta(&"bone_safe", false)
					and touched.part_name in ["forearmL", "forearmR"] and c.shells.is_empty()
					and is_instance_valid(c.casting_arm()) and not c.casting_arm().has_meta(&"ord_glass_plate"),
					id + " one cold point to the casting arm after the guard is spent")
			t.check(c.fields.is_empty() == (id == "glass_run") and not notes.has("slick")
					and not notes.has("paving"), id + " an answer cannot plant a second floor attack")
		"birdlime", "resin_crust":
			t.check(c.clasp.is_empty() and not wearer.fixed_hand[side], id + " impact releases the actual wand hand")
			await _reply_resin(c, id, stamp)
	# Counters above happen after both paid strokes. A later effect must
	# not create a new response, hit the wearer, or bill either hand again.
	await Kit.steps(self, 28)
	t.check(receipts.size() == 1 and taps == [target] and returns.size() == 1
			and is_equal_approx(float(debits.get(target, 0.0)), debit)
			and (m.casters[0] as Caster).events.size() == calls and rival.events.size() == previous + 1,
			id + " no duplicate return, top-up or extra release")


func _plucked_cell(c: Node, q: Dictionary) -> void:
	var notes: Dictionary = c.told
	if not t.check(await until(HZ / 3, func(): return notes.has("marked_plate"))
			and is_instance_valid(c) and c.patches.size() == 1 and not q.cell.is_empty()
			and is_same(q.cell, c.patches[0].plate) and q.cell.p == q.p and notes.marked_plate == q.p,
			"one surviving cell of the paid sender's manica carries the warning"):
		return
	var ad: Dictionary = q.cell.ad
	var which := int(q.cell.ci)
	var before := int(ad.alive)
	if not t.check(ad.id == "manica" and ad.on[which] and before > 1
			and ad.get("forge_owner", 0) == c.get_instance_id() and not notes.has("plucked"),
			"ordinary armour wear already settled before the tear"):
		return
	t.check(await until(HZ / 2, func(): return notes.has("plucked")) and notes.plucked == q.p
			and int(ad.alive) == before - 1 and not ad.on[which] and not ad.has("forge_owner"),
			"wind took that cell exactly once after the visible delay")


func _reply_resin(c: Node, id: String, q: Dictionary) -> void:
	var notes: Dictionary = c.told
	var f: Fighter = q.f
	var target := f.get_instance_id()
	if not t.check(await until(HZ / 3, func(): return notes.has("glued")) and is_instance_valid(c)
			and c.valid_bond(q) and is_same(c.bonds.get(target, {}), q) and not q.floor
			and c.age < q.until and f.slow_timer > 0.0 and f.slow_factor < 1.0,
			id + " the same wizard and part carry the short movement penalty"):
		return
	var mass := float(q.p.mass)
	var load_kg := float(q.load)
	var at: Vector3 = c.centre(q)
	if id == "birdlime":
		t.check(q.stock.size() == 1 and is_same(q.stock[0], q.item) and load_kg > 0.0
				and not notes.has("primed"), "the returning hand already supplied one physical object")
		c.water(at, 0.12)
		t.check(notes.get("washed") == target, "water releases the original local adhesion")
	else:
		t.check(notes.get("primed") == q.p and q.stock.is_empty() and is_zero_approx(load_kg),
				"the receiver begins bare before its first possible feed")
		c.arcane(at, 0.12)
		t.check(notes.has("deflected") and is_inf(q.next) and c.valid_bond(q),
				"Arcane stops attraction without dissolving the glued spot")
		c.blade(at, at + UP * 0.08, 0.06)
		t.check(notes.get("cut") == target, "a cut clears the remaining adhesive")
	t.check(not c.bonds.has(target) and not f.has_meta(&"resin_burden")
			and is_equal_approx(float(q.p.mass), maxf(0.035, mass - load_kg)), id + " exact added mass removed")
	await Kit.steps(self, 9)
	t.check(f.slow_timer <= 0.0, id + " grip has no remaining movement penalty")
