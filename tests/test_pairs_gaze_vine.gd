extends "res://tests/dark_floor_kit.gd"
const ID := "gaze_vine"
const ORDER := "psychic+nature"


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


func test_watching_grows_actual_wood_in_the_beam_without_changing_aim_or_hand() -> void:
	var m := await duel()
	await lane(m,6.27,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var hand: int = m.inputs[1].wand_hand()
	var look: Vector3 = m.inputs[1].cam.look_dir()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("rooted")),"paid ripple followed by actual dwell"):
			var s: Dictionary = c.stand.trees[0]
			if t.check(await until(HZ,func():return float(s.rise)>0.99 and is_instance_valid(s.body)),"the wood grew"):
				await Kit.steps(self,3)
				var hit := SpellPhysics.beam_contact(f.head.global_position,me.torso.global_position,f)
				t.check(hit.get("collider")==s.body and s.body.kind=="wood","the game's actual beam sweep contacts the new hedge")
				t.check(hits.size()==1 and hits[0].part==f.head and hits[0].h.school=="psychic","the ripple hit the brow once")
				t.check(m.inputs[1].wand_hand()==hand and look.is_equal_approx(m.inputs[1].cam.look_dir()),"the branch leaves the weapon and view alone")
				pairs_of(m).touch("blades","cut",s.at+Vector3.UP*1.1)
				await Kit.steps(self,3)
				var clear := SpellPhysics.beam_contact(f.head.global_position,me.torso.global_position,f)
				t.check(notes.has("cut") and clear.get("fighter")==me,"cutting the hedge restores the real shot")
	await Kit.close(self,m)


func test_quick_changes_of_focus_never_plant_and_light_clears_the_reader() -> void:
	var m := await duel()
	await lane(m,6.17,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("rooted_gaze")),"actual brow hit"):
			for i in 6:
				aim_at(m,me.torso.global_position+Vector3.BACK*(2.17 if i%2 else -2.17),1)
				await Kit.steps(self,HZ/7)
			t.check(notes.has("shifted") and not notes.has("rooted") and c.stand.trees.is_empty(),"short looks produced no collision shape")
			pairs_of(m).touch("light","blunt",f.head.global_position)
			aim_at(m,me.torso.global_position,1)
			await Kit.steps(self,HZ)
			t.check(notes.has("cleared") and not notes.has("rooted"),"a steady look works after Light")
	await Kit.close(self,m)


func test_two_steady_lanes_share_one_slot_and_fire_opens_a_single_lane() -> void:
	var m := await duel()
	await lane(m,6.33,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("rooted")),"first hedge"):
			var seat: SpellFx = c.stand.cover
			aim_at(m,f.head.global_position+Vector3.BACK*4.2,1)
			if t.check(await until(HZ,func():return notes.get("count",0)==2),"a second gaze lane"):
				aim_at(m,f.head.global_position+Vector3.FORWARD*4.2,1)
				await Kit.steps(self,HZ*2/3)
				t.check(c.stand.cover==seat and c.stand.trees.size()==Tuning.i("combo.gaze_vine.max") and not seat.done,"capped group in one ordinary wall slot")
				var s: Dictionary = c.stand.trees[0]
				var survivor: Dictionary = c.stand.trees[1]
				pairs_of(m).touch("fire","blunt",s.at+Vector3.UP*0.49)
				t.check(notes.has("burnt") and c.stand.trees==[survivor] and is_instance_valid(survivor.body),"a visible local flame leaves the other lane standing")
	await Kit.close(self,m)


func test_creature_gaze_reads_the_brain_and_light_can_clear_that_same_creature() -> void:
	var d := await room("alchemy_toad")
	var f: Creature = d.active[0]
	var c := await cast_at(d,f,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("rooted_gaze")),"a facing creature met the ripple"):
			var eye := preload("res://scripts/duel/pairs/psychic_sight.gd").point(f)
			var gaze := preload("res://scripts/duel/pairs/sight_garden.gd").direction(c,f)
			t.check(gaze.is_equal_approx(f.brain.gaze_axis().normalized()) and c.watchers.has(f.get_instance_id()),"only the toad's own sight")
			pairs_in(d).touch("light","blunt",eye)
			await Kit.steps(self,HZ)
			t.check(notes.has("cleared") and not notes.has("rooted"),"Light prevents that creature's hedge")
	await shut(d)
