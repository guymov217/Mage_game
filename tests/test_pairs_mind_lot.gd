extends "res://tests/mind_draw_kit.gd"
const ID := "mind_lot"
const ORDER := "psychic+chaos"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await mind_ward(ID,ORDER)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		foe.facing = -PI*0.5
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		t.eq(offer.call(),"","an averted face gives no opening")
		foe.facing = PI*0.5
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","do not spend the Bolt on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","screen a runner")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_actual_moving_target() -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
	mind_seed(m,ORDER,"light")
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.24,first))
	if t.check(ci.charged(),"the ordinary duel has a charged Bolt"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.48)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"the rival moved before release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(HZ*2,func():return not hits.is_empty()),"the paid cast reached the moving rival")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()>=1 and hits.size()<=3 and notes.has("pressure"),"a real moving target took the rolled contact")
	await Kit.close(self,m)


func test_real_shield_and_sleeve_receipts() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_registered_native_draws_and_their_tell() -> void:
	mind_audit(ORDER)


func test_a_paid_rival_cast_limits_the_deck_and_the_true_glyph_stays_private() -> void:
	var m := await duel()
	await lane(m,8.11,5.0)
	var f := m.wizard(1).f
	var home := pairs_of(m)
	t.check(MindCards.history(home,f).is_empty(),"no history from a new round")
	await rival_casts(m,[Grammar.school("water").symbol])
	await Kit.steps(self,HZ/2)
	t.eq(MindCards.history(home,f),["water"],"only the foe's real released water")
	t.check(MindCards.history(home,m.wizard(0).f).is_empty(),"not shared with the observer")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		mind_paid(c,ORDER)
		var notes: Dictionary = c.told
		t.check(c.roll_ids==["psychic+water"] and c.ticket.deck==["water"] and c.hint=="" and not notes.has("tell"),"one legal grimoire and no public hint")
		if t.check(c.private_pages.size()==1,"one page for the viewer"):
			var q: Dictionary = c.private_pages[0]
			var mask := MagisterCam.caster_layer(f.slot)
			t.check(q.viewer==f and q.cam==m.inputs[1].cam and q.id=="water" and q.line.size()>=2,"actual water rune for the rival")
			t.check(q.sheet.layers==mask and q.sheet.light.layers==mask and (MagisterCam.view_mask(0)&mask)==0,"both private surfaces invisible to the caster")
		t.check(await until(HZ,func():return not hits.is_empty()),"the native rolled actor reached the other brow")
		t.check(not hits.is_empty() and hits[0].part==f.head and notes.has("pressure"),"not just a private flash")
	await Kit.close(self,m)


func test_time_stabilises_the_actual_gaze_without_a_second_charge() -> void:
	var m := await duel()
	await lane(m,8.25,5.0)
	mind_seed(m,ORDER,"light")
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"a real lens"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("time","bolt",c.thrown.front().pos)
		t.check(c.locked and notes.has("locked") and c.plays.size()==1 and c.ticket.tickets.size()==1,"the original quote survived Time")
		t.check(await until(HZ,func():return notes.has("pressure")),"still a real blow")
	await Kit.close(self,m)


func test_aversion_prevents_a_roll_from_bypassing_the_lens() -> void:
	var m := await duel()
	await lane(m,6.14,5.0)
	var f := m.wizard(1).f
	var d := (f.torso.global_position-m.wizard(0).f.torso.global_position).slide(UP).normalized()
	m.wizard(1).face_yaw = atan2(d.x,d.z)
	m.inputs[1].cam.yaw = m.wizard(1).face_yaw
	mind_seed(m,ORDER,"light")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not notes.has("pressure"),"a paid choice still requires a gaze")
	await Kit.close(self,m)


func test_new_round_and_empty_or_unavailable_history_have_bounded_fallbacks() -> void:
	var all := MindCards.pool(Pairs.table(),"bolt",false,true)
	t.eq(MindCards.narrow(all,[],false),all,"no history falls back to the matrix")
	t.eq(MindCards.narrow(all,["fire","fire","chaos"],false),["fire"],"one ticket per school, never Chaos")
	t.eq(MindCards.narrow(all,["psychic"],false),["psychic"],"the private double is available without a public order")
	var no_stock := MindCards.pool(Pairs.table(),"bolt",false,false,false)
	t.eq(MindCards.narrow(no_stock,["animation"],false),["psychic"],"a missing prop cannot consume another unrelated school")
	t.check(not Pairs.table().has("psychic+psychic"),"no added public registration")


func test_a_paid_private_warning_cannot_be_reassigned_to_the_attacking_camera() -> void:
	var m := await duel()
	await lane(m,8.21,5.0)
	var f := m.wizard(1).f
	mind_seed(m,ORDER,"light")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.private_pages.size()==1,"a real opponent's page"):
		var own: Dictionary = c.private_pages.front()
		var whisper := preload("res://scripts/duel/pairs/private_whisper.gd")
		t.check(whisper.active(c,own),"the witness retains the private notice")
		var stranger := own.duplicate()
		stranger.cam = m.inputs[0].cam
		t.check(not whisper.active(c,stranger),"a second camera cannot read it")
		var foreign: Dictionary = c.ticket.duplicate(true)
		foreign.price.total = 0.0
		t.check(not MindCards.valid(c,foreign,false),"the private warning is still tied to its actual payment")
		c.retire()
		t.check(c.private_pages.is_empty() and (not is_instance_valid(own.sheet) or own.sheet.is_queued_for_deletion()),"no persistent screen or lighting child")
	await Kit.close(self,m)
