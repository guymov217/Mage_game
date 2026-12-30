extends "res://tests/dark_floor_kit.gd"
const ID := "standing_wave"
const ORDER := "sound+levitation"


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
		t.eq(offer.call(),"rune","ground crossing")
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


func _reflector(m: DuelMatch,f: Fighter,offset: float) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.26,2.84,2.11)
	var b := Breakable.make(m.court,"ac_low_wall","stone",foot_of(f)+Vector3.RIGHT*offset,0.0,shape,UP*1.42,[],{},false)
	b.has_chunk_model = false
	return b


func _piece(m: DuelMatch,at: Vector3) -> Breakable.Piece:
	var p := Breakable.Piece.new()
	p.mass = 0.76
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.collision_mask = VoxelPart.LAYER_WORLD
	var box := BoxShape3D.new()
	box.size = Vector3(0.13,0.13,0.13)
	var shape := CollisionShape3D.new()
	shape.shape = box
	p.add_child(shape)
	p.position = m.court.to_local(at)
	m.court.add_child(p)
	p.still = 1.1
	p.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	p.freeze = true
	p.set_physics_process(false)
	p.set_meta(&"kind","wood")
	Debris.count(p)
	return p


func test_reflection_holds_real_loose_matter_and_a_body_without_mutating_gravity() -> void:
	var m := await duel()
	await lane(m,5.72,5.0)
	var f := m.wizard(1).f
	var wall := _reflector(m,f,2.64)
	var y := f.torso.global_position.y
	var piece := _piece(m,foot_of(f)+Vector3.RIGHT*0.97+Vector3.UP*0.089)
	var claimed := _piece(m,foot_of(f)+Vector3.RIGHT*1.79+Vector3.UP*0.089)
	claimed.set_meta(&"ord_woken_prop",true)
	var hits := gravity_hits(m,f,ORDER)
	var gravity := piece.gravity_scale
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("node")),"standing wave from a real wall"):
			var q: Dictionary = c.nodes[f.get_instance_id()]
			t.check(q.wall.rid==wall.get_rid() and piece.has_meta(&"ord_wave_debris") and not claimed.has_meta(&"ord_wave_debris"),"only a free chip enters the wave")
			if t.check(await until(HZ,func():return f.torso.global_position.y>y+0.62 and piece.global_position.y>0.89),"body and chip both rise"):
				t.check((f.torso.global_position-q.at).slide(UP).length()<0.39 and hits.size()==1 and not notes.has("staggered"),"node holds instead of a second stagger")
				wall.away()
				await Kit.steps(self,6)
				t.check(notes.has("lost_wall") and not f.has_meta(&"ord_standing_wave") and not piece.has_meta(&"ord_wave_debris"),"removing the actual reflector releases both")
				t.check(is_equal_approx(piece.gravity_scale,gravity) and not piece.freeze and claimed.freeze,"gravity retained, foreign piece untouched")
	await Kit.close(self,m)


func test_open_space_allows_sideways_drift_until_gravity_returns() -> void:
	var m := await duel()
	await lane(m,5.22,5.0)
	var f := m.wizard(1).f
	var y := f.torso.global_position.y
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("drift")),"unreflected wave"):
			t.check(not notes.has("node") and not notes.has("debris"),"no invisible support")
			await Kit.steps(self,HZ/2)
			t.check(f.torso.global_position.y>y+0.12,"gentle lift")
			pairs_of(m).touch("gravity","blunt",f.torso.global_position)
			t.check(notes.has("grounded") and not f.has_meta(&"ord_standing_wave"),"gravity cuts open-air support")
	await Kit.close(self,m)


func test_drawing_back_toward_the_caster_escapes_without_canceling_the_stroke() -> void:
	var m := await duel()
	await lane(m,5.83,5.0)
	var f := m.wizard(1).f
	_reflector(m,f,2.42)
	var ci: CasterInput = m.inputs[1]
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("node")),"one real node"):
			aim_at(m,m.wizard(0).f.torso.global_position,1)
			ci.press(ci.wand_hand())
			ci.look(Vector2(24,-11))
			t.check(await until(HZ/2,func():return notes.has("unwound")),"the rival drew toward the source")
			t.check(ci.drawing and not f.has_meta(&"ord_standing_wave"),"their active drawing survived")
			ci.cancel()
	await Kit.close(self,m)


func test_a_held_beam_can_buffet_without_extending_control_and_air_frees_the_node() -> void:
	var m := await duel()
	await lane(m,5.96,5.0)
	var f := m.wizard(1).f
	_reflector(m,f,2.53)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("node")),"first beam contact"):
			var expires: float = RuneTrap._cc_until[f.get_instance_id()]
			t.check(await until(HZ,func():return notes.has("buffeted") and hits.size()>=2),"the held wave still buffets")
			t.check(RuneTrap._cc_until[f.get_instance_id()]==expires and not notes.has("silenced"),"timer never renewed")
			pairs_of(m).touch("air","blunt",f.torso.global_position)
			t.check(notes.has("dispersed") and not f.has_meta(&"ord_standing_wave"),"Air collapsed the wave")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)
