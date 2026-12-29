extends "res://tests/root_floor_kit.gd"
const ID := "blood_gift"
const ORDER := "blood+life"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"rune")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func test_health_and_mana_pay_different_parts_of_the_same_price() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.46,5.0)
	var pen: Caster = m.casters[0]
	var before := pen.pool.blood_debt_total
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var ev: CastEvent = c.ev
		var ex := Grammar.extras(ev.spec)
		var price := 1.0
		for key: String in ex.cost_parts:
			price *= float(ex.cost_parts[key])
		var vein := price*12.0/18.0*Tuning.f("blood.debt_rate")
		t.check(ex.get("gift_price",false) and not ex.get("hound_price",false),"one blood gift ticket")
		t.check(is_equal_approx(ev.spec.mana_cost,price*6.0/18.0),"only the excess base in mana")
		t.check(is_equal_approx(ev.blood_debt,vein) and is_equal_approx(pen.pool.blood_debt_total-before,vein),"one real arm wound")
		t.check(c.allowance>0.0 and c.allowance<=ev.wound_bleed+0.0001,"healing never exceeds the paid wound")
		var dry := ManaPool.new()
		dry.mana = ev.spec.mana_cost*0.3
		t.check(is_equal_approx(dry.spend(ev.spec),vein+ev.spec.mana_cost*0.7) and is_zero_approx(dry.mana),"no second charge for the missing mana")
	await Kit.close(self,m)


func test_both_beam_prices_are_debited_once() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.21,5.0)
	var ci := m.court.caster
	var pen: Caster = m.casters[0]
	var c := await cast_pair(m,BOOK[ID],"beam",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var ex := Grammar.extras(c.spec)
		var before := pen.pool.blood_debt_total
		var start := pen.pool.mana
		var ratio := float(ex.beam_blood_per_s)/maxf(0.001,float(ex.beam_mana_per_s))
		await Kit.steps(self,17)
		t.check(start>pen.pool.mana and pen.pool.blood_debt_total>before,"two continuing shares")
		t.check(absf(pen.pool.blood_debt_total-before-(start-pen.pool.mana)*ratio)<0.002,"the same ratio each tick")
	ci.unpress(ci.wand_hand())
	await Kit.close(self,m)


func test_the_dart_closes_its_own_cut_and_no_previous_flow() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.4,5.0)
	var f := m.wizard(1).f
	var result := []
	m.court.hits.landed.connect(func(h: HitEvent,target: Fighter,p: VoxelPart,_res: Dictionary):
		if target==f and h.get_meta(&"pair","")==ORDER:
			result.append({"prior":h.get_meta(&"gift_preserved",Vector2(-1.0,-1.0)),"after":Vector2(p.bleed,p.artery)}))
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed:
			p.artery = 0.23
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		if t.check(await until(HZ,func():return result.size()==1),"one actual blood dart"):
			t.check(result[0].prior.y>0.0 and result[0].after.is_equal_approx(result[0].prior),"old arterial flow survives")
	await Kit.close(self,m)


func test_an_ally_receives_one_paid_dose_instead_of_a_blow() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	for body: Fighter in [f,m.wizard(0).f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	f.torso.artery = 1.8
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not marks.has("pressure"),"an ally takes no dart damage")
		t.check(marks.get("mended",0.0)>0.0 and marks.mended<=marks.supply+0.0001,"a finite transfer")
	await Kit.close(self,m)


func _interrupted(by_life: bool) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,10.0,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"a live projectile"):
		var marks: Dictionary = c.told
		if by_life:
			c.felt("life",c.casting_arm().global_position,0.23,1.0,f.torso.global_position)
		else:
			c.flame(c.thrown[0].pos,0.33)
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and marks.has("starved" if by_life else "cauterized"),"the counter pre-empts the cut")
	await Kit.close(self,m)


func test_life_seals_the_source() -> void:
	await _interrupted(true)


func test_fire_cuts_the_live_stream() -> void:
	await _interrupted(false)
