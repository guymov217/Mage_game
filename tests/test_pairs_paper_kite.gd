extends "res://tests/clutter_kit.gd"
const ID := "paper_kite"
const ORDER := "air+animation"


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
	await _moving(ID,ORDER)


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


func _page(m: DuelMatch,f: Fighter) -> Breakable:
	var site := f.torso.global_position-Vector3.RIGHT*1.92+Vector3.BACK*0.83-UP*0.34
	var b := _bench(m,site)
	b.model = "book"
	return b


func test_a_bound_volume_is_spent_on_one_brow_and_one_lease() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.49,5.0)
	var f := m.wizard(1).f
	var paper := _page(m,f)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("wrapped")),"the sheet reached the real brow"):
			t.check(notes.get("lifted")=="page" and (not is_instance_valid(paper) or paper.broken or paper.is_queued_for_deletion()),"one real volume supplied the page")
			t.check(_slots(m,0)==1 and hits.size()==1 and pairs_of(m).blinded(f) and not pairs_of(m).blinded(m.wizard(0).f),"one real body and only its eyes")
			pairs_of(m).touch("blades","cut",c.kite.at)
			t.check(notes.get("freed")=="cut" and _slots(m,0)==0 and not pairs_of(m).blinded(f),"cutting the knot frees the eyes and slot immediately")
		print("KITE diagnostic ", notes, " guard ", Knockback.guarded(f))
	await Kit.close(self,m)


func test_unstocked_wind_keeps_its_wound_without_a_sheet() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.16,5.0)
	var f := m.wizard(1).f
	await _no_chairs(m,f.torso.global_position)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return notes.has("pressure")) and notes.has("bare") and not notes.has("lifted") and _slots(m,0)==0,"empty lane still delivers the gust")
	await Kit.close(self,m)


func test_ward_hand_tears_off_the_sheet_early() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.41,5.0)
	var f := m.wizard(1).f
	_page(m,f)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("wrapped")),"opposing wizard caught the sheet"):
			var ci: CasterInput = m.inputs[1]
			ci.press(1-ci.wand_hand())
			t.check(await until(HZ,func():return notes.get("freed")=="hand") and not pairs_of(m).blinded(f),"holding the free Ward hand releases the blind")
			ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)


func test_fire_and_necromancy_counter_a_real_kite_in_flight() -> void:
	for school: String in ["fire","necromancy"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,7.44,5.0)
		var f := m.wizard(1).f
		_page(m,f)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("lifted")),"a real page is airborne"):
				pairs_of(m).touch(school,"burn",c.kite.at)
				t.check(notes.get("freed")==("fire" if school=="fire" else "unmade") and _slots(m,0)==0,"no sheet survives its counter")
				await Kit.steps(self,HZ)
				t.check(not notes.has("wrapped") and not pairs_of(m).blinded(f),"no delayed blind after the flight ended")
		await Kit.close(self,m)


func _abrupt_exit(replaced: bool) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.49,5.0)
	var f := m.wizard(1).f
	_page(m,f)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("wrapped")),"a real page crossed the lane"):
			var token: Node = c.kite.slot
			t.check(_slots(m,0)==1 and pairs_of(m).blinded(f),"the page owned one summon and blind")
			if replaced:
				pairs_of(m).blind(f,2.43)
			var deadline: float = f.get_meta(&"pair_blind")
			# Freeing the ability node bypasses its normal retirement.
			# The owner of the slot is still alive in this court.
			c.queue_free()
			await Kit.steps(self,3)
			t.check(not is_instance_valid(c) and not is_instance_valid(token) and _slots(m,0)==0,"no orphan slot")
			if replaced:
				t.check(pairs_of(m).blinded(f) and f.get_meta(&"pair_blind",-1.0)==deadline,"a newer blind keeps its full duration")
			else:
				t.check(not f.has_meta(&"pair_blind") and not pairs_of(m).blinded(f),"the departed page frees its own eyes")
	await Kit.close(self,m)


func test_tree_exit_clears_a_sibling_page_and_releases_eyes() -> void:
	await _abrupt_exit(false)


func test_tree_exit_leaves_a_replacement_blind_alone() -> void:
	await _abrupt_exit(true)
