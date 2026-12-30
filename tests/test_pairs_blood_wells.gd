extends "res://tests/root_floor_kit.gd"
const ID := "blood_wells"
const ORDER := "blood+gravity"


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
	var health := price*12.0/16.0*Tuning.f("blood.debt_rate")
	t.check(ex.get("well_price",false) and is_equal_approx(c.ev.blood_debt,health),"one adjusted health share")
	t.check(is_equal_approx(c.spec.mana_cost,price*4.0/16.0),"only the higher school premium is mana")
	t.check(is_equal_approx(pen.pool.blood_debt_total-before,health),"no second health bill")


func _well(mode: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.37,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var at := foot_of(f)
	var pen: Caster = m.casters[0]
	var cost := pen.pool.blood_debt_total
	var table: Node = pairs_of(m)
	var bank: Node = preload("res://scripts/duel/pairs/blood_ledger.gd").ensure(table)
	var here := at+Vector3.BACK*1.18
	var near_ := at+Vector3.BACK*2.11
	var far_ := at+Vector3.LEFT*6.7
	var c := await cast_pair(m,BOOK[ID],"bolt",here if mode!="life" else f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		_price(c,pen,cost)
		var notes: Dictionary = c.told
		if mode=="life":
			c.felt("life",c.casting_arm().global_position,0.46,1.0,c.ev.tip)
			await Kit.steps(self,HZ)
			t.check(notes.has("sealed") and not notes.has("tug") and not notes.has("splash_well"),"closing the original price stops the shot")
		else:
			if mode=="immune":
				t.check(RuneTrap.claim_control(f,1.31),"a previous restraint owns this body")
			if mode=="donors":
				bank._pool({"at":near_+UP*0.51,"donor":f.get_instance_id(),"v":0.38})
				bank._pool({"at":far_+UP*0.51,"donor":c.source.get_instance_id(),"v":0.43})
			if t.check(await until(HZ,func():return notes.has("splash_well")),"the paid floor impact leaves a temporary dimple"):
				if mode=="donors":
					t.check(notes.has("blood_well") and c.dimples.any(func(q):return not q.own and (q.at-near_).length()<0.23),"a second real donor pulls")
					t.check(not c.dimples.any(func(q):return (q.at-far_).length()<0.4),"a distant pool does not")
				elif mode=="immune":
					await Kit.steps(self,HZ)
					t.check(not notes.has("tug"),"no second grip in an immunity window")
				elif t.check(await until(HZ/3,func():return notes.has("tug")),"the near foot is dragged"):
					var id := f.get_instance_id()
					t.check(c.spent.size()==1 and c.well_haul.has(id),"one allowance for one body")
					if mode=="float":
						c.felt("levitation",f.torso.global_position,0.53,1.0,c.ev.tip)
						t.check(c.well_haul.is_empty() and notes.get("released")==id,"a real lift frees that target")
					else:
						var from := f.torso.global_position
						await Kit.steps(self,12)
						t.check((f.torso.global_position-from).dot((here-from).slide(UP).normalized())>0.008,"a clean floor still tugs toward the splash")
					await Kit.steps(self,HZ)
					t.check(not is_instance_valid(c) or c.well_haul.is_empty(),"no lingering leash")
	await Kit.close(self,m)


func test_new_splash_pulls_without_creating_a_blood_reserve() -> void:
	await _well("clean")


func test_existing_donor_pools_only_within_reach() -> void:
	await _well("donors")


func test_levitation_ends_the_tug() -> void:
	await _well("float")


func test_one_control_per_body() -> void:
	await _well("immune")


func test_closing_the_blood_payment_ends_the_dart() -> void:
	await _well("life")


func test_imprint_stays_on_the_actual_attacker() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,true)
	await windy_beast(ID,false)


func test_all_four_story_premiums_require_one_real_blood_charge_and_mana() -> void:
	for tag: String in ["blood_wells","pooling","ruby","red_springs"]:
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


func _bare_loadout(f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_zero_approx(f.armor_weight()):
		return false
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			for ad: Dictionary in p.get_meta(&"armor",[]):
				if not Fighter._cosmetic(String(ad.id)):
					return false
	return true
