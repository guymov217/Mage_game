extends "res://tests/bloom_draw_kit.gd"
const ID := "late_bloom"
const ORDER := "life+chaos"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await bloom_ward(ID,ORDER)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"wall")


func test_actual_moving_target() -> void:
	var m := await duel({"seed":bloom_seed(ORDER,"arcane")})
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


func test_registered_native_draws_and_their_tell() -> void:
	bloom_audit(ORDER)


func test_time_and_fire_must_reach_the_paid_body() -> void:
	await bloom_stop(ID,ORDER)


func test_a_sealed_pod_opens_in_the_right_colour_before_the_live_hit() -> void:
	var m := await duel({"seed":bloom_seed(ORDER,"arcane")})
	await lane(m,9.13,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		bloom_paid(c,ORDER)
		var notes: Dictionary = c.told
		t.check(c.hint=="chaos" and not notes.has("bloom") and c.settled=="life+arcane","sealed at the wand")
		if t.check(await until(HZ,func():return notes.has("bloom")),"a truthful bud opened"):
			t.check(notes.bloom=="arcane" and hits.is_empty() and notes.bloom_at.distance_to(c.ev.tip)>1.21,"the warning rode a real seed before contact")
			t.check(await until(HZ,func():return notes.has("parasite") and hits.size()==1),"native Life Seal received the only wound")
	await Kit.close(self,m)


func test_a_still_redirectable_hand_excludes_hostile_contact_on_the_friendly_lane() -> void:
	var m := await duel({"seed":bloom_seed(ORDER,"arcane","bolt",true)})
	await lane(m,6.33,5.0)
	var f := m.wizard(1).f
	for who: Fighter in [f,m.wizard(0).f]:
		who.set_meta(&"duel_side",0)
		who.set_meta(&"duel_players",4)
	var hits := gravity_hits(m,f,ORDER)
	var before := _voxels(f)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(c.ticket.ally and c.settled=="life+arcane","safety and price fixed on the same hand")
		if t.check(await until(HZ,func():return notes.has("stored")),"a genuine shield reached the friend"):
			t.check(hits.is_empty() and _voxels(f)==before and not notes.has("pressure") and f.has_meta(&"ord_life_seal"),"no friendly wound")
	await Kit.close(self,m)


func test_a_blood_payload_is_not_a_second_caster_payment() -> void:
	var m := await duel({"seed":bloom_seed(ORDER,"blood")})
	await lane(m,6.11,5.0)
	var pen: Caster = m.casters[0]
	var debt := pen.pool.blood_debt_total
	var f := m.wizard(1).f
	var h := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		bloom_paid(c,ORDER)
		t.check(c.settled=="life+blood" and not c.ticket.blood and pen.pool.blood_debt_total==debt,"the Blood payload has no forearm fee")
		t.check(await until(HZ*2,func():return not h.is_empty()),"a paid leech reached the enemy")
	await Kit.close(self,m)


func test_paid_bloom_targets_intercepted_by_a_new_summoner() -> void:
	for tag: String in [ID,"growing_lot"]:
		for seat_id: int in [0,1,2]:
			var d := await room("alchemy_toad")
			var a: Creature = d.active[0]
			var before: int = a.visual.cell_count()
			var who := a.get_instance_id()
			var mage := d.wizard.f
			mage.set_meta(&"duel_players",4)
			mage.set_meta(&"duel_side",0)
			var c := await cast_at(d,a,BOOK[tag],"bolt")
			if windy_paid(c,tag,"bolt") and t.check(c.source==mage and mage.slot==0 and is_instance_valid(c.actor),"one released native result"):
				var notes: Dictionary = c.told
				var spent: Dictionary = c.actor._given
				var hit: Dictionary = c.struck
				t.check(not hit.has(who) and c.home.can_hit(a),"a live recipient before the native contact")
				a.memory["summoner"] = seat_id
				if seat_id==2:
					t.check(await until(2*HZ,func():return not is_instance_valid(a) or not a.alive or a.visual.cell_count()<before),"the same roll may strike an opposing summon")
					t.check(hit.has(who) and notes.has("paid_off"),"a real enemy body paid off")
				else:
					await Kit.steps(self,HZ*2)
					t.check(is_instance_valid(a) and a.alive and a.visual.cell_count()==before,"the current ally kept all its cells")
					t.check(not hit.has(who) and not spent.has(who) and not notes.has("paid_off"),"no free friendly blow after the same launch")
				if is_instance_valid(a):
					a.memory.erase("summoner")
			await shut(d)


func _bare_loadout(f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_zero_approx(f.armor_weight()):
		return false
	var cells := f.armor_cells(f.by_name.keys())
	if cells.all!=0 or cells.on!=0:
		return false
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			for ad: Dictionary in p.get_meta(&"armor",[]):
				if not Fighter._cosmetic(String(ad.id)):
					return false
	return true
