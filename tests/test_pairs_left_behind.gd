extends "res://tests/dark_floor_kit.gd"
const ID := "left_behind"
const ORDER := "earth+illusion"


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


func test_the_real_projectile_can_be_turned_by_air() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.46,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one physical missile"):
		var notes: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		var old := p.vel.normalized()
		pairs_of(m).touch("air","bolt",p.pos)
		t.check(notes.has("diverted") and old.dot(p.vel.normalized())<0.81,"real trajectory turned")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not notes.has("pressure"),"the original aim cannot still wound him")
	await Kit.close(self,m)


func test_the_hit_leaves_a_dusty_pose_at_the_old_position() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.23,5.0)
	var f := m.wizard(1).f
	var owner := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ,func():return notes.has("abandoned")),"separation began"):
			var q: Dictionary = c.echoes[f.get_instance_id()]
			var at: Vector3 = q.image.global_position
			var seek := preload("res://scripts/duel/pairs/shadow_twin.gd")
			t.check(q.image.still and q.image._caster==f and at.is_equal_approx(notes.abandoned),"the exact victim and impact frame")
			t.check(q.image.find_children("*","CollisionObject3D",true,false).is_empty(),"no second body")
			await Kit.steps(self,HZ/4)
			var now := f.torso.global_position
			t.check(at.distance_to(now)>0.14 and q.image.global_position==at,"only the physical fighter was pushed back")
			t.check(hits.size()==1 and is_equal_approx(hits[0].h.mass_kg,float(Grammar.element("earth").mass)) and hits[0].h.momentum()<=cap+0.001,"full stone mass at bounded speed")
			var eye := owner.torso.global_position
			t.check(seek.offer(owner,f,eye,now,0)==at and seek.offer(owner,f,eye,now,1)==now,"the false position attracts a pursuing attack")
			pairs_of(m).touch("light","flash",at)
			t.check(seek.offer(owner,f,eye,now,0)==now and not f.has_meta(&"ord_shadow_echo"),"Light restores the real line")
	await Kit.close(self,m)


func test_burst_leaves_the_caster_and_steps_away_on_clear_floor() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,2.61,5.0)
	var f := m.wizard(1).f
	var caster := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"burst",f.torso.global_position)
	if windy_paid(c,ID,"burst") and t.check(c.echoes.has(caster.get_instance_id()),"the caster's own decoy"):
		var q: Dictionary = c.echoes[caster.get_instance_id()]
		t.check(q.image._caster==caster and c.echoes.size()==1,"only the wearer's kit")
		await Kit.steps(self,HZ/4)
		t.check(c.told.has("stepped") and caster.torso.global_position.distance_to(q.at)>0.071 and hits.size()==1,"a real retreat while the fan strikes the rival")
	await Kit.close(self,m)


func test_a_raised_pillar_uses_a_real_wall_slot() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.2,5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)-Vector3.RIGHT*1.09
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("solid")),"one raised pillar"):
			t.check(is_instance_valid(c.claim) and c.slab.masonry and c.slab.collision_layer!=0,"a solid counted pillar")
			t.check(notes.get("gate")==f.get_instance_id() and c.echoes.has(f.get_instance_id()),"the crossing leaves one abandoned pose")
			c.slab.away()
			await Kit.steps(self,4)
			t.check(not is_instance_valid(c.slab) and not is_instance_valid(c.claim),"no surviving slab after destruction")
	await Kit.close(self,m)


func test_the_last_image_releases_pursuit_on_timeout() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.84,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("double")),"a target image"):
			await Kit.steps(self,3*HZ)
			t.check(notes.has("dispelled") and not f.has_meta(&"ord_shadow_echo"),"the false aim cannot survive its owner")
	await Kit.close(self,m)
