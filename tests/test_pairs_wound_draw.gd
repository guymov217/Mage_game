extends "res://tests/vein_draw_kit.gd"
const ID := "wound_draw"
const ORDER := "blood+chaos"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await vein_ward(ID,ORDER)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"wall")


func test_actual_moving_target() -> void:
	var m := await duel({"seed":vein_seed(ORDER,"metal")})
	await lane(m,5.7,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.24,first))
	if t.check(ci.charged(),"the ordinary duel has a charged Bolt"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.48)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"the rival moved before release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(HZ,func():return not hits.is_empty()),"the paid cast reached the moving rival")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()==1 and notes.has("pressure"),"a real moving target took the rolled contact")
	await Kit.close(self,m)


func test_real_shield_and_sleeve_receipts() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_only_available_native_cards_and_a_readable_hint() -> void:
	vein_audit(ORDER)


func test_counter_must_reach_the_physical_cast() -> void:
	await vein_stop(ID,ORDER)


func test_a_prior_wound_changes_the_weights_not_the_body() -> void:
	var cfg: Dictionary = Tuning.value(Pairs.table()[ORDER].tuning)
	var all := Veins.pool(Pairs.table(),"bolt",false,true)
	var reactive: Array = Tuning.value("combo.chaos.blood_targets")
	var low := 0
	var high := 0
	for i in range(1,1601):
		if Veins.draw(all,cfg,41,i,false,0).id in reactive:
			low += 1
		if Veins.draw(all,cfg,41,i,false,3).id in reactive:
			high += 1
	t.check(low>0 and high>2*low and high<1520,"open wounds strongly bias but never force a contact")
	t.eq(Veins.marked(all,3),Veins.marked(all,8),"a limb cannot make the deck unbounded")


func test_clean_aim_uses_the_paid_arm_and_expensive_school_charges_mana() -> void:
	var m := await lab_match(BOOK[ID],{"seed":vein_seed(ORDER,"time")})
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		vein_paid(c,ORDER)
		t.check(c.ticket.marks.parts.is_empty() and c.spec.mana_cost>0.0 and c.settled=="blood+time","a clean foe pays no bias and Time is not free")
		var art := []
		c._marks(art)
		t.check(not art.is_empty() and c.sites.is_empty(),"the healthy rival gives no false wound clue")
	await Kit.close(self,m)


func test_only_the_aimed_opponent_shows_the_colour() -> void:
	var m := await lab_match(BOOK[ID],{"seed":vein_seed(ORDER,"metal","bolt",false,1)})
	await lane(m,7.08,5.0)
	var f := m.wizard(1).f
	f.torso.bleed = 1.2
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		vein_paid(c,ORDER)
		t.check(c.ticket.marks.target==f.get_instance_id() and c.sites.has(f.torso),"the visible enemy cut earned the hint")
		f.torso.bleed = 0.0
		f.torso.artery = 0.0
		t.check(not c._bright(f.torso),"a healed wound goes dark without changing the projectile")
	await Kit.close(self,m)
