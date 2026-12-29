extends "res://tests/dark_floor_kit.gd"
const ID := "glass_double"
const ORDER := "arcane+illusion"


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


func test_a_still_pose_blocks_one_real_shot_then_the_lane_opens() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.29,5.0)
	var f := m.wizard(1).f
	var owner := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(2*HZ,func():return notes.has("shell")),"the landed blow left a shell"):
			var copy: Dictionary = c.echoes[f.get_instance_id()]
			var at: Vector3 = copy.at
			t.check(copy.image._caster==f and copy.image.still and c in m.court.solid.blade_walls,"a guarded freeze frame of the actual victim")
			await Kit.steps(self,HZ/4)
			t.check(f.torso.global_position.distance_to(at)>0.14 and copy.image.global_position==at,"only the real body moved")
			t.check(hits.size()==1 and hits[0].h.kind=="blunt" and hits[0].h.momentum()<=cap+0.001,"one bounded blunt blow")
			var d: Vector3 = c.flat_aim().cross(UP)
			# Shoot through the same upper pane twice. The moving victim or
			# wand can still cross the old chest line. Stay well inside the
			# 0.376 x 0.774 m half extents of the actual glass collision.
			var pane: Vector3 = at-c.flat_aim()*0.24+Vector3.UP*0.56
			var a := pane+d*1.25
			var b := pane-d*1.51
			var first := SpellPhysics.bolt({"cast":367221,"school":"earth","from":a,"to":b,"caster":owner,"size":1,"charge":0.41,"draw":false,"speed":29.0,"J":1.1})
			if t.check(first!=null and await until(HZ/3,func():return notes.has("blocked_shot")),"the cheap spell paid for the opening"):
				t.check(notes.blocked_shot==first.cast and first.outcome=="blocked" and not first.in_flight(),"the first projectile is physically gone")
				t.check(c.echoes.is_empty() and c.shell_hp==0.0 and c not in m.court.solid.blade_walls,"the shield unregisters immediately")
				var second := SpellPhysics.bolt({"cast":367222,"school":"earth","from":a,"to":b,"caster":owner,"size":1,"charge":0.74,"draw":false,"speed":29.0,"J":7.5})
				t.check(second!=null and await until(HZ/4,func():return (second.pos-at).dot(d)<-0.27) and second.outcome!="blocked","the same path opens to a second shot")
				if second!=null:
					print("GLASS_CROSS ",second.cast," ",second.outcome," ",(second.pos-pane).dot(d))
	await Kit.close(self,m)


func test_friendly_cast_leaves_only_a_protective_copy() -> void:
	var m := await duel()
	await lane(m,6.53,5.0)
	var f := m.wizard(1).f
	for body: Fighter in [f,m.wizard(0).f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("shell")),"a teammate gets their own double"):
			t.check(notes.double==f.get_instance_id() and hits.is_empty() and c.struck.is_empty() and not notes.has("paid_off"),"no friendly wound or push")
			pairs_of(m).touch("light","flash",notes.shell)
			t.check(notes.has("revealed") and not f.has_meta(&"ord_shadow_echo") and c not in m.court.solid.blade_walls,"Light reopens the real aim line")
	await Kit.close(self,m)


func test_space_takes_the_raised_statue_without_a_late_reply() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.63,5.0)
	var f := m.wizard(1).f
	var self_f := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"raise",foot_of(f)-Vector3.RIGHT*1.5)
	if windy_paid(c,ID,"raise") and t.check(c.told.has("shell"),"the statue stands before the field arms"):
		var notes: Dictionary = c.told
		t.check(notes.double==self_f.get_instance_id() and c.sites.size()==1,"raised in the caster's pose")
		pairs_of(m).touch("space","pulse",notes.shell)
		t.check(c.echoes.is_empty() and c.sites.is_empty() and c not in m.court.solid.blade_walls,"Space breaks the shell and field")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not notes.has("pressure"),"no stale field after the counter")
	await Kit.close(self,m)


func test_a_room_reset_releases_the_actual_shell_owner() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.17,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("shell")),"real shell"):
			c.retire()
			t.check(c.echoes.is_empty() and c not in m.court.solid.blade_walls and not f.has_meta(&"ord_shadow_echo"),"no stale interception or false targeting")
	await Kit.close(self,m)
