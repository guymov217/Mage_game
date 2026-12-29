extends "res://tests/dark_floor_kit.gd"
const ID := "perfect_quartet"
const ORDER := "illusion+arcane"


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


func test_four_orbs_have_one_hum_and_only_one_blow() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.24,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1 and c.pictures.size()==3,"one solid bolt and three images"):
		var p: SolidPieces.Piece = c.thrown[0]
		var cap: float = c.budget
		var notes: Dictionary = c.told
		if t.check(await until(HZ/6,func():return notes.has("hum")),"a single sounding member"):
			t.check(notes.hum.distance_to(p.pos)<1.0 and c.steady==1.0,"the actual carrier produces the cue with no shimmer clue")
			var mesh := []
			c.paint(mesh)
			t.check(mesh.size()>75,"the four white and violet bodies are drawn")
		if t.check(await until(HZ,func():return not hits.is_empty()),"the living bolt touched the target"):
			await Kit.steps(self,HZ/3)
			t.check(hits.size()==1 and hits[0].h.kind=="blunt" and hits[0].h.momentum()<=cap+0.001 and notes.get("pressure")==f.get_instance_id(),"the three false bodies cannot add wounds")
	await Kit.close(self,m)


func test_light_reveals_the_false_paths_without_erasing_the_real_one() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.71,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.pictures.size()==3 and c.thrown.size()==1,"four paths"):
		var p: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		var at: Vector3 = c.pictures[0].at
		c.lit_segment(at-UP*0.3,at+UP*0.3,0.087,null)
		t.check(notes.has("revealed") and c.pictures.is_empty() and c.offsets.is_empty() and p.in_flight(),"Light removes only the lies")
		t.check(await until(HZ,func():return not hits.is_empty()) and hits.size()==1,"the surviving orb still pushes the rival")
	await Kit.close(self,m)


func test_space_swallows_the_live_one_and_the_silent_orbs_pass() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.07,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1 and c.pictures.size()==3,"real and false members"):
		var p: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		var start: Vector3 = c.pictures[0].at
		pairs_of(m).touch("space","pulse",p.pos)
		t.check(notes.has("swallowed") and not p.in_flight(),"the real one is gone")
		await Kit.steps(self,3)
		t.check(c.pictures.size()==3 and start.distance_to(c.pictures[0].at)>0.18,"the silent paths stay in flight")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not notes.has("pressure"),"the images have no damage path")
	await Kit.close(self,m)


func test_only_the_humming_rune_owns_a_trigger() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.0,5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)
	f.teleport(at+Vector3.BACK*4.4,true)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"rune",at)
	if windy_paid(c,ID,"rune") and t.check(c.offsets.size()==3 and not c.trap.is_empty(),"one live rune"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		var far := Vector3.ZERO
		for delta: Vector3 in c.offsets:
			if delta.length()>far.length():
				far = delta
		t.check(far.length()>float(c.trap.r),"a false rune outside the real catchment")
		f.teleport(at+far,true)
		await Kit.steps(self,HZ/4)
		t.check(hits.is_empty() and not notes.has("sprung"),"no accidental trigger at the distant copy")
		f.teleport(at,true)
		t.check(await until(HZ,func():return notes.has("sprung") and not hits.is_empty()) and hits.size()==1,"the true step spends exactly one rune")
	await Kit.close(self,m)
