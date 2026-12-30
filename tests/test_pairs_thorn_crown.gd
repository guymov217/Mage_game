extends "res://tests/root_floor_kit.gd"
const ID := "thorn_crown"
const ORDER := "blood+metal"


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
	var health := price*12.0/13.0*Tuning.f("blood.debt_rate")
	t.check(ex.get("thorn_price",false) and is_equal_approx(c.ev.blood_debt,health),"one adjusted health share")
	t.check(is_equal_approx(c.spec.mana_cost,price/13.0),"only the higher school premium is mana")
	t.check(is_equal_approx(pen.pool.blood_debt_total-before,health),"no second health bill")


func _wield(case_: String) -> void:
	var metal := case_!="oak"
	var m := await duel({"wands":[0,2 if metal else 0]})
	await lane(m,5.82,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var w := m.wizard(1).held_wand()
	var layer := w.collision_layer
	var mask := w.collision_mask
	var pen: Caster = m.casters[0]
	var debt := pen.pool.blood_debt_total
	var hits := gravity_hits(m,f,ORDER)
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,pen,BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.23,first))
	if not t.check(m.court.caster.charged(),"a real charged dart"):
		await Kit.close(self,m)
		return
	if case_!="empty":
		var a := foot_of(f)+Vector3.BACK*1.13+Vector3.UP*0.151
		var piece := m.court.solid.spawn({"mat":"metal_ingot","school":"metal","size_m":0.23,"mass_kg":1.22,
			"kind":"blunt","caster":f,"pos":a,"vel":Vector3.ZERO,"can_sever":false})
		piece.state = SolidPieces.REST
		piece.ground = true
	aim_at(m,f.torso.global_position)
	await tap(m.court,m.court.caster.wand_hand())
	await Kit.steps(self,1)
	var c: Node = pairs_of(m).last
	if windy_paid(c,ID,"bolt"):
		_price(c,pen,debt)
		var notes: Dictionary = c.told
		if case_ in ["oak","empty"]:
			await Kit.steps(self,HZ)
			t.check(hits.size()==1 and not notes.has("disarmed") and w.holder==f,"blood hit alone without both iron parts")
		elif t.check(await until(HZ,func():return notes.has("disarmed")),"the same iron wand leaves the hand"):
			t.check(w.holder==null and w.freeze and w.has_meta(&"ord_thorn_crown"),"original object is in transit")
			t.check(float(notes.distance)>0.17 and float(notes.distance)<=Tuning.f("combo.disarm_max_m")+0.01,"bounded travel")
			t.check(not RuneTrap.claim_control(f,0.07),"one shared claim")
			if case_=="spark":
				c.spark(w.global_position,0.51)
				t.check(notes.has("scrambled"),"lightning collapses the crown")
			elif case_=="cancel":
				c.retire()
			elif case_=="remote":
				await Kit.steps(self,ceili(float(c.cfg.fall_s)*HZ)+2)
				var side: String = c.crowns[f.get_instance_id()].side
				t.check(f.pick_up(side,w),"a remote catch is possible")
				await Kit.steps(self,2)
			if t.check(await until(2*HZ,func():return w.holder==f),"the wand returns without being duplicated"):
				t.check(w==m.wizard(1).held_wand() and not w.freeze and w.collision_layer==layer and w.collision_mask==mask,"original collision settings")
				t.check(not w.has_meta(&"ord_thorn_crown") and not notes.has("pricked"),"no cut on safe return")
	await Kit.close(self,m)


func test_wooden_wand_stays_held() -> void:
	await _wield("oak")


func test_no_iron_to_disarm_toward() -> void:
	await _wield("empty")


func test_wait_for_safe_recovery() -> void:
	await _wield("recall")


func test_lightning_immediately_frees_the_same_weapon() -> void:
	await _wield("spark")


func test_teardown_restores_collision_and_ownership() -> void:
	await _wield("cancel")


func test_an_indirect_recall_avoids_the_bristles() -> void:
	await _wield("remote")
