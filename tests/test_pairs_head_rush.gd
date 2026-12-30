extends "res://tests/root_floor_kit.gd"
const ID := "head_rush"
const ORDER := "blood+levitation"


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
	await terrain_offer(ORDER,"wall")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func _price(c: Node,pen: Caster,before: float) -> void:
	var ex := Grammar.extras(c.spec)
	var price := 1.0
	for factor: float in ex.cost_parts.values():
		price *= float(factor)
	var health := price*12.0/14.0*Tuning.f("blood.debt_rate")
	t.check(ex.get("rush_price",false) and is_equal_approx(c.ev.blood_debt,health),"one adjusted health share")
	t.check(is_equal_approx(c.spec.mana_cost,price*2.0/14.0),"only the higher school premium is mana")
	t.check(is_equal_approx(pen.pool.blood_debt_total-before,health),"no second health bill")


func _float(case_: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.37,5.0)
	var enemy := m.wizard(1).f
	var me := m.wizard(0).f
	var f := me if case_=="coat" else enemy
	f.set_armor_pieces([])
	var pen: Caster = m.casters[0]
	var cost := pen.pool.blood_debt_total
	var hits := gravity_hits(m,enemy,ORDER)
	var form := "imbue" if case_=="coat" else "bolt"
	var c := await cast_pair(m,BOOK[ID],form,enemy.torso.global_position,0.23,1)
	if windy_paid(c,ID,form):
		_price(c,pen,cost)
		var notes: Dictionary = c.told
		var grav := f.torso.gravity_scale
		if case_=="life":
			var fore: VoxelPart = c.casting_arm()
			c.felt("life",fore.global_position,0.58,1.0,c.ev.tip)
		elif case_=="immune":
			t.check(RuneTrap.claim_control(f,1.34),"another control was first")
		if case_ in ["life","immune"]:
			await Kit.steps(self,HZ)
			t.check(not notes.has("float") and not f.has_meta(&"ord_head_rush"),"no unauthorised control")
			t.eq(hits.size(),0 if case_=="life" else 1,"life seals the carrier, immunity only stops the lift")
		elif t.check(await until(HZ,func():return notes.has("float") and f.in_air()),"one real lift"):
			var top: VoxelPart = f.head
			var low: VoxelPart = f.by_name.shinL
			t.check(f.has_meta(&"ord_head_rush") and f.get_meta(&"ord_head_rush")==c,"weightless owner")
			top.bleed = 0.93
			low.bleed = 0.93
			var upper := top.bleed_step(0.0,0.016,0.7,0.0,0.0)
			var lower := low.bleed_step(0.0,0.016,0.7,0.0,0.0)
			t.check(upper>0.93 and lower<0.93 and lower>0.0,"a high cut runs faster, the leg slower")
			t.check(is_equal_approx(top.bleed,low.bleed),"no permanent rewrite of base wounds")
			if case_=="close":
				top.bleed = 0.0
				t.eq(top.bleed_step(0.0,0.016,0.7,0.0,0.0),0.0,"a closed wound stays closed")
			if case_=="gravity":
				c.felt("gravity",f.torso.global_position,0.41,1.0,f.torso.global_position)
				t.check(notes.has("weighted") and not f.has_meta(&"ord_head_rush"),"gravity ends it within the same contact")
			else:
				t.check(await until(2*HZ,func():return not f.has_meta(&"ord_head_rush")),"bounded hold")
			t.check(is_equal_approx(grav,f.torso.gravity_scale),"no lingering gravity override")
			t.eq(hits.size(),0 if case_=="coat" else 1,"float does not strike again")
	await Kit.close(self,m)


func test_upper_and_lower_bleeding_are_opposed() -> void:
	await _float("pulse")


func test_gravity_ends_the_hold() -> void:
	await _float("gravity")


func test_close_an_upper_wound_in_flight() -> void:
	await _float("close")


func test_shared_control_immunity() -> void:
	await _float("immune")


func test_heal_the_caster_before_contact() -> void:
	await _float("life")


func test_a_coat_floats_its_wearer() -> void:
	await _float("coat")


func test_paid_lift_in_story_needs_the_live_wound_and_levitation_premium() -> void:
	for tag: String in ["head_rush"]:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var c := await cast_at(d,a,BOOK[tag],"bolt")
		if t.check(_story_receipt(c,tag,"bolt"),tag+" real paid story cast"):
			var original: CastEvent = c.ev
			var probe := CastEvent.new()
			probe.mana_before = original.mana_before
			probe.mana_after = original.mana_after
			probe.blood_debt = original.blood_debt
			probe.wound_bleed = original.wound_bleed
			t.check(probe.mana_after<probe.mana_before and probe.blood_debt>0.0 and _split_receipt(c.spec,probe),tag+" both exact shares")
			probe.mana_after = probe.mana_before
			t.check(not _split_receipt(c.spec,probe),tag+" missing premium rejected")
			probe.mana_after = original.mana_after
			probe.blood_debt *= 2.0
			t.check(not _split_receipt(c.spec,probe),tag+" doubled health cost rejected")
			probe.blood_debt = original.blood_debt
			probe.wound_bleed = 0.0
			t.check(not _split_receipt(c.spec,probe) and _story_receipt(c,tag,"bolt"),tag+" the actual wound is required and untouched")
		await shut(d)
