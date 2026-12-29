extends "res://tests/dark_floor_kit.gd"
const ID := "borrowed_scars"
const ORDER := "life+illusion"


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


func test_an_allied_wound_moves_visually_without_a_stitch() -> void:
	var m := await duel()
	await lane(m,6.08,5.0)
	var f := m.wizard(1).f
	for body: Fighter in [f,m.wizard(0).f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	var p := f.torso
	var index := p.alive.find(1)
	if t.check(index>=0,"a live cell"):
		p.remove_voxels([index],false)
		p.bleed = 1.6
		p.open_wound(p.local_of(index),UP,false)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("swapped")),"a friendly veil"):
				var q: Dictionary = c.echoes[f.get_instance_id()]
				t.check(q.mask.any(func(item):return item.p==p and item.i==index),"the actual missing cell gets a skin")
				t.check(p.alive[index]==0 and p.bleed>0.0 and hits.is_empty() and not notes.has("paid_off"),"unhealed and unhurt by the seed")
				pairs_of(m).touch("light","flash",q.at)
				t.check(c.echoes.is_empty() and q.covered.is_empty() and not f.has_meta(&"ord_shadow_echo") and p.alive[index]==0,"Light removes only presentation")
	await Kit.close(self,m)


func test_the_wounded_image_moves_and_attracts_an_actual_aim_query() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	var eye := m.wizard(0).f.torso.global_position
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("swapped") and not hits.is_empty()),"hostile impact leaves a wound and image"):
			var q: Dictionary = c.echoes[f.get_instance_id()]
			var a: Vector3 = q.at
			t.check(q.image._caster==f and q.image.find_children("*","CollisionObject3D",true,false).is_empty(),"the exact equipment without another hurt box")
			await Kit.steps(self,HZ/4)
			var seeker := preload("res://scripts/duel/pairs/shadow_twin.gd")
			t.check(a.distance_to(q.at)>0.045 and seeker.offer(m.wizard(0).f,f,eye,f.torso.global_position,0)==q.at,"the moving image can divert pursuit")
			t.check(hits.size()==1 and hits[0].h.momentum()<=c.budget+0.001,"the image cannot hit anyone")
	await Kit.close(self,m)


func test_fire_destroys_the_actual_seed_before_a_swap() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.86,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"live seed"):
		var p: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		pairs_of(m).touch("fire","burn",p.pos)
		await Kit.steps(self,HZ)
		t.check(not p.in_flight() and hits.is_empty() and notes.has("deflected") and not notes.has("swapped"),"no late seed contact")
	await Kit.close(self,m)


func test_the_sapling_holds_a_prone_copy_until_cleanup() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.33,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"raise",foot_of(f)-Vector3.RIGHT*1.61)
	if windy_paid(c,ID,"raise"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("swapped")),"sapling opened"):
			var q: Dictionary = c.echoes[me.get_instance_id()]
			t.check(q.prone and q.image._caster==me and absf(q.image.global_basis.y.dot(UP))<0.15,"the owner lies beneath the sprout")
			c.retire()
			t.check(c.echoes.is_empty() and not me.has_meta(&"ord_shadow_echo"),"the real caster is restored")
	await Kit.close(self,m)
