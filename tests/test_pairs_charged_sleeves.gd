extends "res://tests/dark_floor_kit.gd"
const NativeStorm := preload("res://scripts/duel/school_bolt.gd")
const ID := "charged_sleeves"
const ORDER := "sound+lightning"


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
	var m := await duel()
	await lane(m,5.7,5.0)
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
			t.check(hits.size()==1 and notes.has("pressure"),"the delayed reaction never duplicates its direct wound")
	await Kit.close(self,m)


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
		t.eq(offer.call(),"wall","ground crossing")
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


func test_water_then_shared_immunity_on_a_paid_dry_contact() -> void:
	var m := await duel()
	await lane(m,6.46,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("primed")),"a dry robe carries the charge"):
			t.check(f.has_meta(&"ord_static_cuffs") and not notes.has("twitch"),"ordinary floor did not ground it")
			Matter.current.wet_part(f.torso,1.0)
			t.check(await until(HZ/2,func():return notes.has("discharged")),"water conducted the real charge")
			t.check(notes.get("discharged")=="wet" and notes.get("twitch")==f.get_instance_id() and not RuneTrap.claim_control(f,0.16),"one real control claim on the wet opponent")
			t.check(not f.has_meta(&"ord_static_cuffs") and not m.wizard(0).f.has_meta(&"ord_static_cuffs") and hits.size()==1,"no charge rebound or second wound")
	await Kit.close(self,m)


func test_earth_drains_an_armed_robe_before_water_arrives() -> void:
	var m := await duel()
	await lane(m,6.77,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("primed")),"the charge arrived"):
			pairs_of(m).touch("earth","blunt",f.torso.global_position)
			Matter.current.wet_part(f.torso,1.0)
			await Kit.steps(self,HZ/4)
			t.check(notes.has("grounded") and not notes.has("discharged") and not f.has_meta(&"ord_static_cuffs"),"earth drains the pending conductor state")
	await Kit.close(self,m)


func test_metal_greaves_provide_a_real_conductor() -> void:
	var m := await duel()
	await lane(m,6.61,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return notes.has("discharged")) and notes.get("discharged")=="metal","the exposed plate conducts on its wearer")
		t.check(not f.has_meta(&"ord_static_cuffs") and notes.has("twitch"),"charge is spent after the first snap")
	await Kit.close(self,m)


func test_air_removes_a_travelling_pressure_front() -> void:
	var m := await duel()
	await lane(m,9.21,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.fronts.is_empty(),"a real sound front"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("air","blunt",c.fronts[0].at)
		await Kit.steps(self,HZ)
		t.check(notes.has("dispersed") and not notes.has("primed") and hits.is_empty(),"no hidden charge survives a dispersed wave")
	await Kit.close(self,m)


func test_a_paid_storm_lab_bolt_keeps_one_native_owner() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.23,5.0)
	var lab: NativeStorm = m.court.get_node("PartyMagic").lab
	var pairs: Node = pairs_of(m)
	var before: int = pairs.serial
	var start := lab.serial
	var f := m.wizard(1).f
	var cast := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	var ev: CastEvent = m.casters[0].last_event
	if t.check(ev!=null and NativeStorm.Storm.matches(ev) and NativeStorm.Wire.paid(m,ev),"real paid Academy Storm Bolt"):
		t.eq(ev.spec.subject+"+"+ev.spec.payload,ORDER,"drawn order survives the Lab")
		t.check(cast==null and not ev.has_meta(&"unique_pair") and pairs.serial==before,"no second carrier from the new pair")
		var p := lab.last_body
		var mana: float = m.casters[0].pool.mana
		t.check(p!=null and p.cast==start+1 and ev.get_meta(&"storm_cast",-1)==p.cast,"one swept body on the original lane")
		t.check(not pairs.launch(ev) and lab.launch(ev),"both replay calls reject another launch")
		t.check(lab.last_body==p and lab.serial==start+1 and pairs.serial==before,"one handler and one body after replay")
		t.eq(m.casters[0].pool.mana,mana,"the release is billed only once")
		t.check(await until(HZ,func():return lab.storm!=null),"the native delayed response still runs")
	await Kit.close(self,m)
