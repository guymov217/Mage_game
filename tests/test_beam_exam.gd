extends "res://tests/duel_a_kit.gd"
## The Hall must be playable through the Rector's own eyes, pen and plan.
const Kit := preload("res://tests/duel_c_kit.gd")
const Hall := preload("res://scripts/ordan/maps/great_hall.gd")
const Rector := preload("res://scripts/duel/bot/rector.gd")
const Contest := preload("res://scripts/duel/beam_contest.gd")


func test_third_ranged_attack_meets_a_fire_ray_in_the_hall() -> void:
	await _hall("M","fire")


func test_rector_keeps_an_opposed_water_ray_until_his_second_turn() -> void:
	await _hall("wave","water")


func _hall(glyph: String, school: String) -> void:
	var m := DuelMatch.start(self,{"mode":"bot","foe":"bot","arena":"library","headless":true,
		"rector":true,"rector_tier":"hard","seed":82,"room_looks":[null,Hall.rector_look()]})
	var bot := m.bot as Rector
	var duel := m.court.get_node_or_null("DuelSpells/BeamContest") as Contest
	var hand: CasterInput = m.inputs[0]
	hand.frame_clock = true
	hand.cam.frame_clock = true
	hand.human = false
	var started := await Kit.fight(self,m)
	if not t.check(started and m.court is Hall and bot!=null and bot.exam==1 and bot.brain==bot.plan
			and duel!=null,"the real first-round exam, without a substitute teacher"):
		await Kit.close(self,m)
		return
	# Skip two attacks and hold the lane. Let the Rector see the orb
	# before choosing between cover and Water, without a dash or Ward.
	bot.plan.count = 2
	bot._first = false
	bot._next_walk = INF
	bot.input.move_axis = Vector2.ZERO
	bot.plan.rank.dodge_p = 0.0
	bot.plan.rank.ward_p = 0.0
	bot._next_attack = INF
	await draw(m.court,stroke(glyph,"beam",0.23,0.0,12,{"speed":1.2,"beam_hold_s":0.53}))
	var pupil: Caster = m.casters[0]
	if not t.check(pupil.charge!=null and pupil.charge.form=="beam" and pupil.charge.school==school,
			"a real Ray waits on the pupil's wand"):
		await Kit.close(self,m)
		return
	for i in 240:
		BotAim.turn(hand,m.wizard(1).tip(),Vector2.ZERO,360.0,1.0/120.0)
		if bot.plan.pressure and bot.plan.count==2:
			bot._next_attack = bot.clock
		if bot.input.fire_held or pupil.charge==null:
			break
		await frames(1)
	var ev: CastEvent = bot.caster.beam_state().get("ev")
	if not t.check(bot.plan.count==3 and bot.input.fire_held and ev!=null and ev.stroke!=null
			and ev.school()=="water" and is_instance_valid(duel.channel[1]) and pupil.charge!=null,
			"the third attack is a live Water Ray before the orb expires: %s" % [bot.history]):
		await Kit.close(self,m)
		return
	hand.press(R)
	for i in 110:
		if duel.joins>0:
			break
		await frames(1)
	if t.check(duel.joins==1 and duel.center.is_finite(),"the two rays meet in the Hall"):
		if school=="fire":
			await frames(35)
			t.check(duel.result=="steam" and duel.obscures(m.wizard(0).tip(),m.wizard(1).tip()),
				"the collision screens the lane between both wands")
		else:
			await frames(235)
			t.check(duel.result=="push" and duel.winner==1 and duel.strokes[1]>=2 and duel.shove>0.0,
				"Rector wins against a still hand with two real pulses, got %s %s" % [duel.result,duel.strokes])
		t.check(not pupil.beam_held() and not bot.caster.beam_held(),"both channels end")
	hand.unpress(R)
	await Kit.close(self,m)
