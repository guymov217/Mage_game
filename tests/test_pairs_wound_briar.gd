extends "res://tests/dark_floor_kit.gd"
const ID := "wound_briar"
const ORDER := "blood+nature"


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


func test_the_paid_dart_grows_a_physical_moving_shoot_that_keeps_one_cut_open() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.83,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var pen: Caster = m.casters[0]
	var debt := pen.pool.blood_debt_total
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var ex := Grammar.extras(c.spec)
		var notes: Dictionary = c.told
		var ticket := 1.0
		for x: float in ex.cost_parts.values():
			ticket *= float(x)
		var health := ticket*12.0/13.0*Tuning.f("blood.debt_rate")
		t.check(ex.get("briar_price",false) and is_equal_approx(c.ev.blood_debt,health) and is_equal_approx(c.spec.mana_cost,ticket/13.0),"one Blood base and the higher Nature remainder")
		t.check(is_equal_approx(pen.pool.blood_debt_total-debt,health),"one physical payment")
		if t.check(await until(HZ,func():return notes.has("sprout")),"a confirmed cut seeded the shoot"):
			var p: VoxelPart = notes.sprout
			var q: Dictionary = c.shoots[p.get_instance_id()]
			var before := p.bleed
			var start: Vector3 = q.a
			t.check(hits.size()==1 and hits[0].part==p and hits[0].h.kind=="cut" and before>0.0,"one entry wound on this exact part")
			t.check(is_instance_valid(q.wood) and q.wood is Breakable and q.wood.kind=="wood" and not q.wood.broken,"an actual destructible shoot")
			f.teleport(c.ground(f.torso.global_position)+Vector3.BACK*1.13,true)
			await Kit.steps(self,HZ/3)
			t.check(q.wood.global_position.distance_to(p.to_global(q.lp))<0.1 and start.distance_to(q.a)>0.46,"the wound and collider travelled together")
			t.check(p.bleed>=before-0.001 and c.pins_cut(p),"clotting suspended on the rooted part")
			t.check(await until(HZ,func():return notes.has("widened")),"first full interval widens the cut")
			t.check(notes.has("scratched") and p.bleed>=minf(before+0.01,Tuning.f("blades.wound_bleed_cap")) and RuneTrap.claim_control(f,0.1),"motion scratches without taking control")
	await Kit.close(self,m)


func test_a_live_beam_keeps_both_prices_in_the_same_ratio() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.15,5.0)
	var pen: Caster = m.casters[0]
	var c := await cast_pair(m,BOOK[ID],"beam",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var ex := Grammar.extras(c.spec)
		var debt := pen.pool.blood_debt_total
		var mana := pen.pool.mana
		var k := float(ex.beam_blood_per_s)/maxf(0.00001,float(ex.beam_mana_per_s))
		await Kit.steps(self,17)
		t.check(pen.pool.mana<mana and pen.pool.blood_debt_total>debt,"both prices continue through the real beam")
		t.check(absf(pen.pool.blood_debt_total-debt-(mana-pen.pool.mana)*k)<0.008,"one proportional split on each tick")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)


func test_blade_or_fire_breaks_the_stem_and_allows_clotting_again() -> void:
	for school: String in ["blades","fire"]:
		var m := await duel()
		await lane(m,5.74,5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces([])
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("sprout")),"confirmed limb sprout"):
				var p: VoxelPart = notes.sprout
				var q: Dictionary = c.shoots[p.get_instance_id()]
				var flow := p.bleed
				pairs_of(m).touch(school,"cut" if school=="blades" else "bolt",q.b)
				t.check(not p.has_meta(&"ord_wound_briar") and q.wood.broken,"both the prop and its clot lock are gone")
				await Kit.steps(self,HZ+13)
				t.check(not notes.has("widened") and p.bleed<flow,"clotting resumed before a single widening tick")
		await Kit.close(self,m)


func test_a_real_plate_or_ward_prevents_the_seed() -> void:
	for ward: bool in [false,true]:
		var m := await duel()
		await lane(m,5.28,5.0)
		var f := m.wizard(1).f
		if ward:
			var ci := m.court.caster
			ci.press(1-ci.wand_hand())
		else:
			# The wrist and jaw are exposed in the ordinary outfit. Aim at
			# the real steel grille rather than an unprotected gap.
			f.set_armor_pieces(["murmilloHelm","goldLorica","manica"])
		await Kit.steps(self,22)
		var aim := f.head.global_position + Vector3.UP*0.09*f.S
		var c := await rival_casts(m,BOOK[ID]) if ward else await cast_pair(m,BOOK[ID],"bolt",aim)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			await Kit.steps(self,HZ)
			var intercepted: bool = notes.has("ward") if ward else notes.get("plate",-1)==f.get_instance_id()
			print("BRIAR_GUARD ward=",ward," marks=",notes.keys())
			t.check(intercepted and not notes.has("sprout"),"an intact interception cannot host wood")
		await Kit.close(self,m)


func test_owner_and_team_are_checked_before_the_next_clot_step() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.83,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("sprout")),"a live shoot holds this specific wound"):
			var p: VoxelPart = notes.sprout
			t.check(p.has_meta(&"ord_wound_briar") and c.pins_cut(p),"a paid hostile hold")
			for body: Fighter in [m.wizard(0).f,f]:
				body.set_meta(&"duel_side",0)
				body.set_meta(&"duel_players",4)
			t.check(not c.pins_cut(p),"allegiance changes release clotting before another tick")
			await Kit.steps(self,4)
			t.check(not p.has_meta(&"ord_wound_briar") and not notes.has("widened"),"twig detached without another charge")
	await Kit.close(self,m)
