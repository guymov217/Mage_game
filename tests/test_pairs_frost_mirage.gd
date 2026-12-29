extends "res://tests/dark_floor_kit.gd"
const ID := "frost_mirage"
const ORDER := "ice+illusion"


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
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func test_a_real_ice_band_only_displaces_a_body_across_it() -> void:
	var m := await lab_match(BOOK[ID])
	# The image shifts toward -Z. Keep both sight lines clear of the courtyard columns.
	await lane(m,6.71,-5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var a := foot_of(f).lerp(foot_of(me),0.5)
	var c := await cast_pair(m,BOOK[ID],"bolt",a)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return is_instance_valid(c) and not c.patches.is_empty()),"the stone impact left real frost"):
		await Kit.steps(self,15)
		var from := f.torso.global_position
		var actual := me.torso.global_position
		var offset: Vector3 = c.reflection(me,from)
		t.check(offset.is_finite() and (offset-actual).slide(UP).length()>0.29 and offset.y>actual.y,"shifted across the frost")
		t.check(not c.reflection(me,actual+Vector3.FORWARD*2.12).is_finite(),"the sidestep reveals the original")
		t.check(me.torso.global_position==actual and not c.ice.cells.is_empty(),"no collision moved for the trick")
	await Kit.close(self,m)


func test_light_clears_the_optics_but_does_not_steal_the_ice() -> void:
	var m := await lab_match(BOOK[ID])
	# The image shifts toward -Z. Keep both sight lines clear of the courtyard columns.
	await lane(m,6.71,-5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",foot_of(f).lerp(foot_of(me),0.5))
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return is_instance_valid(c) and not c.patches.is_empty()),"a visible band"):
		await Kit.steps(self,14)
		var a := f.torso.global_position
		t.check(c.reflection(me,a).is_finite(),"the ray would cross frost")
		c.lit_segment(a,me.torso.global_position,0.11,null)
		t.check(c.told.has("straight") and not c.reflection(me,a).is_finite() and c.enrolled.is_empty(),"the false image has gone")
		t.check(not c.ice.cells.is_empty(),"only the image went")
	await Kit.close(self,m)


func test_real_fire_erases_the_shard_before_it_can_leave_a_lens() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.76,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"a solid triangular shard"):
		var notes: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		t.check(p.kind=="stab" and p.heat<0.0 and is_equal_approx(p.mass_kg,0.4),"ice body")
		pairs_of(m).touch("fire","bolt",p.pos)
		await Kit.steps(self,HZ)
		t.check(notes.has("melted") and not notes.has("sheet") and not notes.has("pressure"),"no afterimage on the other side of a melt")
	await Kit.close(self,m)


func test_the_imbued_lens_leaves_no_target_hook_after_retirement() -> void:
	var m := await lab_match(BOOK[ID])
	# The image shifts toward -Z. Keep both sight lines clear of the courtyard columns.
	await lane(m,5.8,-5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position)
	if windy_paid(c,ID,"imbue"):
		await Kit.steps(self,3)
		t.check(c.reflection(me,f.torso.global_position).is_finite() and me.has_meta(&"ord_shadow_echo"),"the viewer sees the displaced caster")
		c.retire()
		t.check(not me.has_meta(&"ord_shadow_echo") and c.enrolled.is_empty(),"no claims on the live wizard")
	await Kit.close(self,m)


func test_a_fire_contact_during_nova_growth_cancels_only_the_hit_source() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.23,5.0)
	var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"nova") and t.check(c.patches.size()>2,"separate growing patches"):
		var first: Dictionary = c.patches[0]
		var opposite: Dictionary = c.patches[c.patches.size()/2]
		t.check(not first.stream.is_empty() and not first.stream.todo.is_empty(),"a live growth queue")
		pairs_of(m).touch("fire","bolt",first.at)
		t.check(not c.ice.pours.any(func(p):return is_same(p,first.stream)),"the burned queue can no longer refill cells")
		t.check(c.ice.pours.any(func(p):return is_same(p,opposite.stream)),"the far side keeps growing")
	await Kit.close(self,m)
