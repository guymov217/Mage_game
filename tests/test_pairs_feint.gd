extends "res://tests/dark_floor_kit.gd"
const ID := "feint"
const ORDER := "illusion+blades"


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
		t.eq(offer.call(),"rune","a noisy runner")
		foe.airborne = true
		t.eq(offer.call(),"","no trap on airborne feet")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func test_light_picks_out_the_single_real_crescent_in_flight() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.66,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1 and c.phantoms.size()==3,"four paths, one physical edge"):
		var p: SolidPieces.Piece = c.thrown[0]
		var at: Vector3 = c.phantoms[1].a
		var before := p.vel
		pairs_of(m).touch("light","bolt",at)
		t.check(c.exposed and c.phantoms.is_empty() and p.vel==before and p.in_flight(),"the three silent paths went away")
		if t.check(await until(2*HZ,func():return not hits.is_empty()),"one real contact"):
			await Kit.steps(self,12)
			t.check(hits.size()==1 and hits[0].h.kind=="cut" and not hits[0].h.can_sever,"one payload cut without a finishing sever")
	await Kit.close(self,m)


func test_earth_changes_the_real_velocity_and_leaves_the_false_paths() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.72,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1 and c.phantoms.size()==3,"the fan appeared"):
		var p: SolidPieces.Piece = c.thrown[0]
		var fake: Vector3 = c.phantoms[0].v
		var real := p.vel
		var marks: Dictionary = c.told
		pairs_of(m).touch("earth","bolt",p.pos)
		t.check(real.angle_to(p.vel)>0.35 and fake==c.phantoms[0].v,"the eye can follow the untouched fakes")
		await Kit.steps(self,HZ)
		t.check(not marks.has("pressure"),"the undisturbed mirages deal no damage")
	await Kit.close(self,m)


func test_a_hidden_rune_whistles_from_the_real_centre() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.28,5.0)
	var f := m.wizard(1).f
	var at := foot_of(f).lerp(foot_of(m.wizard(0).f),0.5)
	var c := await cast_pair(m,BOOK[ID],"rune",at)
	if windy_paid(c,ID,"rune") and t.check(not c.trap.is_empty(),"the real plate"):
		var mark: Vector3 = c.trap.at
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("tone")),"a real whistle cue"):
			t.check((notes.tone-mark).slide(UP).length()<0.01,"only the true plate has a sound source")
			pairs_of(m).touch("light","bolt",mark+c._footprint(0))
			t.check(c.exposed and not c.trap.is_empty(),"light leaves the whistling ring intact")
	await Kit.close(self,m)


func test_copy_armour_is_visual_only_and_removed_without_spending_the_coat() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.72,5.0)
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"imbue") and t.check(c.armour.size()==3,"three copies"):
		var image: Node3D = c.armour[0]
		t.check(image.find_children("*","CollisionObject3D",true,false).is_empty(),"the copy is not a solid weapon")
		pairs_of(m).touch("light","bolt",image.global_position)
		t.check(c.armour.is_empty() and image.is_queued_for_deletion() and c.coat>0.0,"light did not spend the actual counter")
	await Kit.close(self,m)


func test_a_light_behind_cover_cannot_reveal_the_crescents() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.62,5.0)
	var me := m.wizard(0).f
	var d := Vector3.FORWARD
	flue_cover(m.court,me.torso.global_position+d*0.67,Vector3(1.44,1.63,0.17))
	await Kit.steps(self,2)
	var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"nova") and t.check(c.fan.is_finite(),"the paid rings are expanding"):
		var a: Vector3 = c.fan+d*1.23
		t.check(not c.sees(a,c.fan) and a.distance_to(c.fan)<c.spec.radius_m,"cover lies within range")
		pairs_of(m).touch("light","bolt",a)
		t.check(not c.exposed,"the flash cannot reach the rings through stone")
		pairs_of(m).touch("light","bolt",c.fan)
		t.check(c.exposed,"uncovered light leaves the real ring")
	await Kit.close(self,m)
