extends "res://tests/dark_floor_kit.gd"
const ID := "tuned_wave"
const ORDER := "sound+arcane"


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
		t.eq(offer.call(),"nova","close rush")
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


func _post(m: DuelMatch,at: Vector3,kind := "stone") -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.26,2.81,1.62)
	var b := Breakable.make(m.court,"ac_low_wall",kind,at,0.0,shape,UP*1.405,[],{},false)
	b.has_chunk_model = false
	return b


func test_only_the_first_real_piece_rings_and_ruptures_after_the_warning() -> void:
	var m := await duel()
	await lane(m,7.63,5.0)
	var f := m.wizard(1).f
	var front := _post(m,foot_of(f)+Vector3.LEFT*3.19)
	var back := _post(m,foot_of(f)+Vector3.LEFT*1.91,"glass")
	var id := front.get_instance_id()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("rigid")),"the front met a real object"):
			t.eq(notes.rigid,id,"nearest piece owns the warning")
			t.check(front.has_meta(&"ord_tuned_piece") and not back.has_meta(&"ord_tuned_piece"),"the second object never rings")
			await Kit.steps(self,HZ/4)
			t.check(is_instance_valid(front) and front.collision_layer!=0 and not notes.has("ruptured"),"there is time to leave cover")
			t.check(await until(HZ,func():return notes.has("ruptured")),"delayed rupture")
			await Kit.steps(self,4)
			t.check(not is_instance_valid(front) and notes.burst_piece==id and is_instance_valid(back) and back.collision_layer!=0,"one real obstruction gone, glass behind it remains")
	await Kit.close(self,m)


func test_air_space_or_losing_the_surface_does_not_transfer_the_timer() -> void:
	for counter: String in ["air","space","remove"]:
		var m := await duel()
		await lane(m,7.39,5.0)
		var f := m.wizard(1).f
		var front := _post(m,foot_of(f)+Vector3.LEFT*3.19)
		var back := _post(m,foot_of(f)+Vector3.LEFT*1.95)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("marked")),"a live mark"):
				if counter=="remove":
					front.away()
				else:
					pairs_of(m).touch(counter,"blunt",notes.marked)
				await Kit.steps(self,HZ)
				t.check(not notes.has("ruptured") and is_instance_valid(back) and not back.has_meta(&"ord_tuned_piece"),"one consumed opportunity")
				if counter!="remove":
					t.check(is_instance_valid(front) and not front.has_meta(&"ord_tuned_piece"),"counter frees the exact lock")
		await Kit.close(self,m)


func test_a_real_chest_plate_rings_on_its_owner_and_replacement_cannot_inherit_it() -> void:
	for replace: bool in [false,true]:
		var m := await duel()
		await lane(m,5.94,5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces(["lorica"])
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("plate")),"the outgoing pressure found physical armor"):
				var ad: Dictionary = c.lock_on.gear.ad
				t.check(ad.alive>0 and ad.has("forge_owner"),"warning is on a specific surviving piece")
				if replace:
					f.set_armor_pieces([])
					f.set_armor_pieces(["lorica"])
				await Kit.steps(self,HZ)
				t.check(hits.size()==1 and not ad.has("forge_owner"),"one pressure injury and a released reservation")
				if replace:
					t.check(notes.has("lost") and not notes.has("stripped") and f.armor_weight()>0.0,"replacement survived")
				else:
					t.check(notes.has("stripped") and ad.alive==0,"the actual selected piece came apart")
		await Kit.close(self,m)


func test_held_beam_waits_for_release_before_bursting_one_ice_segment() -> void:
	var m := await duel()
	await lane(m,7.11,5.0)
	var f := m.wizard(1).f
	var wall := _post(m,foot_of(f)+Vector3.LEFT*2.93,"ice")
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("marked")),"one ice segment marked"):
			await Kit.steps(self,HZ*4/5)
			t.check(is_instance_valid(wall) and wall.has_meta(&"ord_tuned_piece") and not notes.has("ruptured"),"a held beam keeps its warning")
			m.court.caster.unpress(m.court.caster.wand_hand())
			t.check(await until(HZ/3,func():return notes.has("ruptured")),"Beam release ruptures the exact segment")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)


func test_resonance_keeps_the_exact_rune_and_its_living_hostile_owner() -> void:
	for state: String in ["hostile","unowned","lost"]:
		var m := await duel()
		await lane(m,8.13,5.0)
		var f := m.wizard(1).f
		var me := m.wizard(0).f
		var foot := foot_of(f).lerp(foot_of(me),0.5)
		var rune := RuneTrap.carve(m.court,"earth",foot,0,1.0,null if state=="unowned" else f)
		var record: Dictionary = rune.record
		var who := rune.get_instance_id()
		var c := await cast_pair(m,BOOK[ID],"bolt",foot+UP*0.42)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if state=="unowned":
				await Kit.steps(self,HZ)
				t.check(is_instance_valid(rune) and rune.state=="wait" and not notes.has("rune_plate") and not rune.has_meta(&"ord_tuned_piece"),"a neutral sigil has no targetable caster")
			elif t.check(await until(HZ,func():return notes.get("rune_plate",-1)==who),"the front actually marked the hostile glyph"):
				t.check(rune.get_meta(&"ord_tuned_piece",0)==c.get_instance_id(),"one exact reservation")
				if state=="lost":
					rune.caster = null
				await Kit.steps(self,HZ)
				if state=="lost":
					t.check(is_instance_valid(rune) and rune.state=="wait" and not rune.has_meta(&"ord_tuned_piece") and notes.has("lost") and not notes.has("ruptured"),"lost ownership cancels without spending the rune")
				else:
					t.check(notes.has("plate_broken") and record.get("put_out","")=="tuned","the held hostile glyph is extinguished without triggering")
		if is_instance_valid(rune) and rune.state=="wait":
			rune.put_out("fixture")
		await Kit.close(self,m)
