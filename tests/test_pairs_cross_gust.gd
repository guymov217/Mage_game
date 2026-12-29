extends "res://tests/dark_floor_kit.gd"
const ID := "cross_gust"
const ORDER := "illusion+air"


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


const Crossing := preload("res://scripts/duel/pairs/cross_gust.gd")


func test_the_last_broad_part_of_the_glyph_beats_the_release_flick() -> void:
	var box := Rect2(0.0,0.0,100.0,100.0)
	var center := Vector2(50.0,50.0)
	var axes := [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]
	for index in 4:
		var path := PackedVector2Array([center,center+axes[index]*38.0,Vector2(171.0,-93.0)])
		t.eq(Crossing.approach(path,box),index,"the broad stroke chooses one of the four wind paths")
	t.eq(Crossing.approach(PackedVector2Array(),box),0,"stable forward fallback")


func test_four_seen_paths_apply_one_paid_directional_push() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.86,5.0)
	var f := m.wizard(1).f
	var start := f.torso.global_position
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",start)
	if windy_paid(c,ID,"bolt") and t.check(c.paths.size()==4,"four distinct crossing lines"):
		var notes: Dictionary = c.told
		var dirs := {}
		for q: Dictionary in c.paths:
			dirs[q.d] = q.real
		var d: Vector3 = c.paths[c.chosen].d
		t.check(dirs.size()==4 and dirs.values().count(true)==1,"only one visible path is physical")
		if t.check(await until(HZ,func():return hits.size()==1 and notes.has("driven")),"a real paid contact arrived"):
			t.check(notes.has("moving_air") and hits[0].part.fighter==f and (notes.driven as Vector3).dot(d.slide(UP).normalized())>0.96,"the paid bend chose the actual impulse")
			await Kit.steps(self,HZ/2)
			t.check((f.torso.global_position-start).dot(notes.driven)>0.17 and hits.size()==1,"a single displacement survived all four drawings")
	await Kit.close(self,m)


func test_light_reveals_the_path_and_earth_cancels_its_actual_travel() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.68,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.paths.size()==4,"four emerging paths"):
		var notes: Dictionary = c.told
		var route: Dictionary = c.paths[c.chosen]
		pairs_of(m).touch("light","bolt",route.at)
		t.check(c.revealed and not c.sent and notes.has("revealed"),"the real path remains active after exposure")
		pairs_of(m).touch("earth","bolt",route.at)
		await Kit.steps(self,HZ)
		t.check(notes.has("blocked") and hits.is_empty() and not notes.has("pressure"),"no gust after the real approach was stopped")
	await Kit.close(self,m)


func test_cloth_restores_after_the_last_live_gust_ends() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.57,5.0)
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"imbue"):
		t.check(c.doubles.images.size()==3,"three silent images wear the caster's robe")
		var flag := Node3D.new()
		m.court.add_child(flag)
		flag.global_position = foot_of(c.source)+c.side
		var old := flag.transform
		var center := flag.to_global(Vector3(0,1.95,0.49))
		var kit := Crossing.Fixture.new()
		kit.options.append({"node":flag,"fire":false})
		kit.blow(c,center,center,0.8,c.side)
		t.check(flag.transform!=old and flag.has_meta(Crossing.Fixture.KEY),"a fixture bends around its attachment")
		kit.release(c,true)
		t.check(flag.transform==old and not flag.has_meta(Crossing.Fixture.KEY),"retirement restores the exact previous transform")
	await Kit.close(self,m)
