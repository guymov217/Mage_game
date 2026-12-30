extends "res://tests/clutter_kit.gd"
const ID := "prop_blast"
const ORDER := "animation+sound"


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


func _vessel(m: DuelMatch,where: Vector3,kind: String) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.35,0.58,0.39)
	var b := Breakable.make(m.court,"ac_low_wall",kind,where,0.0,shape,UP*0.36,[],{},false,0.35)
	b.has_chunk_model = false
	return b


func test_the_actual_material_sets_the_daze_on_a_real_target() -> void:
	var lease := {}
	for kind: String in ["wood","iron"]:
		var m := await duel()
		await lane(m,6.3,5.0)
		var me := m.wizard(0).f
		await _no_chairs(m,me.torso.global_position)
		var b := _vessel(m,foot_of(me)+Vector3.BACK*1.05,kind)
		var id := b.get_instance_id()
		var f := m.wizard(1).f
		f.set_armor_pieces([])
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			var spans: Dictionary = c.dazed
			if t.check(await until(HZ*2,func():return notes.has("dazed") and not hits.is_empty()),"accepted contact on a grounded body"):
				var mode := "ring" if kind=="iron" else "boom"
				t.check(hits.size()==1 and hits[0].h.get_meta(&"origin_piece",-1)==id and hits[0].h.get_meta(&"instrument","")==mode,"actual material and no duplicate wound")
				t.check(notes.has(mode) and f.stagger>0.0 and not RuneTrap.claim_control(f,0.09),"one shared control reservation")
				lease[kind] = spans[f.get_instance_id()]
		await Kit.close(self,m)
	t.check(lease.size()==2 and lease.iron>lease.wood,"a single metal ring outlasts the wider wooden boom")


func test_real_glass_breaks_a_nearby_pane_without_a_metal_daze() -> void:
	var m := await duel()
	await lane(m,6.2,5.0)
	var me := m.wizard(0).f
	await _no_chairs(m,me.torso.global_position)
	var f := m.wizard(1).f
	var vase := _vessel(m,foot_of(me)+Vector3.BACK*0.94,"glass")
	var target := _vessel(m,foot_of(f)+Vector3.BACK*1.13,"glass")
	var id := target.get_instance_id()
	var first := vase.get_instance_id()
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var broken: Dictionary = c.broken
		t.check(c.prop.id==first and c.mode=="shatter","glass was reachable and chosen")
		t.check(await until(HZ*2,func():return broken.has(id) and not hits.is_empty()),"the actual contacted instrument rang the second pane")
		t.check(notes.has("shattered") and not notes.has("dazed") and (not is_instance_valid(target) or target.broken),"visible material consequence, no stolen second effect")
	await Kit.close(self,m)


func test_air_muffles_the_instrument_without_removing_its_momentum() -> void:
	var m := await duel()
	await lane(m,7.8,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/2,func():return notes.has("charges")),"native release"):
			c.gust(c.thrown.front().pos,0.76)
			t.check(await until(HZ,func():return not hits.is_empty()),"physical charge remains")
			t.check(hits.size()==1 and notes.has("muffled") and not notes.has("dazed"),"air stopped only the acoustic rider")
	await Kit.close(self,m)


func test_tk_reserved_prop_cannot_be_spent_but_unclaimed_wood_can() -> void:
	var m := await duel()
	await lane(m,6.35,5.0)
	var me := m.wizard(0).f
	await _no_chairs(m,me.torso.global_position)
	var held := _vessel(m,foot_of(me)+Vector3.FORWARD*0.91,"iron")
	held.set_meta(&"ord_tk_held",true)
	var loose := _vessel(m,foot_of(me)+Vector3.BACK*1.39,"wood")
	var id := loose.get_instance_id()
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		t.check(c.prop.id==id and not held.broken and c.mode=="boom","a prior owner wins, real loose fallback")
	await Kit.close(self,m)


func test_the_wooden_beat_follows_the_matching_creature_impact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var count: int = a.visual.cell_count()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var trial: int = c.trial_id
		t.check(c.mode=="boom" and trial>0,"real wooden prop and story ticket")
		if t.check(await until(HZ*2,func():return notes.has("boom")),"the physical wooden impact sounded"):
			t.check(a.last_spell_id==trial and a.visual.cell_count()<count,"an accepted wound from this same prop preceded the acoustic effect")
	await shut(d)
