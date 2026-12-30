extends "res://tests/bloom_draw_kit.gd"
const ID := "growing_lot"
const ORDER := "chaos+life"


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
		t.eq(offer.call(),"rune","root a runner")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_actual_moving_target() -> void:
	var m := await duel({"seed":bloom_seed(ORDER,"water")})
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


func test_a_wrong_trace_still_casts_the_single_registered_body_and_real_grip() -> void:
	var m := await duel({"seed":bloom_seed(ORDER,"water","bolt",false,true)})
	await lane(m,7.13,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		bloom_paid(c,ORDER)
		var notes: Dictionary = c.told
		t.check(c.hint!="water" and c.settled=="water+life" and c.thrown.size()==1 and c.thrown[0].school=="chaos","a real, non-deflecting body with a false hint")
		if t.check(await until(HZ*2,func():return hits.size()==1),"the native living water hit"):
			t.check(notes.has("pressure") and c.actor.spec.subject=="water" and not notes.has("reknit"),"one body impact, no summoning from the trace")
	await Kit.close(self,m)


func test_a_blood_body_uses_its_one_real_open_cut() -> void:
	var m := await duel({"seed":bloom_seed(ORDER,"blood")})
	await lane(m,5.7,5.0)
	var f := m.wizard(1).f
	var pen: Caster = m.casters[0]
	var debt := pen.pool.blood_debt_total
	# The live Transfusion synchronizes its remaining cut each tick.
	# Compare the two receipts at native handoff, before any healing.
	var handoff := []
	pairs_of(m).child_entered_tree.connect(func(roll: Node) -> void:
		if roll.get_script()!=preload("res://scripts/duel/pairs/growing_lot.gd") or roll.source!=m.wizard(0).f:
			return
		roll.child_entered_tree.connect(func(transfer: Node) -> void:
			if transfer.get_script()!=preload("res://scripts/duel/pairs/blood_gift.gd"):
				return
			var held: CastEvent = roll.ev
			var received: CastEvent = transfer.ev
			handoff.append({"id":transfer.get_instance_id(),"cut":held.open_cut,"debt":held.blood_debt,
				"same":received!=held and transfer.source==roll.source and received.stroke==held.stroke
					and transfer.cast_id==roll.cast_id and transfer.trial_id==roll.trial_id
					and received.caster==held.caster and received.open_cut==held.open_cut
					and received.blood_debt==held.blood_debt and received.wound_bleed==held.wound_bleed})))
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		bloom_paid(c,ORDER)
		t.check(c.ticket.blood and handoff.size()==1 and handoff[0].same and handoff[0].cut>0.0
			and handoff[0].debt>0.0 and handoff[0].debt==c.ev.blood_debt and is_instance_valid(c.actor)
			and handoff[0].id==c.actor.get_instance_id() and c.actor.ev.open_cut<=handoff[0].cut
			and float(c.actor.told.get("supply",0.0))>0.0 and c.actor.told.supply<=handoff[0].cut,
			"a genuine payment travelled with the Transfusion: "+str(handoff))
		t.check(is_equal_approx(pen.pool.blood_debt_total-debt,c.ev.blood_debt),"no second bill on the child")
		t.check(await until(HZ*2,func():return hits.size()==1),"one real enemy hit")
	await Kit.close(self,m)


func test_nova_reserves_the_recipient_and_does_not_injure_a_friend() -> void:
	var m := await duel({"seed":bloom_seed(ORDER,"water","nova")})
	await lane(m,2.18,5.0)
	var f := m.wizard(1).f
	for who: Fighter in [f,m.wizard(0).f]:
		who.set_meta(&"duel_side",0)
		who.set_meta(&"duel_players",4)
	var p: VoxelPart = f.arm.L.fore
	p.artery = 1.07
	var hits := gravity_hits(m,f,ORDER)
	var before := _voxels(f)
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		bloom_paid(c,ORDER)
		var notes: Dictionary = c.told
		t.check(c.actor.ev.get_meta(&"ord_bloom_patient",0)==f.get_instance_id(),"the native recipient is the ally in this room")
		t.check(await until(HZ*2,func():return notes.has("rinsed")),"the native wave reached its recipient")
		t.check(hits.is_empty() and before==_voxels(f) and p.artery==0.0,"the wash mended without friendly injury")
	await Kit.close(self,m)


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
