extends "res://tests/dark_floor_kit.gd"
const ID := "ringing_iron"
const ORDER := "sound+metal"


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


func test_the_first_strike_and_two_later_chimes_share_one_budget() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.14,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves","lorica"])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ*2,func():return notes.has("ringing")),"a real iron attachment rang"):
			var claim: Dictionary = c.controlled
			t.check(claim.size()==1 and notes.has("staggered"),"only the first pressure hit takes control")
			t.check(await until(HZ*3,func():return hits.size()>=3),"two real later impacts reached the wearer")
			var total := 0.0
			for row: Dictionary in hits:
				total += row.h.momentum()
			t.check(total<=cap+0.001 and claim.size()==1 and hits.size()==3 and notes.get("afterbeat")==2,"bounded afterbeats do not refresh control")
	await Kit.close(self,m)


func test_a_ward_hand_or_lightning_damps_the_same_piece() -> void:
	for how: String in ["hand","lightning"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.21,5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces(["greaves"])
		var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
		if windy_paid(c,ID,"rune"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ*2,func():return notes.has("ringing")),"a greave is ringing"):
				var q: Dictionary = c.ringing[0]
				var ci: CasterInput = m.inputs[1]
				if how=="hand":
					ci.press(1-ci.wand_hand())
				else:
					pairs_of(m).touch("lightning","bolt",q.at)
				t.check(await until(HZ/2,func():return notes.get("damped")==how) and not q.gear.ad.has("forge_owner"),how+" released the exact plate")
				if how=="hand":
					ci.unpress(1-ci.wand_hand())
				await Kit.steps(self,HZ)
				t.check(not notes.has("afterbeat"),"the later concussion was cancelled")
		await Kit.close(self,m)


func test_a_real_piece_of_loose_iron_moves_toward_the_ringing_plate() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.15,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("ringing")),"a real magnetic note"):
			var q: Dictionary = c.ringing[0]
			var chip := Breakable.Piece.new()
			chip.collision_layer = Breakable.LAYER_RUBBLE
			chip.collision_mask = VoxelPart.LAYER_WORLD
			chip.mass = 0.43
			chip.set_meta(&"kind","iron")
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3.ONE*0.127
			shape.shape = box
			chip.add_child(shape)
			m.court.add_child(chip)
			Breakable.pieces.append(chip)
			chip.global_position = q.at+Vector3.BACK*1.29+UP*0.24
			t.check(await until(HZ/2,func():return notes.get("pulled")==chip.get_instance_id()),"an actual iron chip received an impulse")
			await Kit.steps(self,2)
			t.check(chip.linear_velocity.z< -0.07,"the chip moved toward the greave")
	await Kit.close(self,m)


func test_new_gear_does_not_inherit_a_ringing_plate() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("ringing")),"a live plate is ringing"):
			var q: Dictionary = c.ringing[0]
			var sites := []
			c.iron_sites(sites,null)
			t.check(sites.any(func(site):return site.get("f")==f),"a live bell really offers this wearer")
			f.set_armor_pieces([])
			f.set_armor_pieces(["greaves"])
			sites.clear()
			c.iron_sites(sites,null)
			t.check(not sites.any(func(site):return site.get("f")==f),"no stale magnet even before the next step")
			await Kit.steps(self,HZ*2)
			t.check(notes.get("damped")=="released" and hits.size()==1 and not q.gear.ad.has("forge_owner"),"the replacement plate stays quiet")
	await Kit.close(self,m)
