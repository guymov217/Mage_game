extends "res://tests/dark_floor_kit.gd"
const ID := "hanging_drops"
const ORDER := "time+blood"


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


func test_already_open_cuts_make_real_suspended_beads_and_a_floor_trail() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.08,5.0)
	var f := m.wizard(1).f
	f.by_name.shinL.bleed = 3.31
	f.by_name.shinR.bleed = 2.21
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(is_zero_approx(c.ev.blood_debt) and is_zero_approx(c.ev.wound_bleed),"a Time subject has no casting cut")
		if t.check(await until(HZ,func():return notes.get("beads",0)>=2),"visible samples from real bleed steps"):
			var p: VoxelPart = f.by_name.shinL
			var b: Dictionary = c.beads[0]
			var a: Vector3 = b.at
			t.check(c.flow_here(p,1.0)==Tuning.f("blades.serrated_bleed_mult") and c.clockwork.speed(f)<1.0,"worse bleeding during one real slow")
			await Kit.steps(self,7)
			t.check(b.at==a and b.fall<0.0,"the bead hangs at its birth point")
			t.check(await until(HZ*3,func():return notes.has("fallen")),"the drop struck actual ground")
			t.check(not p.has_meta(&"ord_hanging_drops") and not notes.has("rebate"),"flow is released and there is no blood price to rewind")
	await Kit.close(self,m)


func test_clean_contact_only_wets_the_victim() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.14,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("clean")),"no wound was present on entry"):
			t.check(notes.has("soaked") and c.trails.is_empty() and not notes.has("beads"),"the entry hit cannot count itself as old blood")
			f.by_name.shinR.bleed = 2.21
			await Kit.steps(self,HZ/3)
			t.check(not notes.has("beads"),"a later unrelated wound is not sampled")
	await Kit.close(self,m)


func test_the_actual_cut_can_be_seared_or_stitched_while_slowed() -> void:
	for school: String in ["fire","life"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.11,5.0)
		var f := m.wizard(1).f
		var p: VoxelPart = f.by_name.shinR
		p.bleed = 2.68
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("beads")),"the selected wound is flowing"):
				pairs_of(m).touch(school,"blunt",p.global_position)
				t.check(notes.has("seared" if school=="fire" else "healed") and p.bleed==0.0 and not p.has_meta(&"ord_hanging_drops"),"only the touched wound closed")
				t.check(c.clockwork.speed(f)<1.0,"the independent clock remains")
		await Kit.close(self,m)


func test_chaos_drops_the_beads_and_restores_the_old_flow() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.82,5.0)
	var f := m.wizard(1).f
	var p: VoxelPart = f.by_name.shinL
	p.bleed = 3.14
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("beads")),"a suspended drop"):
			pairs_of(m).touch("chaos","blunt",f.torso.global_position)
			t.check(notes.has("popped") and notes.has("released") and not p.has_meta(&"ord_hanging_drops"),"loss multiplier and suspension ended on contact")
			t.check(p.bleed>0.0 and not f.has_meta(&"hour_grip"),"the original cut survives the pop")
	await Kit.close(self,m)


func test_fresh_injuries_on_the_same_sampled_shin_keep_their_ordinary_rate() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.08,5.0)
	var f := m.wizard(1).f
	var p: VoxelPart = f.by_name.shinL
	p.bleed = 3.42
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("beads")),"real older wound sampled"):
			var old := p.bleed
			var initial := p.bleed_step(0.0,0.0,0.0,0.0,0.0)
			t.check(old>0.0 and is_equal_approx(initial,old*Tuning.f("blades.serrated_bleed_mult")),"first cut accelerated")
			p.bleed += 0.77
			p.artery += 0.35
			var actual := p.bleed_step(0.0,0.0,0.0,0.0,0.0)
			t.check(is_equal_approx(actual,initial+1.12),"new surface and artery blood are not old wounds")
	await Kit.close(self,m)


func test_a_new_trickle_cannot_unseal_the_blood_behind_it() -> void:
	var m := await duel()
	# The frost seal starts on impact and lasts only a fraction of the
	# base hold time. Use a short clear lane and a compact live second draw.
	await lane(m,3.15,5.0)
	var f := m.wizard(1).f
	var p: VoxelPart = f.by_name.shinL
	p.bleed = 3.82
	var ice := await cast_pair(m,BOOK.chilblain,"bolt",f.torso.global_position)
	if windy_paid(ice,"chilblain","bolt"):
		var frozen: Dictionary = ice.told
		if t.check(await until(HZ,func():return frozen.has("sealed") and p.has_meta(&"chilblain_hold")),"ice sealed the older injury"):
			t.check(await until(HZ,func():return not m.court.caster.in_grace()),"ready to draw")
			var before: int = m.casters[0].events.size()
			var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.14,1)
			t.eq(m.casters[0].events.size()-before,1,"one second stroke before thaw")
			if windy_paid(c,ID,"bolt"):
				var notes: Dictionary = c.told
				if t.check(await until(HZ,func():return notes.has("opened") and p.has_meta(&"ord_hanging_drops")),"real clock found the old wound"):
					print("CUT_OVERLAP age=",ice.age if is_instance_valid(ice) else -1.0," ice=",frozen.keys()," clock=",notes.keys())
					t.check(p.has_meta(&"chilblain_hold") and not frozen.has("thawed") and is_zero_approx(p.bleed_step(0.0,0.0,0.0,0.0,0.0)),"full freeze remains stronger")
					p.bleed += 0.63
					t.check(is_equal_approx(p.bleed_step(0.0,0.0,0.0,0.0,0.0),0.63),"only the new trickle flows, without acceleration")
	await Kit.close(self,m)
