extends "res://tests/dark_floor_kit.gd"
const ID := "graft"
const ORDER := "telekinesis+nature"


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


func test_growth_carries_real_wood_then_a_stem_cut_returns_mass() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.17,5.0)
	var f := m.wizard(1).f
	var base: float = f.torso.mass
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return is_instance_valid(c) and not c.shoots.is_empty() and not hits.is_empty()),"physical graft"):
		var q: Dictionary = c.shoots[0]
		var start: float = q.body.whole_shape.shape.radius
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ/3)
		if t.check(is_instance_valid(q.body) and not q.body.broken,"wood survived to grow"):
			t.check(hits[0].part==f.torso and q.p==f.torso and q.bond.cloth.p==q.p,"the shoot belongs to the struck shoulder")
			t.check(q.body.kind=="wood" and q.body.whole_shape.shape.radius>start and q.mass>0.0 and q.p.mass>base,"real collision and mass grow together")
			var at: Vector3 = q.base.lerp(q.top,0.55)
			c.blade(at+Vector3.LEFT,at+Vector3.RIGHT,0.02)
			t.check(notes.has("felled") and c.shoots.is_empty() and is_equal_approx(f.torso.mass,base),"cut stem removes its own mass")
	await Kit.close(self,m)


func test_stationary_carrier_takes_one_short_root() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.03,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(3*HZ,func():return notes.has("rooted")),"still feet let roots touch down"):
			var q: Dictionary = c.shoots[0]
			t.check(notes.rooted==f.get_instance_id() and q.root.is_finite() and q.until-c.age<=float(c.cfg.hold_s)+0.001,"one capped floor hold")
			t.check(await until(HZ,func():return notes.has("released")),"the grip ends without player input")
	await Kit.close(self,m)


func test_fire_breaks_a_graft_and_releases_the_load() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.33,5.0)
	var f := m.wizard(1).f
	var base: float = f.torso.mass
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return is_instance_valid(c) and not c.shoots.is_empty()),"woody shoulder"):
		var q: Dictionary = c.shoots[0]
		c.flame(q.top,0.081)
		t.check(c.told.has("burnt") and c.shoots.is_empty() and is_equal_approx(f.torso.mass,base),"burning releases the added mass immediately")
	await Kit.close(self,m)


func test_arcane_catches_a_shoot_before_impact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.21,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"shoot in flight"):
		var notes: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		pairs_of(m).touch("arcane","bolt",p.pos)
		t.check(notes.has("broken") and not p.in_flight(),"the hand opens before it can plant")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not notes.has("grafted"),"no distant tree appears")
	await Kit.close(self,m)
