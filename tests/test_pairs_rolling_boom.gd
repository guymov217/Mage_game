extends "res://tests/dark_floor_kit.gd"
const NativeStorm := preload("res://scripts/duel/school_bolt.gd")
const ID := "rolling_boom"
const ORDER := "lightning+sound"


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
		t.eq(offer.call(),"rune","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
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


func test_late_ward_stops_only_the_rolling_concussion() -> void:
	var m := await duel()
	await lane(m,6.17,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/4,func():return notes.has("warning")),"the flash got through"):
			t.check(not notes.has("boom"),"the reaction window is real")
			var ci: CasterInput = m.inputs[1]
			ci.press(1-ci.wand_hand())
			t.check(await until(HZ,func():return notes.has("braced")),"a real late Ward catches sound")
			t.check(hits.size()==1 and notes.has("pressure") and not notes.has("boom_hit"),"the first wound stays paid and the second shove is gone")
			ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)


func test_the_moving_ring_shatters_a_near_thin_prop() -> void:
	var m := await duel()
	await lane(m,6.42,5.0)
	var f := m.wizard(1).f
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.23,0.89,0.27)
	var panel := Breakable.make(m.court,"ac_low_wall","glass",foot_of(f)+Vector3.FORWARD*1.36,0.0,shape,UP*0.51,[],{},false,0.62)
	panel.has_chunk_model = false
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(not panel.broken and not notes.has("boom"),"flash and sound are separate")
		t.check(await until(HZ*2,func():return notes.has("shattered")) and (not is_instance_valid(panel) or panel.broken),"a real pane breaks on the advancing ring")
		t.check(notes.has("boom_hit") and notes.has("dazed") and hits.size()==1,"one strike and one delayed control")
	await Kit.close(self,m)


func test_air_breaks_the_aftershock_and_nova_trades_daze_for_silence() -> void:
	for form: String in ["bolt","nova"]:
		var m := await duel()
		await lane(m,1.71 if form=="nova" else 6.49,5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],form,f.torso.global_position)
		if windy_paid(c,ID,form):
			var notes: Dictionary = c.told
			if t.check(await until(HZ/3,func():return notes.has("warning")),"the flash armed a rolling response"):
				if form=="bolt":
					pairs_of(m).touch("air","blunt",notes.warning)
					await Kit.steps(self,HZ)
					t.check(notes.has("thinned") and not notes.has("boom_hit") and notes.has("pressure"),"only the pending air pressure was dispersed")
				else:
					t.check(await until(HZ*2,func():return notes.has("silenced")) and RuneTrap.has_status(f,"silenced") and not notes.has("dazed"),"a Nova spends one silence")
					t.check(await until(HZ,func():return not RuneTrap.has_status(f,"silenced")),"their voice returns")
		await Kit.close(self,m)


func test_real_pyrite_intercepts_a_second_paid_bolt() -> void:
	var m := await duel()
	await lane(m,9.61,5.0)
	var f := m.wizard(1).f
	var soil := await cast_pair(m,BOOK.pyrite_floor,"bolt",foot_of(f)+Vector3.LEFT*4.53)
	if windy_paid(soil,"pyrite_floor","bolt"):
		var receipts: Dictionary = soil.told
		if t.check(await until(HZ,func():return receipts.has("mirages")),"the real pyrite electrode is present"):
			var plate: Vector3 = soil.pyrite_sinks()[0].at
			var c := await cast_pair(m,BOOK[ID],"bolt",plate+UP*0.26)
			if windy_paid(c,ID,"bolt"):
				var notes: Dictionary = c.told
				t.check(await until(HZ/2,func():return notes.has("grounded")) and notes.has("bent") and receipts.has("sank"),"the real surface draws and stops the travelling arc")
				t.check(not notes.has("links") and not notes.has("warning") and not notes.has("pressure"),"no outgoing chain or ghost boom")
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


func test_removing_the_live_nova_clears_only_its_own_silence() -> void:
	for replaced: bool in [false,true]:
		var m := await duel()
		await lane(m,1.71,5.0)
		var f := m.wizard(1).f
		var id := f.get_instance_id()
		var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
		if windy_paid(c,ID,"nova"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ*2,func():return notes.has("silenced")) and RuneTrap.has_status(f,"silenced"),"the real advancing wave muted the rival"):
				if replaced:
					RuneTrap._status[id]["silenced"] = RuneTrap.clock()+1.73
				c.queue_free()
				await Kit.steps(self,3)
				t.eq(RuneTrap.has_status(f,"silenced"),replaced,"the retired wave only withdraws its own mute")
				if replaced:
					RuneTrap._status[id].erase("silenced")
		await Kit.close(self,m)
