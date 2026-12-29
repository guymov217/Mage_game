extends "res://tests/dark_floor_kit.gd"
const ID := "thunderclap"
const ORDER := "fire+sound"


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


func _furniture(m: DuelMatch,point: Vector3,kind := "wood") -> Breakable:
	var box := BoxShape3D.new()
	box.size = Vector3(0.23,0.89,0.27)
	var b := Breakable.make(m.court,"ac_low_wall",kind,point,0.0,box,UP*0.51,[],{},false,0.62)
	b.has_chunk_model = false
	return b


func test_clap_snuffs_near_fuel_shatters_glass_then_ignites_the_actual_victim() -> void:
	var m := await lab_match(BOOK[ID])
	# The former z=5.0 put the pane near the z=3.5 column.
	await lane(m,6.31,5.93)
	var f := m.wizard(1).f
	var wood := _furniture(m,foot_of(f)+Vector3.BACK*1.11)
	var glass := _furniture(m,foot_of(f)+Vector3.FORWARD*1.17,"glass")
	var far := _furniture(m,foot_of(m.wizard(0).f)+Vector3.BACK*1.25)
	# Confirm the pane was not behind the courtyard column before firing.
	var centre := glass.global_position+UP*0.51
	var ray := PhysicsRayQueryParameters3D.create(f.torso.global_position,centre,VoxelPart.LAYER_WORLD|Breakable.LAYER_RUBBLE)
	var seen := f.get_world_3d().direct_space_state.intersect_ray(ray)
	t.check(not seen.is_empty() and SolidPieces.breakable_of(seen.collider)==glass,"the nearby pane faces the clap")
	for b: Breakable in [wood,far]:
		m.court.matter.contact_prop(b,b.global_position+UP*0.51,"fire",null,1.0)
	t.check(m.court.matter.prop_state(wood).burning and m.court.matter.prop_state(far).burning,"two genuine burning props")
	var f_id := f.get_instance_id()
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("clap")),"a landing clap"):
			t.check(notes.has("brittle") and (not is_instance_valid(glass) or glass.broken),"thin glass is gone")
			t.check(not m.court.matter.prop_state(wood).burning and m.court.matter.prop_state(far).burning,"local pressure only")
			t.check(notes.get("lit")==f_id and notes.get("pressure")==f_id,"the target catches after the other flames go out")
			await Kit.steps(self,6)
			t.check(hits.size()==1,"no second blast on the primary target")
	await Kit.close(self,m)


func test_nova_trades_stagger_for_one_owned_silence_and_clears_the_caster() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,2.24,5.0)
	var f := m.wizard(1).f
	var p := m.wizard(0).f.torso
	Fire.add_spot(p,"fire",2.4,p.global_position)
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		t.check(notes.has("out_skin") and not p.spots.any(func(q):return q.kind=="fire"),"the wearer's own flame went out")
		if t.check(notes.has("silenced") and RuneTrap.has_status(f,"silenced"),"one actual silence"):
			t.check(not notes.has("staggered") and not RuneTrap.claim_control(f,0.1),"silence already spent the control window")
			pairs_of(m).touch("air","bolt",f.torso.global_position)
			t.check(notes.has("quieted") and not RuneTrap.has_status(f,"silenced"),"air frees the voice")
	await Kit.close(self,m)


func test_air_cancels_the_clap_without_deleting_the_fireball() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.31,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one real fireball"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("air","bolt",c.thrown[0].pos)
		if t.check(await until(HZ,func():return notes.has("pressure")),"the direct fire still arrives"):
			t.check(notes.has("dispersed") and not notes.has("staggered") and not notes.has("clap"),"the air counter removed the pressure effect")
	await Kit.close(self,m)


func test_a_physical_fire_shot_triggers_the_clapping_curtain() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.44,5.0)
	var f := m.wizard(1).f
	var at := foot_of(f).lerp(foot_of(m.wizard(0).f),0.53)
	var c := await cast_pair(m,BOOK[ID],"wall",at)
	if windy_paid(c,ID,"wall") and t.check(not c.sites.is_empty(),"standing fire curtain"):
		var q: Dictionary = c.sites[c.sites.size()/2]
		var notes: Dictionary = c.told
		var shot := m.court.solid.spawn({"mat":"stone_pebble","school":"fire","kind":"blunt","form":"bolt",
			"size_m":0.106,"mass_kg":0.48,"g":0.0,"pos":q.at+UP*0.82+Vector3.RIGHT*1.24,"vel":Vector3.LEFT*13.1,"caster":f})
		if t.check(await until(HZ,func():return notes.has("snuffed_shot")),"a shot crossed the curtain"):
			t.check(notes.snuffed_shot==shot.id and not shot.in_flight() and notes.has("clap"),"the shot was consumed by a single clap")
	await Kit.close(self,m)
