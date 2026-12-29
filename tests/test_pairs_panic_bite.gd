extends "res://tests/dark_floor_kit.gd"
const ID := "panic_bite"
const ORDER := "beasts+psychic"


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


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.has('bite') and notes.bite.fighter==a and notes.get("pressure",-1)==who),"contact on a live toad")
	await shut(d)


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
		t.eq(offer.call(),"rune","hidden step")
		foe.airborne = true
		t.eq(offer.call(),"","no rune under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")


func test_seen_jaws_only_flip_strafe_and_light_clears_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.82,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("confused")),"direct sight of the bite"):
			var turn := Mind.current(f)
			# Movement is relative to the aiming direction even when the hit rotates the torso.
			var yaw: float = m.wizard(1).face_yaw
			var front := Vector3(sin(yaw),0.0,cos(yaw))
			var side := front.cross(Vector3.UP)
			var input := front+side+Vector3.UP*0.51
			t.check(turn!=null and turn.drive(input).is_equal_approx(input-side*2.0) and not turn.panic_jump(),"forward movement and jumping remain mine")
			pairs_of(m).touch("light","bolt",f.head.global_position)
			t.check(not Mind.owns(c,f) and notes.has("cleared"),"light restores strafe immediately")
	await Kit.close(self,m)


func test_look_away_keeps_control_but_cannot_cancel_the_cut() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.83,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		aim_at(m,f.torso.global_position+Vector3.RIGHT*7.0,1)
		await Kit.steps(self,HZ*2)
		t.check(hits.size()==1 and hits[0].h.kind=="cut" and notes.has("averted") and notes.has("flight"),"one physical cut followed by immediate retreat")
		t.check(not notes.has("confused") and Mind.current(f)==null,"no penalties for an unwitnessed bite")
	await Kit.close(self,m)


func test_frightened_beast_displaces_a_physical_prop_and_cannot_bite_twice() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.28,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("flight")),"animal is now running away"):
			var actor: Node3D = c.pets[0]
			var away: Vector3 = notes.flight
			var origin := actor.global_position
			var debris := Breakable.Piece.new()
			debris.mass = 0.48
			debris.gravity_scale = 0.0
			debris.collision_layer = Breakable.LAYER_RUBBLE
			debris.collision_mask = VoxelPart.LAYER_WORLD
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3.ONE*0.19
			shape.shape = box
			debris.add_child(shape)
			m.court.add_child(debris)
			debris.global_position = origin+away*1.34+Vector3.UP*0.29
			if t.check(await until(HZ/2,func():return notes.has("sent_flying")),"swept hull meets a loose object"):
				await Kit.steps(self,3)
				t.check(notes.sent_flying==debris.get_instance_id() and debris.linear_velocity.dot(away)>0.53,"impulse points along flight")
				if is_instance_valid(actor):
					t.check((actor.global_position-origin).slide(Vector3.UP).normalized().dot(away)>0.99,"no renewed steering")
			await Kit.steps(self,HZ)
			t.eq(hits.size(),1,"the retreat is never another bite")
	await Kit.close(self,m)


func test_psychic_counter_before_the_snap() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.21,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.pets.size()==1,"one physical runner"):
		var notes: Dictionary = c.told
		var pet: Node3D = c.pets[0]
		pairs_of(m).touch("psychic","bolt",pet.global_position+Vector3.UP*0.27)
		await Kit.steps(self,HZ*2)
		t.check(notes.has("scared") and not is_instance_valid(pet) and hits.is_empty() and not notes.has("confused"),"drive it away before contact")
	await Kit.close(self,m)
