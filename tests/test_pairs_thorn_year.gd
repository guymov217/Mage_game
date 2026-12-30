extends "res://tests/dark_floor_kit.gd"
const ID := "thorn_year"
const ORDER := "time+nature"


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


func test_walking_into_the_hedge_cuts_once_without_a_second_control() -> void:
	var m := await duel()
	await lane(m,6.19,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("hedge") and not hits.is_empty()),"a real amber hedge"):
			var stem: Dictionary = c.roots[0]
			var id := f.get_instance_id()
			var deadline: float = RuneTrap._cc_until[id]
			await Kit.steps(self,HZ/4)
			f.teleport(stem.at,true)
			t.check(await until(HZ/2,func():return hits.size()==2),"the shin passed through a thorn")
			await Kit.steps(self,HZ/4)
			t.check(hits.size()==2 and hits[1].h.kind=="cut" and notes.get("thorn_cut")==id,"one material cut")
			t.check(RuneTrap._cc_until[id]==deadline and not notes.has("locked") and not notes.has("replayed"),"no ankle hold and no replay")
	await Kit.close(self,m)


func test_cutting_and_burning_open_real_gaps_while_chaos_removes_the_whole_screen() -> void:
	var m := await duel()
	await lane(m,6.39,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return c.roots.size()>=6),"a full perimeter"):
			var count: int = c.roots.size()
			pairs_of(m).touch("blades","cut",c.roots[0].at+UP*0.26)
			t.check(notes.has("cut") and c.roots.size()<count and not c.roots.is_empty(),"a real opening")
			pairs_of(m).touch("fire","burn",c.roots.back().at+UP*0.26)
			t.check(notes.has("burnt") and c.clockwork.speed(f)<1.0,"fire removes stems but not time")
			pairs_of(m).touch("chaos","blunt",f.torso.global_position)
			t.check(c.roots.is_empty() and not m.court.solid.blade_walls.has(c) and not f.has_meta(&"hour_grip"),"no stale screen or slow")
	await Kit.close(self,m)


func test_existing_wood_sprouts_and_loses_its_branch_when_broken() -> void:
	var m := await duel()
	await lane(m,6.24,5.0)
	var f := m.wizard(1).f
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.22,1.23,0.33)
	var plank := Breakable.make(m.court,"ac_low_wall","wood",foot_of(f)+Vector3.FORWARD*0.94,0.0,shape,UP*0.69,[],{},false)
	plank.has_chunk_model = false
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("wood")),"living growth on the existing plank"):
			t.check(c.roots.any(func(q):return q.wood and q.prop==plank),"the branch belongs to the real object")
			var plank_id: int = plank.get_instance_id()
			plank.away()
			await Kit.steps(self,3)
			# Hold only the numeric identity across deletion. A dead support
			# still referenced by a branch is itself a failed cleanup.
			var floating := false
			for branch: Dictionary in c.roots:
				if branch.wood and (not is_instance_valid(branch.prop) or branch.prop.get_instance_id()==plank_id):
					floating = true
			t.check(not is_instance_id_valid(plank_id) and not floating,"no floating branch")
	await Kit.close(self,m)


func test_the_grown_perimeter_intercepts_a_real_swept_projectile() -> void:
	var m := await duel()
	await lane(m,6.24,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("hedge")),"one grown dome"):
			await Kit.steps(self,HZ/3)
			var a: Vector3 = c.roots[0].at+UP*0.79
			var d: Vector3 = (a-f.torso.global_position).slide(UP).normalized()
			var shot := SpellPhysics.bolt({"cast":81032,"school":"water","from":a+d*0.87,"to":a-d,"size":1,"charge":1.0,"caster":f,"draw":false,"speed":11.0,"J":2.81})
			t.check(shot!=null and await until(HZ/3,func():return notes.has("screened")),"a real incoming bolt was stopped")
			t.check(shot.state==SolidPieces.GONE and notes.get("screened")==81032,"the curtain consumed the right shot")
	await Kit.close(self,m)
