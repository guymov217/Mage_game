extends "res://tests/dark_floor_kit.gd"
const ID := "false_floor"
const ORDER := "water+illusion"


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


func test_one_wet_body_and_three_dry_patches() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.27,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.get("dry",0)==3 and not hits.is_empty()),"the paid splash and dry banks are present"):
			var floor_: Node = pairs_of(m).water_floor
			t.check(c.ponds.size()==1 and floor_.pools.size()==1 and hits.size()==1 and hits[0].part==notes.washed,"one hit and exactly one physical patch")
			var real: Vector3 = c.ponds[0].at
			t.check(floor_.wet_at(real) and float(Matter.current.read(notes.washed).wet)>0.01,"the actual victim and floor are soaked")
			for image: Dictionary in c.images:
				t.check(not floor_.wet_at(image.at) and floor_.take(image.at,0.29).is_empty(),"a false patch cannot be stolen or become wet")
			pairs_of(m).touch("light","bolt",c.images[0].at+UP*0.08)
			t.check(notes.has("revealed") and c.images.is_empty() and floor_.wet_at(real),"Light lifted the bluff without deleting real water")
	await Kit.close(self,m)


func test_the_real_pool_alone_can_carry_charge_or_freeze() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.47,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.get("dry",0)==3),"visible floor bluff"):
			var q: Dictionary = c.ponds[0]
			pairs_of(m).water_floor.contact("lightning",c.images[0].at,0.17)
			t.check(is_zero_approx(q.charge),"an isolated fake has no charge path")
			pairs_of(m).touch("lightning","bolt",q.at)
			pairs_of(m).touch("ice","cold",q.at)
			t.check(q.charge>0.0 and q.chill>0.0 and notes.has("frozen"),"both real follow-ups landed")
			await Kit.steps(self,ceili(float(c.cfg.pool_s)*Tuning.f("combo.payload_share")*HZ)+4)
			t.check(c.images.is_empty() and q.left>0.0,"the tell wears off before the actual slick")
	await Kit.close(self,m)


func test_the_paid_jet_can_be_turned_by_ice() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.08,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one live jet"):
		var p: SolidPieces.Piece = c.thrown[0]
		var initial := p.vel
		pairs_of(m).touch("ice","cold",p.pos)
		t.check(c.told.has("deflected") and p.vel.angle_to(initial)>0.5,"the course changed")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty(),"no automatic strike on the old line")
	await Kit.close(self,m)


func test_the_rune_watches_only_its_real_puddle() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.96,5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)+Vector3.LEFT*2.93
	var c := await cast_pair(m,BOOK[ID],"rune",at)
	if windy_paid(c,ID,"rune") and t.check(c.images.size()==3,"three false steps"):
		var notes: Dictionary = c.told
		f.teleport(c.images[0].at,true)
		await Kit.steps(self,HZ)
		t.check(not notes.has("sprung") and not notes.has("pressure"),"dry feet did not spend the trap")
		f.teleport(c.ponds[0].at,true)
		t.check(await until(HZ,func():return notes.get("sprung")==f and notes.get("pressure")==f.get_instance_id()),"the real wet foot triggered the spring")
	await Kit.close(self,m)
