extends "res://tests/spectrum_draw_kit.gd"
const ID := "white_blink"
const ORDER := "chaos+light"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await spectrum_ward(ID,ORDER)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","do not spend the Bolt on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","catch a runner")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_actual_moving_target() -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
	spectrum_seed(m,ORDER,"alchemy")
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
			t.check(await until(HZ,func():return not hits.is_empty()),"the paid cast reached the moving rival")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()>=1 and hits.size()<=3 and notes.has("pressure"),"a real moving target took the rolled contact")
	await Kit.close(self,m)


func test_real_shield_and_sleeve_receipts() -> void:
	await _live_clasp(ID,true)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_registered_native_draws_and_their_tell() -> void:
	spectrum_audit(ORDER)


func windy_paid(c: Node,id: String,form: String) -> bool:
	if is_instance_valid(c) and c.spec.has_meta(SpectrumCards.TICKET) and c.spec.get_meta(SpectrumCards.TICKET).blood:
		return t.check(c.ev.stroke!=null and c.spec.subject=="chaos" and c.spec.payload=="light" and c.spec.form==form and c.ev.blood_debt>0.0 and is_zero_approx(c.spec.mana_cost),"one full blood receipt")
	return super(c,id,form)


func test_reading_the_true_colour_head_on_is_costly_but_looking_away_is_safe() -> void:
	for stare: bool in [true,false]:
		var m := await duel()
		await lane(m,5.16,5.0)
		spectrum_seed(m,ORDER,"alchemy")
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var gaze := (m.wizard(0).f.torso.global_position-f.torso.global_position).normalized()*(1.0 if stare else -1.0)
		aim_at(m,f.torso.global_position+gaze*6.0,1)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			spectrum_paid(c,ORDER)
			var notes: Dictionary = c.told
			t.check(c.hint.is_empty() and notes.blink=="alchemy" and c.roll_ids==["alchemy+light"],"neutral trace and one honest blink")
			t.check(notes.has("stared")==stare and pairs_of(m).blinded(f)==stare and hits.is_empty(),"the facing check preceded the falling bead")
			t.check(await until(HZ*2,func():return not hits.is_empty()),"neither facing choice erases the real delivery")
			t.check(hits.size()==1 and hits.front().h.kind=="blunt","one physical bead")
		await Kit.close(self,m)


func test_blood_order_replaces_the_mana_bill_and_requires_a_healthy_arm() -> void:
	var m := await duel()
	await lane(m,5.72,5.0)
	spectrum_seed(m,ORDER,"blood")
	var pen: Caster = m.casters[0]
	var before := pen.pool.blood_debt_total
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		spectrum_paid(c,ORDER)
		t.check(_story_receipt(c,ID,"bolt"),"the story kit verifies this full charge, including its wound")
		t.check(c.ticket.blood and c.roll_ids==["blood+light"] and c.ev.wound_bleed>0.0,"real blood order")
		t.check(is_equal_approx(pen.pool.blood_debt_total-before,c.ev.blood_debt) and is_zero_approx(c.spec.mana_cost),"exactly one arm payment")
	t.check("blood" not in SpectrumCards.pool(Pairs.table(),"bolt",true,true,true,false,false),"no arm, no red veil")
	await Kit.close(self,m)


func test_a_held_hand_repeats_the_blink_without_drawing_or_charging_another_body() -> void:
	var m := await duel()
	await lane(m,4.81,5.0)
	spectrum_seed(m,ORDER,"alchemy","beam")
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return int(notes.get("beats",0))>=2),"a second held flash")
		t.check(c.ticket.tickets.size()==1 and c.plays.size()==1 and notes.blink=="alchemy","one paid actor through every blink")
		m.court.caster.unpress(m.court.caster.wand_hand())
		var stages: int = notes.beats
		await Kit.steps(self,HZ)
		t.eq(notes.beats,stages,"no more blinking after release")
	await Kit.close(self,m)


func test_time_rewinds_the_actual_white_body_before_contact() -> void:
	var m := await duel()
	await lane(m,8.71,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	spectrum_seed(m,ORDER,"alchemy")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one physical live bead"):
		var p: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		t.check(p.school=="chaos" and p.caster==m.wizard(0).f,"the true shooter and Chaos identity")
		pairs_of(m).touch("time","bolt",p.pos)
		await Kit.steps(self,HZ)
		t.check(notes.has("rewound") and not p.in_flight() and hits.is_empty() and not notes.has("piece"),"the cancelled bead never pays a mirror flash")
	await Kit.close(self,m)


func test_a_solid_screen_hides_the_blink_without_erasing_the_paid_body() -> void:
	var m := await duel()
	await lane(m,5.31,5.0)
	var f := m.wizard(1).f
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.24,3.02,2.3)
	var mid := m.wizard(0).f.torso.global_position.lerp(f.torso.global_position,0.48)
	var shield := Breakable.make(m.court,"ac_low_wall","stone",mid,0.0,shape,Vector3.ZERO,[],{},false,2.0)
	await Kit.steps(self,3)
	spectrum_seed(m,ORDER,"alchemy")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(c.roll_ids==["alchemy+light"] and notes.has("blink") and not c.sees(c.ev.tip,f.head.global_position),"screen blocks the real line to the eyes")
		t.check(not notes.has("stared") and not pairs_of(m).blinded(f),"no blink through stone")
		await Kit.steps(self,HZ)
		t.check(is_instance_valid(shield) and not shield.broken and hits.is_empty(),"the bead cannot hit someone through intact cover")
	await Kit.close(self,m)
