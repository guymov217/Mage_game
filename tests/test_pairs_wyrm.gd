extends "res://tests/dark_floor_kit.gd"
const ID := "wyrm"
const ORDER := "size+beasts"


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
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_paid_bite_reaches_real_creature_skin() -> void:
	var d := await room("alchemy_toad")
	var beast: Creature = d.active[0]
	var who := beast.get_instance_id()
	var cells: int = beast.visual.cell_count()
	var c := await cast_at(d,beast,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.get("receipt")==who),"an actual bite on moving creature skin"):
			t.check(beast.visual.cell_count()<cells and notes.bite.fighter==beast and notes.get("push",0.0)>0.0,"real cells, part and push")
	await shut(d)


func test_close_bite_is_a_cut_and_the_nearer_head_is_light() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,3.46,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("receipt") and not hits.is_empty()),"a living short snake reached the leg"):
			t.check(notes.has("cut") and hits[0].h.kind=="cut" and notes.mass<float(c.cfg.beast_kg)*1.75,"a cut from a light body")
			t.check(not notes.has("coil") and not notes.has("squeeze") and notes.push>0.0,"no free close control")
	await Kit.close(self,m)


func test_full_travel_grows_the_hitbox_and_a_single_confirmed_coil() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,11.47,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.pets.size()==1,"one growing actor"):
		var notes: Dictionary = c.told
		var body: Node3D = c.pets[0]
		var width: float = body.hull.shape.size.x
		if t.check(await until(HZ*2,func():return notes.has("coil")),"a distant hit earned its constriction"):
			t.check(body.hull.shape.size.x>width*2.0 and body.trailing.size()>5 and body.ribbon.get_child_count()>=body.trailing.size(),"a larger hull and separate real body segments")
			t.check(not hits.is_empty() and hits[0].h.kind=="blunt" and notes.coil==f.get_instance_id() and notes.has("receipt"),"a real squeeze on the struck foe")
			t.check(c.closed.size()==1 and not RuneTrap.claim_control(f,0.1),"one control window")
			t.check(notes.mass<=float(c.cfg.beast_kg)*Tuning.f("size.max_mass_mult")+0.01 and notes.push<=Tuning.f("combo.max_push"),"mass and displacement caps")
			var bond: Node3D = body.held_by
			pairs_of(m).touch("size","bolt",body.global_position+UP*0.19)
			t.check(bond.done and is_equal_approx(body.amount,Tuning.f("size.min_scale")),"a counter shrinks the hull and releases the actual grip")
	await Kit.close(self,m)


func test_a_reversed_first_glyph_gets_smaller_before_the_far_bite() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,11.63,5.0)
	var f := m.wizard(1).f
	var c := await small_cast(m,ID,f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.reverse and c.pets.size()==1,"a real reversed first stroke"):
		var notes: Dictionary = c.told
		var body: Node3D = c.pets[0]
		var width: float = body.hull.shape.size.x
		if t.check(await until(HZ*2,func():return notes.has("receipt")),"the reversed body reached its foe"):
			t.check(body.hull.shape.size.x<width*0.62 and notes.has("cut") and not notes.has("coil"),"the same long path now leaves a small biting head")
	await Kit.close(self,m)


func test_a_psychic_hit_on_the_tail_releases_the_entire_actor() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,11.26,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.pets.size()==1,"one occupied slot"):
		var notes: Dictionary = c.told
		var body: Node3D = c.pets[0]
		if t.check(await until(HZ,func():return is_instance_valid(body) and body.trailing.size()>=9),"an extended physical tail"):
			var a: Vector3 = body.trailing[-1]
			pairs_of(m).touch("psychic","bolt",a)
			t.check(c.pets.is_empty() and body.ribbon.collision_layer==0 and not body.has_meta(&"raised_by"),"all colliders and the slot retire together")
			await Kit.steps(self,HZ)
			t.check(notes.has("scared") and not notes.has("pressure"),"no delayed strike")
	await Kit.close(self,m)
