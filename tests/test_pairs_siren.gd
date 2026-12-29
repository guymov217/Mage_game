extends "res://tests/dark_floor_kit.gd"
const ID := "siren"
const ORDER := "blades+sound"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_paid_contact_on_an_actual_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ*2,func():return marks.get("pressure",-1)==who and marks.has("paid_off")),"one paid strike reached the toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"paid book ready"):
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
		t.eq(offer.call(),"","no direct shot into a guard")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","a planted rival")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","a noisy runner")
		foe.airborne = true
		t.eq(offer.call(),"","no trap on airborne feet")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func _pane(m: DuelMatch,offset: float) -> Breakable:
	var box := BoxShape3D.new()
	box.size = Vector3(0.129,2.29,0.155)
	var at := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f),0.56)+Vector3.BACK*offset
	var pane := Breakable.make(m.court,"ac_low_wall","glass",at,0.0,box,UP*1.13,[],{},false,0.64)
	pane.has_chunk_model = false
	return pane


func test_the_whistle_breaks_glass_before_the_edge_arrives() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.91,5.0)
	var f := m.wizard(1).f
	var pane := _pane(m,0.61)
	var far := _pane(m,2.42)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("brittle")),"exposed side glass rang"):
			t.check(hits.is_empty(),"the blade is still travelling")
			t.check(await until(HZ,func():return hits.size()==1),"the cut arrived separately")
			t.check(not is_instance_valid(pane) and is_instance_valid(far) and not far.broken,"actual glass in range only")
			t.check(hits[0].h.kind=="cut" and marks.has("concussion"),"one oriented cut and a pressure impulse")
	await Kit.close(self,m)


func test_an_off_axis_wizard_flinches_without_taking_a_cut() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.62,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position+Vector3.BACK*0.993)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("flinch")),"the whistle caught the exposed sleeve"):
			t.check(f.stagger>0.0 and not RuneTrap.claim_control(f,0.09),"one brief daze")
			await Kit.steps(self,HZ/2)
			t.check(hits.is_empty() and not marks.has("pressure"),"a passing whistle cannot cut")
	await Kit.close(self,m)


func test_air_stops_the_song_but_not_the_paid_edge() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.64,5.0)
	var f := m.wizard(1).f
	var pane := _pane(m,0.66)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one real crescent"):
		var marks: Dictionary = c.told
		pairs_of(m).touch("air","bolt",c.thrown[0].pos)
		t.check(await until(HZ,func():return hits.size()==1),"the edge still cut")
		t.check(marks.has("hushed") and not marks.has("flinch") and not marks.has("concussion"),"air silenced only the pressure")
		t.check(is_instance_valid(pane) and not pane.broken,"the protected glass is intact")
	await Kit.close(self,m)


func test_earth_deflects_a_real_edge_before_the_pane() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.19,5.0)
	var f := m.wizard(1).f
	var pane := _pane(m,0.68)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"a flying crescent"):
		var notes: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		pairs_of(m).touch("earth","bolt",p.pos)
		t.check(p.vel.angle_to(before)>0.44 and p.vel.length()<before.length(),"blunted in flight")
		await Kit.steps(self,HZ)
		t.check(not notes.has("pressure") and is_instance_valid(pane) and not pane.broken,"no sound at the former aim point")
	await Kit.close(self,m)
