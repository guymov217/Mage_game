extends "res://tests/root_floor_kit.gd"
const ID := "pooling"
const ORDER := "gravity+blood"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"rune")


func test_before_the_fixed_strike() -> void:
	await gravity_warning(ID,ORDER)


func _price(c: Node,pen: Caster,before: float) -> void:
	var ex := Grammar.extras(c.spec)
	var price := 1.0
	for factor: float in ex.cost_parts.values():
		price *= float(factor)
	var health := price*12.0/16.0*Tuning.f("blood.debt_rate")
	t.check(ex.get("pool_price",false) and is_equal_approx(c.ev.blood_debt,health),"one adjusted health share")
	t.check(is_equal_approx(c.spec.mana_cost,price*4.0/16.0),"only the higher school premium is mana")
	t.check(is_equal_approx(pen.pool.blood_debt_total-before,health),"no second health bill")


func _pool(mode: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var pen: Caster = m.casters[0]
	var payment := pen.pool.blood_debt_total
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		_price(c,pen,payment)
		var notes: Dictionary = c.told
		if mode=="immune":
			t.check(RuneTrap.claim_control(f,1.6),"a previous grip is still live")
			await Kit.steps(self,HZ)
			t.check(not notes.has("pooled") and hits.size()==1,"one initial strike without a second control")
		elif t.check(await until(HZ*2,func():return notes.has("pooled")),"the marked feet stayed in the drop"):
			var high := f.head
			var low: VoxelPart = f.by_name.shinL
			t.check(f.slow_factor<1.0 and f.slow_timer>0.0 and f.has_meta(&"ord_pooling"),"a real movement change")
			high.bleed = 0.87
			low.bleed = 0.87
			if mode=="flow":
				var a := high.bleed_step(0.0,0.016,0.7,0.0,0.0)
				var b := low.bleed_step(0.0,0.016,0.7,0.0,0.0)
				t.check(a<0.87 and a>0.0 and b>0.87 and is_equal_approx(high.bleed,low.bleed),"only the effective rates swap")
			elif mode=="clean":
				low.bleed = 0.0
				t.eq(low.bleed_step(0.0,0.016,0.7,0.0,0.0),0.0,"no invented lower wound")
			elif mode=="cap":
				low.bleed = Tuning.f("blades.wound_bleed_cap")-0.3
				t.check(low.bleed_step(0.0,0.016,0.7,0.0,0.0)<=Tuning.f("blades.wound_bleed_cap")+0.001,"the wound cap still holds")
			elif mode=="lift":
				c.felt("levitation",f.torso.global_position,0.43,1.0,c.ev.tip)
				t.check(notes.has("unweighted") and not f.has_meta(&"ord_pooling"),"the contacted body is freed")
			else:
				f.teleport(foot_of(f)+Vector3.BACK*3.1,true)
			await Kit.steps(self,HZ*2)
			t.check(not f.has_meta(&"ord_pooling") and f.slow_timer<=0.0 and hits.size()==1,"the owner and slow vanish without a second strike")
	await Kit.close(self,m)


func test_opposite_wound_rates() -> void:
	await _pool("flow")


func test_clean_lower_limb_does_not_bleed() -> void:
	await _pool("clean")


func test_serrated_ceiling_remains() -> void:
	await _pool("cap")


func test_levitation_frees_the_legs() -> void:
	await _pool("lift")


func test_walking_clear_stops_the_drain() -> void:
	await _pool("step")


func test_grip_immunity_keeps_the_warning_but_prevents_slow() -> void:
	await _pool("immune")


func _bare_loadout(f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_zero_approx(f.armor_weight()):
		return false
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			for ad: Dictionary in p.get_meta(&"armor",[]):
				if not Fighter._cosmetic(String(ad.id)):
					return false
	return true
