extends "res://tests/pair_wave_kit.gd"
## Draw the two glyphs, then give the feeder a real old wound to find.
## Unwounded targets in the shared sweeps still take the slap of the seed.
const BATCH := ["leech"]


func test_all_eight_leech_forms_on_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK.leech), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "all forms of Leech")
	await forms_on_a_man(BATCH)


func test_leech_forms_on_the_moving_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_also_casts_leech() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node) -> bool:
	if not t.check(c != null and c.spec.subject == "life" and c.spec.payload == "blood" and c.ev.stroke != null, "heart then drop, paid through the live pen"):
		return false
	var ex := Grammar.extras(c.spec)
	return t.check(not ex.get("paid_in_blood", false) and c.ev.mana_before > c.ev.mana_after and c.spec.mana_cost > 0.0 and c.ev.blood_debt == 0.0, "Life leads, so ordinary mana paid for this drawing")


func test_a_fresh_body_takes_the_seed_but_never_pays_a_pulse() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	me.blood = 80.0
	var c := await cast_pair(m, BOOK.leech, "bolt", f.torso.global_position)
	if _paid(c):
		var told: Dictionary = c.told
		await Kit.steps(self, 2 * HZ)
		t.check(told.has("dry") and told.has("paid_off"), "the seed struck normally")
		t.check(not told.has("latched") and not told.has("drank") and me.blood <= 80.0, "no health from a cut the seed just opened")
	await Kit.close(self, m)


func _feed(m: DuelMatch) -> Node:
	await lane(m, 6.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.leech, "bolt", f.torso.global_position)
	if not _paid(c):
		return null
	# The cuts predate the impact. Fill neither body through combat code.
	f.torso.bleed = 2.7
	me.blood = 82.0
	me.torso.bleed = 0.8
	var told: Dictionary = c.told
	if not t.check(await until(2 * HZ, func(): return told.has("latched")), "the old wound accepted the cord"):
		return null
	if not t.check(await until(HZ, func(): return told.has("drank")), "a pulse travelled after the jaws reached the wound"):
		return null
	return c


func test_drink_closes_a_real_cut_and_never_returns_more_than_it_took() -> void:
	var m := await duel()
	var c := await _feed(m)
	if is_instance_valid(c):
		var f := m.wizard(1).f
		t.check(c.told.latched == f.torso and c.vines.size() == 1, "the vine grips the bleeding joint")
		t.check(c.told.has("paid_off") and c._given.get(f.get_instance_id(), 0.0) <= c.budget, "one hit budget")
		t.check(not RuneTrap.claim_control(f, 0.1), "the knot shares the control clock")
		t.check(c.returned > 0.0 and c.closed > 0.0 and m.wizard(0).f.torso.bleed < 0.72, "actual blood and clotting reached the caster")
		var v: Node = c.vines[0]
		var cubes := []
		v.skin.call(v, cubes)
		t.check(cubes.size() > 60 and v.beats > 0, "a living cord and the returning sap")
		var limit := float(c.cfg.cap_blood)
		var ratio := float(c.cfg.drain_ratio)
		var told: Dictionary = c.told
		await Kit.steps(self, 3 * HZ)
		t.check(float(told.drank) > 0.0 and float(told.drank) <= limit + 0.0001, "aggregate extra loss is capped")
		t.check(float(told.returned) <= float(told.drank) * ratio + 0.0001, "only a fraction of measured loss can come back")
		t.check(not is_instance_valid(v) or not v.alive(), "time or the cap releases the limb")
	await Kit.close(self, m)


func test_a_blade_fire_and_life_each_end_the_flow() -> void:
	for school: String in ["blades", "fire", "life"]:
		var m := await duel()
		var c := await _feed(m)
		if is_instance_valid(c):
			var v: Node = c.vines[0]
			var at: Vector3 = v.limb.global_position if school == "life" else v.pos[12]
			var loss := float(c.drunk)
			var outcome: String = {"blades": "cut", "fire": "burnt", "life": "mended"}[school]
			var told: Dictionary = c.told
			pairs_of(m).touch(school, "cut" if school == "blades" else "", at, 0.0, at + UP * 0.34)
			t.check(told.has(outcome) and not v.alive() and v.knot.done, "%s parted the real feeder and released the limb" % school)
			t.check((v.limb.bleed + v.limb.artery <= 0.0) == (school == "life"), "only Life also seals the wound")
			await Kit.steps(self, HZ)
			t.check(is_equal_approx(float(told.drank), loss), "no residual drinking after %s" % school)
		await Kit.close(self, m)


