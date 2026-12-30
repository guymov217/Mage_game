extends "res://tests/brass_draw_kit.gd"
const ID := "patchwork"
const ORDER := "chaos+alchemy"
var _trade_lane := false


# The normal clutter fixture puts a bench across the side gate of the
# Space + Alchemy card. Keep the same two donors and the same card.
# Only for the gate trials, stand the benches behind the two hands on
# the native trade lane so the mouth can test its entire aperture.
func _form(id: String, form: String) -> void:
	_trade_lane = form in ["bolt","rune"]
	await super(id,form)
	_trade_lane = false


func lane(m: DuelMatch,gap := 10.0,z := 2.6) -> void:
	await super(m,gap,5.0 if _trade_lane else z)


func _bench(m: DuelMatch,at: Vector3) -> Breakable:
	if _trade_lane:
		var seat := 0 if at.x<0.0 else 1
		var axis := Vector3.LEFT if seat==0 else Vector3.RIGHT
		at = foot_of(m.wizard(seat).f)+axis*1.17
	return super(m,at)


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	_trade_lane = true
	await from_the_other_seat([ID])
	_trade_lane = false
	await brass_ward(ID,ORDER)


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
		t.eq(offer.call(),"rune","catch a runner")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_actual_moving_target() -> void:
	var m := await duel({"seed":brass_seed(ORDER,"water")})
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
			t.check(hits.size()>=1 and hits.size()<=3 and notes.has("pressure"),"a real moving target took the rolled contact")
	await Kit.close(self,m)


func test_real_shield_and_sleeve_receipts() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_registered_native_draws_and_their_tell() -> void:
	brass_audit(ORDER)


