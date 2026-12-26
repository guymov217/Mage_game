extends "res://tests/pair_robe_kit.gd"
const BATCH := ["catcher"]


func test_catcher_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.catcher), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "levitation+telekinesis")
	await forms_on_a_man(BATCH)


func test_catcher_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("catcher")


func test_catcher_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "levitation" and c.spec.payload == "telekinesis" and c.spec.form == form, "paid " + form)


func _observe(m: DuelMatch, victim: Fighter) -> Array:
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _result: Dictionary) -> void:
		if victim == who and h.get_meta(&"pair", "") == "levitation+telekinesis":
			blows.append({"part": p, "school": h.school, "charge": h.charge_e, "j": h.momentum(),
				"kind": h.kind, "sever": h.can_sever, "safe": h.get_meta(&"bone_safe", false)}))
	return blows


func test_catcher_ward_blocks_both_schools() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.catcher)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, 2 * HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the live pane stops both schools")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_catcher_bot_reads_a_tactical_opening() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live opposing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false,
			"airborne": false, "down": false, "drawing": true, "vel": Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "levitation+telekinesis")
		m.bot._seen.incoming = []
		t.check(not offered.call(), "no incoming shot or visible aim")
		var towards: Vector3 = me.pos - foe.pos
		foe.facing = atan2(towards.x, towards.z)
		t.check(offered.call(), "begin the two glyphs while an exposed foe is drawing toward the bot")
		foe.ward = true
		t.check(not offered.call(), "do not fire into Ward even during a wind-up")
		foe.ward = false
		foe.drawing = false
		t.check(not offered.call(), "looking at the bot alone is insufficient")
		foe.drawing = true
		foe.facing += PI
		t.check(not offered.call(), "a spell aimed elsewhere is no threat")
		m.bot._seen.incoming = [{"pos": me.pos + Vector3.RIGHT * 2.0, "vel": Vector3.LEFT * 9.0}]
		t.check(offered.call(), "a projectile closes on the bot")
		foe.ward = true
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)


func _wall(m: DuelMatch) -> Node:
	await lane(m, 8.0)
	var centre := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK.catcher, "wall", centre)
	if _paid(c, "wall") and t.check(c.mitts.size() > 3, "a row of individual hands"):
		return c
	return null


func _shot(m: DuelMatch, at: Vector3, school: String, id: int) -> SolidPieces.Piece:
	var f := m.wizard(1).f
	var a := f.torso.global_position
	return SpellPhysics.bolt({"cast": id, "school": school, "from": a.move_toward(at, 0.75), "to": at,
		"size": 1, "charge": 1.0, "speed": 17.0, "J": 18.0, "caster": f, "draw": false})


func test_catcher_real_limb_pull_and_arcane_release() -> void:
	var m := await duel()
	await lane(m, 5.2)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.catcher, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return marks.has("hook")), "one limb caught by a drawn and paid orb"):
			if t.check(c.hooks.size() == 1 and c.mitts.is_empty(), "the hand is spent on one limb"):
				var limb: VoxelPart = c.hooks[0].p
				var grip: Node = c.hooks[0].g
				t.check(grip.limbs.size() == 1 and grip.limbs[0] == limb, "only the struck part")
				t.check(not RuneTrap.claim_control(f, 0.15), "one control token")
				var dir: Vector3 = c.hooks[0].d
				t.check(dir.dot(f.torso.global_position.direction_to(m.wizard(0).f.torso.global_position)) > 0.7, "pull toward the caster")
				pairs_of(m).touch("arcane", "blunt", limb.global_position)
				t.check(grip.done and c.hooks.is_empty() and marks.has("opened"), "arcane frees the real limb")
	await Kit.close(self, m)


