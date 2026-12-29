extends "res://tests/dark_floor_kit.gd"
const ID := "fleeing_cut"
const ORDER := "blades+illusion"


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
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func test_a_real_cut_sheds_the_wounded_target_along_the_sweep() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.28,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("runner")),"a confirmed cut"):
			var q: Dictionary = c.echoes[f.get_instance_id()]
			t.check(q.image._caster==f and q.limb.fighter==f and q.image.find_children("*","CollisionObject3D",true,false).is_empty(),"copied the wounded rival without a hitbox")
			await Kit.steps(self,roundi(HZ*0.31))
			t.check((q.at-q.start).dot(marks.sweep)>0.36 and q.image.global_position==q.at,"the phantom moved along the paid sweep")
			t.check(hits.size()==1 and hits[0].h.kind=="cut","the copy cannot add an attack")
	await Kit.close(self,m)


func test_guidance_splits_on_the_moving_copy_and_light_restores_the_truth() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.3,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("runner")),"a real pursuit target"):
			await Kit.steps(self,13)
			var start := m.wizard(0).f.torso.global_position
			var real := f.torso.global_position
			var hook := preload("res://scripts/duel/pairs/shadow_twin.gd")
			var copy := hook.offer(null,f,start,real,2)
			t.check(copy.distance_to(real)>0.1 and hook.offer(null,f,start,real,3)==real,"pursuers split between live targets")
			pairs_of(m).touch("light","bolt",copy)
			t.check(c.runners.is_empty() and hook.offer(null,f,start,real,2)==real and not f.has_meta(hook.KEY),"light cleared the real guidance claim")
	await Kit.close(self,m)


func test_a_blunted_crescent_cannot_leave_a_phantom() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.7,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one physical edge"):
		var p: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		var before := p.vel
		pairs_of(m).touch("earth","bolt",p.pos)
		t.check(notes.has("blunted") and p.vel.angle_to(before)>0.33 and p.vel.length()<before.length(),"Earth bent this edge")
		await Kit.steps(self,HZ)
		t.check(not notes.has("runner") and not notes.has("pressure"),"no false cut at the predicted point")
	await Kit.close(self,m)


func test_retiring_a_running_cut_does_not_own_the_rival() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.36,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("runner")),"a running copy"):
			var image: Node3D = c.runners[0].image
			c.retire()
			t.check(not f.has_meta(&"ord_shadow_echo") and image.is_queued_for_deletion() and c.runners.is_empty(),"the false body left before the next pursuit")
	await Kit.close(self,m)


func test_nova_during_the_aimed_spell_pass_window() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,1.91,5.0)
	var f := m.wizard(1).f
	var dodge := DuelDodge.of_fighter(f)
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova") and t.check(dodge!=null,"opponent has a dodge"):
		var marks: Dictionary = c.told
		dodge.pass_until = dodge.clock+Tuning.f("defense.dodge_iframes_s")
		t.check(DuelDodge.passing(f),"aimed shots would pass")
		t.check(await until(roundi(HZ*0.29),func():return marks.has("pressure")) and DuelDodge.passing(f),"the paid ring still reaches a grounded opponent")
	await Kit.close(self,m)