func test_friendly_seed_stops_a_cut_and_does_not_strike() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	f.set_meta(&"duel_side", 0)
	f.set_meta(&"duel_players", 4)
	f.torso.bleed = 2.0
	var whole := _voxels(f)
	var c := await cast_pair(m, BOOK.leech, "bolt", f.torso.global_position)
	if _paid(c):
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.get("sealed") == f.torso and f.torso.bleed == 0.0, "Life seals the ally's cut")
		t.check(not told.has("drank") and not told.has("paid_off") and _voxels(f) == whole, "no drain, no shove, no injury")
	await Kit.close(self, m)


func test_ward_stops_the_feeder_even_on_an_open_wound() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	m.wizard(0).f.torso.bleed = 2.0
	var c := await rival_casts(m, BOOK.leech)
	if _paid(c):
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.has("ward") and not told.has("latched") and not told.has("paid_off"), "the pane protects the existing cut")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_a_close_blow_gets_one_answer_after_the_incoming_queue_has_drained() -> void:
	var m := await lab_match(BOOK.leech)
	await lane(m, 5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.leech, "imbue", f.torso.global_position, 0.16)
	if _paid(c) and t.check(c.spec.form == "imbue" and c.coat > 0.0, "a live sap coat"):
		var toward := (f.torso.global_position - me.torso.global_position).slide(UP).normalized()
		f.teleport(foot_of(me) + toward * 1.35, true)
		await Kit.steps(self, 3)
		f.torso.bleed = 1.5
		t.check(me.torso.global_position.distance_to(f.torso.global_position) < float(c.cfg.coat_m), "the attacker is in reach")
		var replies := []
		m.court.hits.landed.connect(func(ev: HitEvent, who: Fighter, _part: VoxelPart, _res: Dictionary) -> void:
			if who == f and ev.caster_id == me.slot and ev.get_meta(&"pair", "") == "life+blood":
				replies.append(ev))
		var h := HitEvent.new()
		h.caster_id = f.slot
		h.school = "earth"
		h.kind = "blunt"
		h.velocity = -toward * 9.0
		h.mass_kg = 1.0
		h.point = me.torso.global_position + toward * 0.12
		var told: Dictionary = c.told
		m.court.hits.push(h, me, me.torso, 9.0, h.point, 77, -toward)
		m.court.hits.drain()
		t.check(told.has("shed") and c.coat == 0.0, "the incoming hit spends the coat")
		t.check(replies.is_empty() and c.struck.is_empty() and not told.has("paid_off"), "no nested strike during the first drain")
		t.check(await until(HZ, func(): return not replies.is_empty()), "the reply reaches the attacker through the ordinary queue")
		await Kit.steps(self, 10)
		t.eq(replies.size(), 1, "one coat answers once")
		t.check(told.has("latched") and told.has("paid_off"), "the old cut gets the feeder")
	await Kit.close(self, m)


func test_a_moving_creature_loses_cells_to_a_paid_pod() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d, a, BOOK.leech)
	if _paid(c):
		var told: Dictionary = c.told
		t.check(await until(HZ * 2, func(): return told.has("paid_off")), "the seed was felt")
		t.check(await until(HZ * 2, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells), "a real injury in the room")
	await shut(d)


func test_only_an_observed_cut_opens_the_bot_recipe() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 6.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "the rival knows its book"):
		m.bot.set_physics_process(false)
		aim_at(m, m.wizard(0).f.torso.global_position, 1)
		var eye := BotEyes.new(0.22)
		var ci: CasterInput = m.inputs[1]
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var fore := m.wizard(0).f.torso
		fore.bleed = 1.2
		var first := eye.see(m.court, ci, 0.0)
		t.check(first.is_empty(), "no reaction before the clock releases the snapshot")
		fore.bleed = 0.0
		var seen := eye.see(m.court, ci, eye.reaction_s + 0.01)
		if t.check(not seen.is_empty() and seen.foe.get("open_cut", false), "the delayed sighting contains the visible drip"):
			var chooses := func(foe: Dictionary) -> bool:
				return m.bot._pairs.reasons(me, foe).any(func(r): return r.pair == "life+blood")
			var still: Dictionary = seen.foe.merged({"vel": Vector3.ZERO, "ward": false}, true)
			t.check(chooses.call(still), "the earlier sighting is still worth trying")
			t.check(not chooses.call(still.merged({"ward": true}, true)), "do not feed a Ward")
			var clear := eye.see(m.court, ci, 2.0 * eye.reaction_s + 0.02)
			if t.check(not clear.is_empty() and not clear.foe.is_empty(), "a later view of the same wizard"):
				t.check(not chooses.call(clear.foe), "no trace of a wound in the next sighting")
	await Kit.close(self, m)
