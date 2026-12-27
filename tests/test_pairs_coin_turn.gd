extends "res://tests/pair_robe_kit.gd"
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const BATCH := ["coin_turn"]


func test_coin_turn_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.coin_turn), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "telekinesis then psychic")
	await forms_on_a_man(BATCH)


func test_coin_turn_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("coin_turn")


func test_coin_turn_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "telekinesis" and c.spec.payload == "psychic" and c.spec.form == form, "paid " + form)


func test_coin_turn_facing_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.coin_turn)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "ward eats both halves")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func _swat(m: DuelMatch, f: Fighter, point: Vector3) -> SolidPieces.Piece:
	var here := f.head.global_position
	var d := here.direction_to(point)
	return SpellPhysics.bolt({"cast":5097, "school":"earth", "caster":f, "size":1, "charge":1.0,
		"from":here + d * 0.31, "to":point, "draw":false, "J":13.0, "speed":17.0})


func test_coin_turn_a_real_coin_and_swat() -> void:
	var m := await duel()
	await lane(m, 6.5)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.coin_turn, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("lured")), "hand presents the coin"):
			var q: Dictionary = c.coins[0]
			await Kit.steps(self, 4)
			t.check(q.live and q.body is RigidBody3D and q.body.angular_velocity.length() > 1.0, "loose matter spinning in space")
			t.check(Mind.owns(c, f) and not RuneTrap.claim_control(f, 0.1), "one short reversal")
			var shot := _swat(m, f, q.at)
			if t.check(shot != null, "victim flicks a small rock at the coin"):
				t.check(await until(24, func(): return marks.has("swat")), "a bolt knocks it down")
				t.check(not q.live and Mind.current(f) == null, "free immediately")
				t.check(marks.has("fallen_iron") and m.court.solid.live().any(func(p): return p.id == marks.fallen_iron), "the physical object is reusable")
	await Kit.close(self, m)


func test_coin_turn_loses_a_quick_turn() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.coin_turn, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("lured")), "watching"):
			var q: Dictionary = c.coins[0]
			var old: Vector3 = q.at
			aim_at(m, f.torso.global_position + Vector3(-8.0, 0.0, -3.7), 1)
			await Kit.steps(self, 9)
			t.check(q.live and old.distance_to(q.at) > 0.05 and old.distance_to(q.at) < 0.64, "bounded tracking through a small turn")
			aim_at(m, f.torso.global_position + Vector3.RIGHT * 7.1, 1)
			await Kit.steps(self, 4)
			t.check(marks.has("lost") and Mind.current(f) == null, "the actual turn beats the hand")
	await Kit.close(self, m)


func test_coin_turn_beam_two_separate_tokens() -> void:
	var m := await duel()
	await lane(m, 6.5)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.coin_turn, "beam", f.torso.global_position)
	if _paid(c, "beam"):
		if t.check(await until(HZ, func(): return is_instance_valid(c) and c.coins.size() == 2), "two visible lures"):
			var one: Dictionary = c.coins[0]
			var two: Dictionary = c.coins[1]
			pairs_of(m).touch("earth", "blunt", one.at)
			t.check(not one.live and two.live and Mind.owns(c, f), "one swat leaves one token")
			pairs_of(m).touch("arcane", "blunt", two.at)
			t.check(not two.live and Mind.current(f) == null, "arcane ends the second grip")
			await Kit.steps(self, 28)
			t.check(Mind.current(f) == null and not RuneTrap.claim_control(f, 0.1), "same beam cannot restore the grip")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_coin_turn_light_clears_but_recoil_remains() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.coin_turn, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("lured")), "visible in front of victim"):
			pairs_of(m).touch("light", "blunt", f.head.global_position)
			t.check(marks.has("paid_off") and marks.has("broken") and Mind.current(f) == null, "light removes only the control")
	await Kit.close(self, m)


func test_coin_turn_bot() -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live rival book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "ward":false,
			"airborne":false, "down":false, "drawing":false, "vel":Vector3.ZERO}
		var d: Vector3 = me.pos - foe.pos
		foe.facing = atan2(d.x, d.z)
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "telekinesis+psychic")
		t.check(offered.call(), "the rival is watching")
		foe.facing += PI
		t.check(not offered.call(), "the rival turns away")
		foe.facing -= PI
		foe.ward = true
		foe.drawing = false
		foe.vel = Vector3.ZERO
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)
