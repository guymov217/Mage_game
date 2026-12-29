extends "res://tests/dark_floor_kit.gd"
const ID := "delusion"
const ORDER := "psychic+illusion"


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
	await _friend_immune()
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


func _friend_immune() -> void:
	var m := await duel()
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	for body: Fighter in [f,m.wizard(0).f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not f.has_meta(&"ord_delusion"),"a teammate sees no double")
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


func test_only_the_struck_observer_gets_the_copy_and_the_false_aim() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.79,5.0)
	var f := m.wizard(1).f
	var owner := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("private_view") and not hits.is_empty()),"one actual brow hit"):
			var q: Dictionary = c.viewers[f.get_instance_id()]
			t.check(hits.size()==1 and hits[0].part==f.head and q.image._caster==owner,"the second caster is a copy of the attacker")
			for slot in 8:
				t.eq((MagisterCam.view_mask(slot)&int(q.layer))!=0,slot==f.slot,"only the affected camera sees the model")
			await Kit.steps(self,2)
			t.check(q.image.sign_mesh.layers==q.layer and q.image.sign_mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"the fake stroke is private too")
			for row: Dictionary in q.image._pieces.values():
				t.eq(row.image.layers,q.layer,"gear does not leak onto the shared layer")
			var guide := preload("res://scripts/duel/pairs/shadow_twin.gd")
			var eye := f.torso.global_position
			var real := owner.torso.global_position
			t.eq(guide.offer(f,owner,eye,real,2),q.at,"the affected observer follows the false caster")
			t.eq(guide.offer(null,owner,eye,real,2),real,"a bystander sees the actual caster")
			t.eq(guide.offer(f,f,eye,eye,2),eye,"no redirection against a different target")
	await Kit.close(self,m)


func test_another_hit_keeps_the_false_view_until_light_dismisses_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.73,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("private_view")),"a false caster was seen"):
			var h := HitEvent.new()
			h.school = "earth"
			h.kind = "blunt"
			h.caster_id = 0
			h.velocity = Vector3.RIGHT*7.3
			h.mass_kg = 0.68
			HitQueue.current.push(h,f,f.torso,4.96,f.torso.global_position,88191,Vector3.RIGHT)
			m.court.hits.drain()
			await Kit.steps(self,3)
			t.check(f.has_meta(&"ord_delusion") and c.viewers.size()==1,"a separate blow does not clear the image")
			pairs_of(m).touch("light","flash",f.head.global_position)
			t.check(c.viewers.is_empty() and not f.has_meta(&"ord_delusion") and marks.has("dispelled"),"Light releases just this victim")
	await Kit.close(self,m)


func test_turning_away_or_deflecting_the_lens_prevents_the_brow_hit() -> void:
	for shine: bool in [false,true]:
		var m := await duel()
		await lane(m,8.5,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one visible lens"):
			var marks: Dictionary = c.told
			if shine:
				pairs_of(m).touch("light","flash",c.thrown[0].pos)
			else:
				aim_at(m,f.torso.global_position+Vector3.RIGHT*5.0,1)
			await Kit.steps(self,HZ)
			t.check(marks.has("deflected" if shine else "passed") and hits.is_empty() and not f.has_meta(&"ord_delusion"),"no phantom without a real gaze")
		await Kit.close(self,m)


func test_the_image_expires_without_claiming_a_movement_control() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("private_view")),"a living viewer"):
			t.check(RuneTrap.claim_control(f,0.12),"the private view never spent a movement lock")
			t.check(await until(HZ*5,func():return not f.has_meta(&"ord_delusion")),"the seeker returns to the true line on timeout")
	await Kit.close(self,m)


func test_the_private_drawing_tip_and_trail_share_the_victims_camera() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.61,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("private_view")),"one real gaze"):
			await Kit.steps(self,2)
			var q: Dictionary = c.viewers[f.get_instance_id()]
			var sign_: VoxelShape = q.image.sign_mesh
			if t.check(is_instance_valid(sign_) and sign_.matter_count>0 and sign_.light_count>0,"both a stroke and an emissive tip were drawn"):
				for slot in 8:
					var layer := MagisterCam.view_mask(slot)
					t.eq((sign_.layers&layer)!=0,slot==f.slot,"private ink")
					t.eq((sign_.light.layers&layer)!=0,slot==f.slot,"private bright tip")
	await Kit.close(self,m)
