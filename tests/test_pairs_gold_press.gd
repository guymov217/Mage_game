extends "res://tests/dark_floor_kit.gd"
const ID := "gold_press"
const ORDER := "alchemy+lightning"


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
	await _live_clasp(ID,true)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	t.check(is_zero_approx(f.armor_weight()),"ordinary robe, no equipped armour")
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
			if t.check(await until(HZ/2,func():return notes.has("bare") or notes.has("fitting")),"a paid press settled on the actual contact"):
				t.check(notes.get("limp")==f.get_instance_id(),"even an unarmoured rival takes one brief stagger")
				if notes.has("fitting"):
					var live: Dictionary = c.presses.get(f.get_instance_id(),{})
					t.check(not live.is_empty() and live.cell.is_empty() and is_instance_valid(live.cloth) and live.kg>0.0,"only live robe threads carry the gold weight")
				else:
					t.check(notes.bare==hits.front().part and not notes.has("pinch"),"uncovered flesh takes the charge without an imaginary fitting")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()==(2 if notes.has("pinch") else 1) and notes.has("pressure"),"one entry plus a squeeze only if it took a fitting")
	await Kit.close(self,m)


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
		t.eq(offer.call(),"rune","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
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


func test_one_real_piece_gains_mass_then_restores_only_its_own_weight() -> void:
	var m := await duel()
	await lane(m,5.77,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica","manica"])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ*2,func():return notes.has("fitting") and hits.size()>=2),"bead and squeeze both landed"):
			var q: Dictionary = c.presses[f.get_instance_id()]
			var p: VoxelPart = q.p
			var charged := p.mass
			var delta: float = q.kg
			t.check(c.presses.size()==1 and delta>0.0 and hits.size()==2 and hits[1].h.has_meta(&"gold_under"),"one load on a real limb")
			t.check(hits[0].h.momentum()+hits[1].h.momentum()<=cap+0.001 and p.fracture<=1,"one paid budget, a crack at most")
			if t.check(not q.cell.is_empty(),"a real fitting"):
				var ad: Dictionary = q.cell.ad
				t.check(ad.mat=="gold" and q.live.size()>=int(ad.alive) and c.inside_gold(f,p,ad),"whole plate, not a gold patch")
				pairs_of(m).alchemy_contact(p.global_position)
				t.check(ad.mat==q.base and not ad.has("forge_owner") and not c.inside_gold(f,p,ad),"undo restores the original material")
				c.unmake(p.global_position,1.0)
				t.check(is_equal_approx(charged-p.mass,delta),"only this lease once")
	await Kit.close(self,m)


# Draw through the normal input path, then aim at the live fitting.
# The first pinch can move the arm while the second glyph is being drawn.
func _press_arc(m: DuelMatch,q: Dictionary) -> Node:
	var input := m.court.caster
	var pen: Caster = m.casters[0]
	var symbols: Array = BOOK["gold_trail"]
	var prior: Node = pairs_of(m).last
	await draw_until(m.court,pen,symbols,"bolt",func(first: int) -> Stroke: return pair_stroke(m,symbols,"bolt",0.23,first))
	if not input.charged():
		return null
	await Kit.steps(self,6)
	aim_at(m,q.p.to_global(q.lp))
	await tap(m.court,input.wand_hand())
	await Kit.steps(self,1)
	var arc: Node = pairs_of(m).last
	return arc if is_instance_valid(arc) and arc!=prior else null


func test_a_later_arc_on_the_same_fitting_pinches_again_without_repeating_limp() -> void:
	var m := await duel()
	await lane(m,5.8,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica","manica"])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ*2,func():return notes.has("pinch") and hits.size()==2),"entry and first pinch"):
			var q: Dictionary = c.presses[f.get_instance_id()]
			var mark: VoxelPart = q.p
			var first_use: Dictionary = c.used.duplicate()
			await Kit.steps(self,HZ/2)
			var incoming := gravity_hits(m,f,"lightning+alchemy")
			var arc := await _press_arc(m,q)
			if windy_paid(arc,"gold_trail","bolt"):
				if t.check(await until(HZ,func():return hits.size()==3),"a later paid arc reached this piece"):
					t.check(incoming.size()==1 and incoming[0].part==mark and incoming[0].h.school=="lightning" and incoming[0].h.kind=="burn","the paid arc physically reached the original fitting")
					t.check(notes.has("repinch") and hits[2].h.momentum()<hits[1].h.momentum() and mark==hits[2].part,"same piece and a smaller second squeeze")
					t.check(c.used==first_use and hits[0].h.momentum()+hits[1].h.momentum()+hits[2].h.momentum()<=cap+0.001,"one control, one impact cap")
					await Kit.steps(self,HZ)
					t.check(hits.size()==3 and mark.fracture<=1,"squeezing never feeds itself or advances a crack")
	await Kit.close(self,m)


func test_earth_or_shedding_removes_the_path_for_follow_up_current() -> void:
	for answer: String in ["earth","shed"]:
		var m := await duel()
		await lane(m,5.54,5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces(["lorica","manica"])
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ*2,func():return notes.has("pinch") and hits.size()==2),"a live fitting"):
				var q: Dictionary = c.presses[f.get_instance_id()]
				var p: VoxelPart = q.p
				if answer=="earth":
					pairs_of(m).touch("earth","bolt",p.global_position)
				else:
					f.set_armor_pieces([])
				t.check(not c._through(q,p,p.to_global(q.lp)),"grounded or genuinely removed")
				await Kit.steps(self,HZ/2)
				var arc := await cast_pair(m,BOOK["gold_trail"],"bolt",p.global_position)
				if windy_paid(arc,"gold_trail","bolt"):
					await Kit.steps(self,HZ)
					t.check(hits.size()==2 and not notes.has("repinch"),answer+" stops the extra crush")
		await Kit.close(self,m)


func test_ground_touch_without_a_landed_arc_cannot_charge_a_plate() -> void:
	var m := await duel()
	await lane(m,5.91,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica","manica"])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("fitting") and hits.size()==2),"whole fitting installed"):
			var q: Dictionary = c.presses[f.get_instance_id()]
			await Kit.steps(self,HZ/2)
			pairs_of(m).touch("lightning","burn",q.p.global_position)
			await Kit.steps(self,HZ/2)
			t.check(hits.size()==2 and not notes.has("repinch"),"no landed contact means no new squeeze")
	await Kit.close(self,m)


func test_the_fitting_exemption_preserves_other_real_gear_and_stops_after_grounding() -> void:
	var m := await duel()
	await lane(m,5.77,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica","manica"])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ*2,func():return hits.size()>=2),"two paid contacts"):
		var q: Dictionary = c.presses[f.get_instance_id()]
		if t.check(not q.cell.is_empty(),"worn fitting"):
			var fitted: Dictionary = q.cell.ad
			var other := {}
			for part: VoxelPart in f.parts:
				for ad: Dictionary in part.get_meta("armor",[]):
					if not is_same(ad,fitted) and ad.get("alive",0)>0:
						other = ad
						break
				if not other.is_empty():
					break
			if t.check(not other.is_empty(),"a second live gear record"):
				var rows := [[fitted,q.cell.ci],[other,0]]
				var kept: Array = c.outside_gold(f,q.p,rows)
				t.check(kept.size()==1 and is_same(kept[0][0],other) and rows.size()==2,"only its own covering was bypassed")
				t.check(c.outside_gold(f,q.p,[rows[1],rows[0]]).size()==2,"a different first covering blocks the exemption")
				c.felt("earth",q.p.global_position,0.73,1.0,c.ev.tip)
				t.check(q.grounded and c.outside_gold(f,q.p,rows).size()==2,"grounding restores both covering checks")
	await Kit.close(self,m)
