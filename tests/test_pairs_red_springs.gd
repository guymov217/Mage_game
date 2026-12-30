extends "res://tests/clutter_kit.gd"
const ID := "red_springs"
const ORDER := "blood+animation"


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


func test_the_paid_dart_wakes_one_real_bench_and_the_first_hit_soaks_the_receiver() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.83,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var pen: Caster = m.casters[0]
	var debt := pen.pool.blood_debt_total
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var ex := Grammar.extras(c.spec)
		var notes: Dictionary = c.told
		var ticket := 1.0
		for x: Variant in ex.cost_parts.values():
			ticket *= float(x)
		var health := ticket*12.0/15.0*Tuning.f("blood.debt_rate")
		t.check(ex.get("spring_price",false) and is_equal_approx(c.ev.blood_debt,health) and is_equal_approx(c.spec.mana_cost,ticket*3.0/15.0),"one Blood base and the higher Animation remainder")
		t.check(is_equal_approx(pen.pool.blood_debt_total-debt,health),"one physical payment")
		if t.check(await until(HZ*2,func():return notes.has("wet_body")),"a paid cut woke the nearest solid bench"):
			var body: Node = c.walkers[0]
			t.check(body.origin_id==notes.wet_body and _slots(m,0)==1,"one real body and one summon slot")
			t.check(is_equal_approx(float(notes.start_hp),float(c.cfg.tool_hp)*(0.54+clampf(float(body.items[0].k),0.21,1.0)*0.46)*Tuning.f("combo.payload_share")),"only the animation share of a normal tool's health")
			if t.check(await until(HZ*3,func():return hits.size()>=2),"the wet chair scuttled into a real second hit"):
				t.check(hits[0].h.kind=="cut" and hits[1].h.kind=="blunt" and hits[1].h.wet>0.0 and hits[1].h.get_meta(&"origin_piece",0)==notes.wet_body,"wet follow-up is separate from the paid dart")
				t.check(hits[1].h.caster_id==0 and c.left_for(f)>=-0.001 and RuneTrap.claim_control(f,0.1),"right sender, no extra budget or grip")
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


func test_water_buys_time_but_air_fire_and_necromancy_remove_the_actual_walker() -> void:
	for school: String in ["air","fire","necromancy"]:
		var m := await duel()
		await lane(m,6.19,5.0)
		var f := m.wizard(1).f
		t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ*2,func():return notes.has("wet_body")),"actual wet summon"):
				var body: Node = c.walkers[0]
				var end: float = body.dries
				pairs_of(m).touch("water","bolt",body.global_position)
				t.check(notes.has("rewet") and body.dries>end and body.dries<=body.finish_at,"a real splash bought bounded time")
				pairs_of(m).touch(school,"bolt",body.global_position)
				t.check(_slots(m,0)==0 and notes.has("unbound" if school=="necromancy" else "dried"),"the wet object stopped immediately")
				await Kit.steps(self,HZ)
				t.check(not notes.has("ram"),"no late second hit")
		await Kit.close(self,m)


func test_when_the_slots_are_full_only_the_entry_cut_happens() -> void:
	var m := await duel()
	await lane(m,6.38,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	for i: int in Tuning.i("duel.max_summons"):
		var seat := Node.new()
		seat.set_meta(&"raised_by",m.wizard(0).f.get_instance_id())
		m.court.add_child(seat)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ*2)
		t.check(hits.size()==1 and notes.has("pressure") and notes.has("full") and not notes.has("wet_body"),"actual dart, no extra summon or double payment")
	await Kit.close(self,m)


func _rejected_blood(tag: String,order: String,guard: String) -> void:
	var m := await duel()
	await lane(m,6.52,5.0)
	var f := m.wizard(1).f
	var wound: VoxelPart = f.arm.L.fore
	wound.bleed = 0.74
	var evidence := {}
	var result := []
	m.court.hits.landed.connect(func(h: HitEvent,target: Fighter,part: VoxelPart,res: Dictionary):
		if target==f and h.get_meta(&"pair","")==order:
			result.append({"res":res,"ev":h,"part":part}))
	var c := await cast_pair(m,BOOK[tag],"bolt",f.torso.global_position)
	if windy_paid(c,tag,"bolt"):
		var notes: Dictionary = c.told
		var previous := f.untouchable
		var serial: int = c.cast_id
		# The projectile has to earn a real queued body contact. Stage
		# the defender independently before Fighter tests that impact.
		var observe := func(target: Fighter) -> void:
			if target!=f:
				return
			for row: Dictionary in m.court.hits._q:
				if row.f!=f or row.get("cast",-1)!=serial or row.ev.get_meta(&"pair","")!=order:
					continue
				evidence["ev"] = row.ev
				evidence["part"] = row.part
				if guard=="stone":
					evidence["set"] = Stone.petrify(f,"torso",-1,null,true) and row.part.stone
				elif guard=="shield":
					var side := "L" if f.weapons.L==null else "R"
					if f.weapons[side]!=null:
						return
					f.equip(side,Data.preset("roundShield"))
					var shield: Weapon = f.weapons[side]
					if not is_instance_valid(shield) or not shield.is_shield or shield.holder!=f:
						return
					var box := shield.local_box()
					var center: Vector3 = row.ev.point-SpellHits.dir_of(row.ev)*0.26*f.S
					shield.global_position = center-shield.global_basis*box.get_center()
					evidence["set"] = box.has_point(shield.to_local(center))
				else:
					f.untouchable = true
					evidence["set"] = f.untouchable
				return
		c.body_affected.connect(observe,CONNECT_ONE_SHOT)
		var arrived := await until(HZ,func():return not result.is_empty())
		f.untouchable = previous
		t.check(evidence.get("set",false),guard+" prepared against an actual queued contact")
		if t.check(arrived and result.size()==1,guard+" one paid impact entered the body resolver"):
			t.check(result[0].ev==evidence.get("ev") and result[0].part==evidence.get("part"),guard+" identical receipt and part")
			t.check(result[0].res.get("blocked",false) and bool(result[0].res.get("stone",false))==(guard=="stone"),guard+" normal body rejection")
		await Kit.steps(self,HZ)
		t.check(notes.has("pressure") and not notes.has("flush") and not notes.has("ruby") and not notes.has("wet_body"),tag+" no secondary body effect through the rejection")
		t.check(not wound.has_meta(&"ord_bloodstone") and wound.bleed>0.0,tag+" original wound remains unclaimed")
		t.check(_slots(m,0)==0,tag+" no free summon")
	await Kit.close(self,m)


func test_the_shielded_wound_cannot_feed_a_new_crystal() -> void:
	await _rejected_blood("bloodstone","alchemy+blood","shield")


func test_no_living_furniture_from_a_rejected_entry_cut() -> void:
	await _rejected_blood(ID,ORDER,"shield")


func _bare_loadout(f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_zero_approx(f.armor_weight()):
		return false
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			for ad: Dictionary in p.get_meta(&"armor",[]):
				if not Fighter._cosmetic(String(ad.id)):
					return false
	return true