func test_catcher_arrests_and_returns_the_same_physical_stone() -> void:
	var m := await duel()
	var c := await _wall(m)
	if is_instance_valid(c):
		var state: Dictionary = c.told
		var before: int = c.mitts.size()
		var p := _shot(m, c.mitts[before >> 1].at, "earth", 2876)
		var mass := p.mass_kg
		var original := p.id
		var v := p.vel
		var hits := _observe(m, m.wizard(1).f)
		if t.check(await until(HZ, func(): return p.has_meta(&"catcher_hold")), "the incoming physical projectile is caught"):
			var at := p.pos
			await Kit.steps(self, 4)
			t.check(p.vel.is_zero_approx() and p.pos.distance_to(at) < 0.001, "the visible projectile stops dead")
			var art := []
			c.paint(art)
			t.check(art.size() > 120, "glass shell and a clenched violet hand")
			if t.check(await until(HZ, func(): return state.has("sent_back")), "the hand opens"):
				t.check(state.sent_back == original and p.id == original and p.mass_kg == mass, "same object and mass")
				t.check(v.dot(p.vel) < 0.0 and is_equal_approx(p.vel.length(), Tuning.f("combo.catcher.speed")), "genuine return flight")
				t.check(c.mitts.size() == before - 1 and not c.net.eligible(p), "one hand spent and no endless pass-back")
				t.check(await until(HZ, func(): return state.has("returned_hit")), "the returning stone reaches its thrower")
				await Kit.steps(self, 6)
				t.check(hits.size() == 1 and hits[0].j <= c.budget + 0.001 and not hits[0].sever, "one real capped impact")
	await Kit.close(self, m)


func test_catcher_energy_flies_through_without_spending_hands() -> void:
	var m := await duel()
	var c := await _wall(m)
	if is_instance_valid(c):
		var n: int = c.mitts.size()
		var at: Vector3 = c.mitts[n >> 1].at
		var p := _shot(m, at, "light", 2877)
		t.check(not c.net.eligible(p), "light is not a physical missile")
		await Kit.steps(self, HZ / 2)
		t.check(not c.told.has("caught") and c.mitts.size() == n and not p.has_meta(&"catcher_hold"), "light passed the row")
	await Kit.close(self, m)


func test_catcher_gravity_drops_a_caught_stone_and_does_not_rearm_it() -> void:
	var m := await duel()
	var c := await _wall(m)
	if is_instance_valid(c):
		var p := _shot(m, c.mitts[c.mitts.size() >> 1].at, "earth", 2878)
		if t.check(await until(HZ, func(): return p.has_meta(&"catcher_hold")), "real incoming mass"):
			var y := p.pos.y
			pairs_of(m).touch("gravity", "blunt", p.pos)
			t.check(not p.has_meta(&"catcher_hold") and p.state == SolidPieces.LOOSE and p.vel.y < 0.0, "a spent stone falls")
			t.check(await until(HZ, func(): return p.pos.y < y - 0.12), "it really descends")
			t.check(c.told.has("fell") and not c.told.has("sent_back"), "no hidden return attack")
	await Kit.close(self, m)


func test_catcher_retirement_cannot_strand_a_held_missile() -> void:
	var m := await duel()
	var c := await _wall(m)
	if is_instance_valid(c):
		var p := _shot(m, c.mitts[c.mitts.size() >> 1].at, "earth", 2879)
		if t.check(await until(HZ, func(): return p.has_meta(&"catcher_hold")), "the wall caught a stone"):
			c.retire()
			t.check(c.mitts.is_empty() and not p.has_meta(&"catcher_hold") and p.state == SolidPieces.LOOSE, "no held missile survives retirement")
	await Kit.close(self, m)


func test_catcher_imbue_catches_one_rival_throw_and_spends_the_coat() -> void:
	var m := await lab_match(BOOK.catcher)
	await lane(m, 6.0)
	var c := await cast_pair(m, BOOK.catcher, "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if _paid(c, "imbue") and t.check(c.mitts.size() == 1, "one live palm on the arm"):
		var p := _shot(m, c.mitts.front().at, "earth", 2880)
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("sent_back")), "the real first throw is sent away"):
			t.check(p.caster == m.wizard(0).f and c.coat <= 0.0 and c.mitts.is_empty(), "the throwing hand was spent")
	await Kit.close(self, m)


func test_catcher_raise_follows_its_owner_and_reopens_after_one_interval() -> void:
	var m := await lab_match(BOOK.catcher)
	await lane(m, 8.0)
	var me := m.wizard(0).f
	var centre := foot_of(me).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK.catcher, "raise", centre)
	if _paid(c, "raise") and t.check(c.mitts.size() == 1, "one raised sentry"):
		var mitt: Dictionary = c.mitts.front()
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(mitt.at.distance_to(me.torso.global_position) < 1.15, "the hand returned to its owner")
		_shot(m, mitt.at, "earth", 2881)
		if t.check(await until(HZ, func(): return marks.has("rearming")), "one successful return"):
			t.check(not c.open(mitt), "no instant second catch")
			t.check(await until(4 * HZ, func(): return is_instance_valid(c) and c.open(mitt)), "the raised hand alone can reopen")
	await Kit.close(self, m)
