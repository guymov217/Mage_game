extends "res://tests/dark_floor_kit.gd"
const ID := "pyrite_floor"
const ORDER := "alchemy+illusion"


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


func test_only_real_pyrite_catches_the_lightning_chain() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,10.1,5.0)
	var target := foot_of(m.wizard(1).f)+Vector3.LEFT*4.6
	var c := await cast_pair(m,BOOK[ID],"bolt",target)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("mirages")),"one real brass floor"):
			var q: Dictionary = c.fields[0]
			var sinks: Array = c.pyrite_sinks()
			t.check(sinks.size()==1 and q.images.size()==Tuning.i("combo.fools_gold.decoys"),"one eligible sink among three false neighbours")
			var a: Vector3 = sinks[0].at+Vector3.UP*3.05
			var wire := preload("res://scripts/duel/pairs/arc_path.gd")
			var path := wire.shoot(c,a,Vector3(0.044,-1.0,0.0).normalized(),4.2,true)
			t.check(path.size()==1 and path[0].kind=="grounded" and notes.get("sank")==sinks[0].at and notes.has("bent"),"an off-centre arc bends and dies in a single segment")
			if not q.images.is_empty():
				var ghost: Vector3 = q.images[0]+Vector3.UP*0.09
				var gate := preload("res://scripts/duel/pairs/ground_arc.gd")
				t.check(not gate.stop(m.court,ghost+Vector3.UP*2.0,ghost).is_finite(),"a painted tile never intercepts a ray")
				pairs_of(m).touch("light","flash",ghost)
				t.check(c.exposed and q.images.is_empty() and c.pyrite_sinks().size()==1,"Light leaves the real surface")
			pairs_of(m).alchemy_contact(sinks[0].at)
			t.check(c.pyrite_sinks().is_empty() and notes.has("undone"),"reversed alchemy opens the line again")
	await Kit.close(self,m)


func test_an_actual_step_owns_one_hop_and_one_body_hit() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.4,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("sparks")),"a boot crossed the brass seam"):
			await Kit.steps(self,11)
			t.check(notes.get("sparks")==f.get_instance_id() and notes.get("hop") in RuneTrap.shins_of(f),"one physical shin takes the dry kick")
			t.check(hits.size()==1 and notes.has("sprung"),"sparks add no second paid wound")
			var a: Vector3 = c.fields[0].at+Vector3.UP*0.09
			pairs_of(m).touch("earth","blunt",a,11.7)
			t.check(notes.get("scrape")==a,"a later floor strike throws sparks")
	await Kit.close(self,m)
	var wet := await lab_match(BOOK[ID])
	await lane(wet,6.21,5.0)
	var other := wet.wizard(1).f
	var second := await cast_pair(wet,BOOK[ID],"rune",foot_of(other))
	if windy_paid(second,ID,"rune"):
		var logbook: Dictionary = second.told
		Matter.current.wet_part(other.torso,1.0)
		t.check(await until(HZ*2,func():return logbook.has("damp")) and logbook.has("pressure") and not logbook.has("hop") and not logbook.has("ember"),"wet cloth keeps the real hit but avoids the hot-foot hop")
	await Kit.close(self,wet)


func test_surviving_greave_turns_wholly_brittle_and_releases() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.5,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("pyrite")),"a surviving shin was stamped"):
			var q: Dictionary = c.patina.claims[0]
			if t.check(not q.gear.is_empty() and q.whole,"one actual greave"):
				var plate: Dictionary = q.gear.ad
				t.check(q.cells.size()==plate.alive and plate.pyrite_cells.size()>0,"whole surviving piece was taken")
				c.retire()
				t.check(not plate.has("pyrite_cells") and not plate.has("forge_owner") and not q.p.has_meta(&"ord_fools_gold"),"no cell lease left behind")
	await Kit.close(self,m)


func test_a_deflected_low_bead_misses_its_first_mark() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,9.7,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"a single low bead"):
		var notes: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		pairs_of(m).alchemy_contact(p.pos)
		t.check(before.angle_to(p.vel)>0.2 and notes.has("deflected"),"reverse Alchemy changes a real flight direction")
		await Kit.steps(self,HZ)
		t.check(not notes.has("pressure"),"the old aim point receives no phantom blow")
	await Kit.close(self,m)
