extends "res://tests/dark_floor_kit.gd"
const ID := "heat_double"
const ORDER := "fire+illusion"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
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
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_the_real_projectile_can_be_turned_by_water() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.46,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one physical missile"):
		var notes: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		var old := p.vel.normalized()
		pairs_of(m).touch("water","bolt",p.pos)
		t.check(notes.has("deflected") and old.dot(p.vel.normalized())<0.81,"real trajectory turned")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not notes.has("pressure"),"the original aim cannot still wound him")
	await Kit.close(self,m)


func test_the_foe_keeps_their_shadow_and_an_actual_flame_drives_the_offset_image() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.48,5.0)
	var f := m.wizard(1).f
	var owner := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("double")),"the real flame caught"):
			var q: Dictionary = c.echoes[f.get_instance_id()]
			var seek := preload("res://scripts/duel/pairs/shadow_twin.gd")
			var at := f.torso.global_position
			var eye := owner.torso.global_position
			t.check(c._burning(q.ember) and f==q.image._caster,"a burning rival in his own robe")
			t.check(q.image.find_children("*","CollisionObject3D",true,false).is_empty() and not is_instance_valid(q.image._light),"a harmless shadowless silhouette")
			t.check(seek.offer(owner,f,eye,at,0)==q.at and seek.offer(owner,f,eye,at,1)==at,"one seeker follows the heat, the next sees through it")
			await Kit.steps(self,5)
			# physics_frame fires before the cast updates the image. Compare
			# both transforms after this tick's physics callbacks have run.
			await get_tree().process_frame
			t.check(not at.is_equal_approx(f.torso.global_position),"the real torso recoiled")
			t.check(q.image.global_position.is_equal_approx(f.torso.global_position+q.offset) and absf(q.offset.length()-Tuning.f("combo.fire_illusion.offset_m"))<0.01,"the offset follows real recoil")
			pairs_of(m).touch("water","bolt",q.ember.p.to_global(q.ember.lp))
			t.check(notes.has("doused") and c.echoes.is_empty() and not f.has_meta(&"ord_shadow_echo"),"cooling removed the false target immediately")
			t.check(hits.size()==1,"the second silhouette never attacks")
	await Kit.close(self,m)


func test_light_reveals_the_heat_without_healing_the_original() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.24,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("double")),"heat double"):
			var q: Dictionary = c.echoes[f.get_instance_id()]
			pairs_of(m).touch("light","flash",q.at)
			t.check(notes.has("dispelled") and c.echoes.is_empty() and c._burning(q.ember),"only the picture went out")
	await Kit.close(self,m)


func test_imbue_borrows_the_wearers_actual_geometry() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.37,5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue") and t.check(c.echoes.has(f.get_instance_id()),"wearer projected"):
		var q: Dictionary = c.echoes[f.get_instance_id()]
		t.check(q.image._caster==f and c.struck.is_empty() and c.embers.is_empty(),"wearing an illusion does not ignite the caster")
		c.retire()
		t.check(not f.has_meta(&"ord_shadow_echo"),"no retired reflection")
	await Kit.close(self,m)


func test_a_heat_image_expires_when_the_burn_clock_runs_out() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("double")),"one heat double"):
			await Kit.steps(self,2*HZ)
			t.check(notes.has("dispelled") and not f.has_meta(&"ord_shadow_echo"),"the afterimage cannot outlast the flame")
	await Kit.close(self,m)