func test_false_trace_still_pays_for_the_true_body_and_local_quilt() -> void:
	var m := await duel({"seed":brass_seed(ORDER,"water","bolt",false,true)})
	await lane(m,6.37,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		brass_paid(c,ORDER)
		var notes: Dictionary = c.told
		t.check(c.hint!="water" and c.settled=="water+alchemy","wrong hint and correct launch")
		if t.check(await until(HZ*2,func():return notes.has("stitched")),"a wardrobe contact after the real water hit"):
			var q: Dictionary = c.quilts[f.get_instance_id()]
			t.check(q.blocks.size()>=2 and not q.live.is_empty() and hits.size()==1,"two or more independently rolled squares and only one body hit")
			var p: VoxelPart = q.p
			var before := p.mass
			var kg: float = q.kg
			pairs_of(m).alchemy_contact(p.to_global(q.lp))
			t.check(notes.has("undone") and not f.has_meta(&"ord_quilt") and is_equal_approx(before-p.mass,kg),"reverse Alchemy restores the exact weight")
	await Kit.close(self,m)


func test_material_table_is_seeded_and_retains_special_responses() -> void:
	const Palette := preload("res://scripts/duel/pairs/quilt_blocks.gd")
	var all: Dictionary = Tuning.value("combo.chaos.alchemy_blocks")
	t.eq(all.size(),28,"one material entry per designed school including Reforge")
	t.check(Palette.material(all.ice).breaks and Palette.material(all.light).breaks and not Palette.material(all.animation).breaks,"glass and mirror shatter before iron")
	t.check(Palette.material(all.fire).metal and Palette.material(all.shadow).burns,"conduction and flammability use distinct properties")
	t.check(Palette.material(all.gravity).mass>Palette.material(all.air).mass*100,"lead and feather contribute different masses")
	var seen := {}
	for i in 840:
		var key := Vector3i(i,1,0)
		var block := Palette.draw(key,841,271)
		t.check(block==Palette.draw(key,841,271),"a local square does not change during motion")
		seen[block.name] = true
	for mat: String in all.values():
		t.check(seen.has(mat),"material remains reachable "+mat)


func test_worn_squares_respond_to_real_contacts_then_torn_clothing_drops_the_load() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still","seed":brass_seed(ORDER,"water","imbue")})
	await lane(m,6.47,5.0)
	var f := m.wizard(0).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue") and t.check(c.quilts.has(f.get_instance_id()),"a self-coat contains real squares"):
		var q: Dictionary = c.quilts[f.get_instance_id()]
		var p: VoxelPart = q.p
		var i: int = q.live.keys()[0]
		var a := p.to_global(q.live[i])
		var mat: String = q.blocks[q.index[i]].name
		var hit := f.apply_hit(p,{"point":a,"dir":a.direction_to(p.global_position),"type":"blunt","impulse":1.96,"hardness":0.47,"nosever":true,"bone_safe":true})
		t.check(hit.get("quilt","")==mat,"a blow reads the actual coloured square")
		q.cloth.open_all(PackedInt32Array(q.live.keys()))
		await Kit.steps(self,2)
		t.check(not f.has_meta(&"ord_quilt") and c.conductor(f)==null,"torn cells leave no magnetic path or mass claim")
	await Kit.close(self,m)


func test_time_rewind_reaches_the_active_body_before_a_patch_can_attach() -> void:
	var m := await duel({"seed":brass_seed(ORDER,"water")})
	await lane(m,9.11,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(is_instance_valid(c.actor) and c.actor.spec.subject=="water" and not c.actor.thrown.is_empty(),"a physical Chaos body"):
		var notes: Dictionary = c.told
		var p: SolidPieces.Piece = c.actor.thrown[0]
		t.check(p.in_flight() and p.caster==m.wizard(0).f and p.cast==c.cast_id and p.school=="chaos","the paid body belongs to the native child")
		pairs_of(m).touch("time","bolt",p.pos)
		await Kit.steps(self,HZ)
		t.check(notes.has("rewound") and hits.is_empty() and not f.has_meta(&"ord_quilt"),"no residual quilt or unpaid follow-up")
	await Kit.close(self,m)


func test_an_earlier_roll_by_the_same_hand_cannot_take_this_contact() -> void:
	var m := await duel({"seed":brass_seed(ORDER,"water")})
	await lane(m,6.37,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var hits := gravity_hits(m,f,ORDER)
	var tested := []
	# Listen before the native actor connects its settle callback. Only the
	# ownership guard sees the stale header. The actual strike is never altered.
	m.court.hits.landed.connect(func(h: HitEvent,who: Fighter,p: VoxelPart,res: Dictionary) -> void:
		if who!=f or h.caster_id!=m.wizard(0).f.slot or h.get_meta(&"pair","")!=ORDER:
			return
		var body: Node = pairs_of(m).last
		if not is_instance_valid(body) or body.source!=m.wizard(0).f or h.get_meta(&"ord_quilt_cast",-1)!=body.cast_id:
			return
		var stale := HitEvent.new()
		stale.caster_id = h.caster_id
		stale.point = h.point
		stale.set_meta(&"pair",ORDER)
		stale.set_meta(&"ord_quilt_cast",body.cast_id-1)
		body._settle(stale,f,p,res)
		tested.append(not body.told.has("stitched") and not f.has_meta(&"ord_quilt")))
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(is_instance_valid(c.actor),"ordinary paid native body"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("stitched")),"the native hit alone earned its colour"):
			t.eq(tested,[true],"stale serial was rejected during the actual first strike")
			t.check(hits.size()==1 and hits[0].h.get_meta(&"ord_quilt_cast",-1)==c.cast_id,"one genuine paid ledger event")
	await Kit.close(self,m)


func test_blood_roll_splits_the_original_quote_and_shares_one_real_arm_wound() -> void:
	var m := await duel({"seed":brass_seed(ORDER,"blood")})
	await lane(m,6.37,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var amount := float(Grammar.extras(c.spec).get("blood_price",0.0))
		var base := float(Grammar.school("blood").base_cost)
		var extra := float(c.ticket.price.base)-base
		t.check(c.ticket.blood and amount>0.0 and extra>0.0 and c.ev.wound_bleed>0.0 and not c.ev.has_meta(&"paid_from_bowl"),"one personal wound and a positive top-up")
		t.check(is_equal_approx(c.spec.mana_cost,extra*amount/(base*Tuning.f("blood.debt_rate"))),"mana pays only for the more expensive school")
		brass_paid(c,ORDER)
		t.check(c.plays.size()==1 and c.actor.spec.subject=="blood" and c.actor.ev.stroke==c.ev.stroke and c.actor.ev.wound_bleed==c.ev.wound_bleed,"the rolled body inherited the same paid forearm event")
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
