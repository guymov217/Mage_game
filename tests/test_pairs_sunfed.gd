extends "res://tests/dark_floor_kit.gd"
const ID := "sunfed"
const ORDER := "light+life"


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


func test_bot_opportunities() -> void:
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
		t.eq(offer.call(),"rune","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_real_body_contact_in_a_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("pressure",-1)==who),"physical contact on a live toad")
	await shut(d)


func _dark(court: Courtyard) -> void:
	dim_hall(court)
	for sun: DirectionalLight3D in court.find_children("*","DirectionalLight3D",true,false):
		sun.hide()


func test_a_real_fixture_tightens_then_dousing_it_leaves_the_same_boot_free() -> void:
	var m := await duel()
	await lane(m,6.08,5.0)
	_dark(m.court)
	var f := m.wizard(1).f
	var lamp := hand_lamp(m.court,f.torso.global_position+UP*1.31)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/2,func():return notes.has("taut")),"a mounted light feeds the root"):
			var deadline: float = RuneTrap._cc_until[f.get_instance_id()]
			t.check(float(f.get_meta(&"ord_sunfed",1.0))<0.18,"full light tightens the ankles")
			lamp.hide()
			t.check(await until(HZ/4,func():return notes.has("slack") and not f.has_meta(&"ord_sunfed")),"no invisible light from the leaves")
			lamp.show()
			t.check(await until(HZ/4,func():return f.has_meta(&"ord_sunfed")),"same brief vine tightens on relighting")
			t.check(RuneTrap._cc_until[f.get_instance_id()]==deadline and hits.size()==1,"neither the control nor the hit renews")
			pairs_of(m).touch("shadow","bolt",f.torso.global_position)
			t.check(not f.has_meta(&"ord_sunfed"),"a direct shadow beats even a strong lamp")
	await Kit.close(self,m)


func test_unlit_contact_still_takes_matter_without_buying_a_hidden_control() -> void:
	var m := await duel()
	await lane(m,5.63,5.0)
	_dark(m.court)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ/4)
		t.check(hits.size()==1 and notes.has("pit") and notes.has("paid_off"),"optical contact survives in the dark")
		t.check(not notes.has("taut") and not f.has_meta(&"ord_sunfed") and RuneTrap.claim_control(f,0.07),"dark leaves have no grip")
	await Kit.close(self,m)


func test_a_lit_friend_closes_one_actual_cut_and_a_dark_friend_keeps_both() -> void:
	for lit: bool in [true,false]:
		var m := await duel()
		await lane(m,5.72,5.0)
		_dark(m.court)
		var f := m.wizard(1).f
		for body: Fighter in [f,m.wizard(0).f]:
			body.set_meta(&"duel_side",0)
			body.set_meta(&"duel_players",4)
		if lit:
			hand_lamp(m.court,f.torso.global_position+UP*1.41)
		var p := f.torso
		p.bleed = 3.78
		p.open_wound(Vector3.BACK*p.half_ext.z,Vector3.BACK,false)
		f.head.bleed = 1.14
		var initial := _voxels(f)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",p.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			await Kit.steps(self,HZ/3)
			t.check(notes.has("linked") and p.bleed>0.0,"no instant heal on contact")
			await Kit.steps(self,HZ)
			t.check((p.bleed==0.0)==lit and notes.has("sealed")==lit and f.head.bleed>0.0,"one wound per full lit interval")
			t.check(hits.is_empty() and initial==_voxels(f) and not notes.has("pit") and not notes.has("paid_off"),"the ally never takes the ray as damage")
		await Kit.close(self,m)


func test_fire_breaks_an_illuminated_vine_at_the_actual_leg() -> void:
	var m := await duel()
	await lane(m,5.94,5.0)
	var f := m.wizard(1).f
	hand_lamp(m.court,f.torso.global_position+UP*1.21)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/2,func():return notes.has("taut")),"a leg is bound"):
			var q: Dictionary = c.vines[f.get_instance_id()]
			pairs_of(m).touch("fire","bolt",q.p.global_position)
			t.check(notes.has("burnt") and not f.has_meta(&"ord_sunfed") and c.vines.is_empty(),"fire clears both ankle and ownership")
			await Kit.steps(self,HZ/3)
			t.check(not f.has_meta(&"ord_sunfed"),"that lamp cannot regrow a burned vine")
	await Kit.close(self,m)


func test_a_light_rune_waits_for_an_injured_friend() -> void:
	var m := await duel()
	await lane(m,5.0,5.0)
	_dark(m.court)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var foot := f.torso.global_position
	foot.y = 0.0
	f.teleport(foot+Vector3(0,0,-4.4),true)
	var c := await cast_pair(m,BOOK[ID],"rune",foot)
	if windy_paid(c,ID,"rune") and t.check(not c.trap.is_empty(),"a real light rune"):
		var notes: Dictionary = c.told
		var hits := gravity_hits(m,f,ORDER)
		for body: Fighter in [me,f]:
			body.set_meta(&"duel_side",0)
			body.set_meta(&"duel_players",4)
		await Kit.steps(self,HZ)
		f.teleport(foot,true)
		await Kit.steps(self,HZ/3)
		if t.check(not notes.has("sprung") and not c.trap.is_empty(),"no healthy crossing spent the rune"):
			t.check(not f.in_air() and c.flat_gap(f,c.trap.at)<=float(c.trap.r),"ally actually inside")
			f.torso.bleed = 3.9
			t.check(await until(HZ/3,func():return notes.get("sprung")==f),"new wound triggers the waiting light")
			t.check(await until(HZ*2,func():return notes.get("sealed")==f.torso),"the rune supplies the light interval")
			t.check(f.torso.bleed==0.0 and hits.is_empty(),"one closure and no body hit")
	await Kit.close(self,m)
