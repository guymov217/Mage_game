extends "res://tests/mouth_kit.gd"
const ID := "material_swap"
const ORDER := "space+alchemy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await mouth_ward(ID,ORDER)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	var m := await duel()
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
			t.check(hits.size()==1 and notes.has("pressure"),"the delayed reaction never duplicates its direct wound")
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
		t.eq(offer.call(),"nova","close rush")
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


func _wood(m: DuelMatch, behind := false) -> Breakable:
	var hull := BoxShape3D.new()
	hull.size = Vector3(0.76,1.46,0.54)
	# Keep this panel behind the drawing arm, well inside the nearest column.
	var offset := Vector3.LEFT*0.76 if behind else Vector3.BACK*1.14
	var b := Breakable.make(m.court,"ac_low_wall","wood",foot_of(m.wizard(0).f)+offset,0.0,hull,UP*0.73,[],{},false)
	b.has_chunk_model = false
	return b


func test_one_paid_patch_changes_the_receiver_mass_and_actual_entry_wear() -> void:
	var m := await duel()
	await lane(m,6.23,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica"])
	var panel := _wood(m,true)
	await Kit.steps(self,3)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(c.entry.get("body")==panel and notes.get("donor")=="wood","the live entrance chose the supplied wood panel: %s" % notes.get("donor","missing"))
		var swapped := await until(HZ*2,func():return notes.has("patch"))
		if t.check(swapped and notes.has("exit") and notes.has("pressure") and notes.has("paid_off"),"real donor and recipient %s" % str(notes.keys())):
			var q: Dictionary = c.swaps[0]
			var at: Vector3 = c.entry.at
			if t.check(not q.cell.is_empty(),"the surviving torso plate was used"):
				t.check(notes.donor=="wood" and q.cell.ad.swapped_cells.size()==q.n and q.n<int(q.cell.ad.alive),"one patch is smaller than the original plate")
				t.check(float(q.kg)<0.0 and hits.size()==1,"wood made the impacted plate lighter")
				var kg: float = q.p.mass
				var hp := panel.hp
				panel.struck(at,10.0,Vector3.BACK)
				var cost := hp-panel.hp
				t.check(cost>0.0 and cost<10.0,"the metal delivered to that real panel resists the blow")
				pairs_of(m).alchemy_contact(at)
				t.check(q.p.mass>kg and not q.cell.ad.has("swapped_cells") and not panel.has_meta(&"ord_entry_trade"),"reverse from the entry restores both owners")
				var restored := panel.hp
				panel.struck(at,10.0,Vector3.BACK)
				t.check(is_equal_approx(restored-panel.hp,10.0),"normal wood wear is back")
	await Kit.close(self,m)


func test_a_real_second_hit_reads_the_new_material_at_that_cell_only() -> void:
	var m := await duel()
	await lane(m,6.18,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica"])
	var panel := _wood(m,true)
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(c.entry.get("body")==panel and notes.get("donor")=="wood","the live entrance chose the supplied wood panel: %s" % notes.get("donor","missing"))
		var swapped := await until(HZ*2,func():return notes.has("patch"))
		if t.check(swapped and notes.has("exit") and notes.has("pressure") and notes.has("paid_off"),"an exchanged surface %s" % str(notes.keys())):
			var q: Dictionary = c.swaps[0]
			if t.check(not q.cell.is_empty(),"a surviving plate"):
				var at: Vector3 = q.p.to_global(q.lp)
				var d: Vector3 = at.direction_to(q.p.global_position)
				var h := HitEvent.new()
				h.caster_id = m.wizard(0).f.slot
				h.kind = "blunt"
				h.velocity = d*8.0
				h.mass_kg = 1.0
				h.point = at
				var received := []
				m.court.hits.landed.connect(func(event: HitEvent,target: Fighter,_p: VoxelPart,res: Dictionary):
					if event==h and target==f:
						received.append(res))
				HitQueue.current.push(h,f,q.p,8.0,at,4451,d)
				m.court.hits.drain()
				t.check(received.size()==1 and received[0].get("exchanged",false) and received[0].armor_mat=="wood","the actual armour resolver reads the patch")
	await Kit.close(self,m)


func test_replacement_equipment_cannot_inherit_a_previous_trade() -> void:
	var m := await duel()
	await lane(m,6.11,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica"])
	var panel := _wood(m)
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("patch")),"one active exchange"):
			var q: Dictionary = c.swaps[0]
			f.set_armor_pieces([])
			f.set_armor_pieces(["lorica"])
			await Kit.steps(self,4)
			t.check(notes.has("restored") and not panel.has_meta(&"ord_entry_trade") and not q.p.has_meta(&"ord_receiving_trade"),"both sides released")
			for plate: Dictionary in f.torso.get_meta(&"armor",[]):
				t.check(not plate.has("swapped_cells") and not plate.has("forge_owner"),"the new plate remains untouched")
	await Kit.close(self,m)


func test_arcane_avoiding_the_chime_and_new_cover_before_the_side_strike() -> void:
	await mouth_warning(ID,ORDER)


func test_an_entry_removed_during_the_trade_releases_the_real_plate_immediately() -> void:
	var m := await duel()
	await lane(m,6.23,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica"])
	var panel := _wood(m,true)
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(c.entry.get("body")==panel and notes.get("donor")=="wood","the live entrance chose the supplied wood panel: %s" % notes.get("donor","missing"))
		var swapped := await until(HZ*2,func():return notes.has("patch"))
		if t.check(swapped and notes.has("exit") and notes.has("pressure") and notes.has("paid_off"),"a real patch was lent %s" % str(notes.keys())):
			var q: Dictionary = c.swaps[0]
			if t.check(not q.cell.is_empty() and c.entry.body==panel and q.kg<0.0,"wood on the original plate"):
				var normal: float = q.p.mass-float(q.kg)
				panel.away()
				await Kit.steps(self,5)
				t.check(notes.has("restored") and is_equal_approx(q.p.mass,normal),"the lost donor no longer changes the limb mass")
				t.check(not q.p.has_meta(&"ord_receiving_trade") and not q.cell.ad.has("swapped_cells") and not q.cell.ad.has("forge_owner"),"no armour override survives removal")
	await Kit.close(self,m)


func test_the_first_missing_cell_preserves_only_the_rest_of_the_real_patch() -> void:
	var m := await duel()
	await lane(m,6.23,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica"])
	var panel := _wood(m,true)
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(c.entry.get("body")==panel and notes.get("donor")=="wood","the live entrance chose the supplied wood panel: %s" % notes.get("donor","missing"))
		var swapped := await until(HZ*2,func():return notes.has("patch"))
		if t.check(swapped and notes.has("exit") and notes.has("pressure") and notes.has("paid_off"),"an exchanged patch %s" % str(notes.keys())):
			var q: Dictionary = c.swaps[0]
			if t.check(not q.cell.is_empty() and int(q.n)>1 and q.patch.has(q.cell.ci),"multiple living cells including the first contact"):
				var n: int = q.n
				var each: float = float(q.kg)/n
				f._knock_plate(q.p,q.cell.ad,q.cell.ci,Vector3.BACK,9.0,false)
				await Kit.steps(self,3)
				t.check(q.n==n-1 and is_equal_approx(q.kg,each*(n-1)) and panel.has_meta(&"ord_entry_trade"),"only the missing cell lost its contribution")
				for i: int in q.patch:
					if q.cell.ad.on[i]:
						f._knock_plate(q.p,q.cell.ad,i,Vector3.BACK,9.0,false)
				await Kit.steps(self,3)
				t.check(notes.has("restored") and not q.cell.ad.has("swapped_cells") and not panel.has_meta(&"ord_entry_trade"),"the last missing cell releases the trade")
	await Kit.close(self,m)


func test_the_whole_robe_turns_and_the_thing_wears_it() -> void:
	for how: String in ["time","reverse","broken","step"]:
		var m = await duel()
		await lane(m,6.2,5.0)
		var f = m.wizard(1).f
		var panel = _wood(m,true)
		panel.kind = "stone"
		await Kit.steps(self,3)
		var tough = float(f.mods.toughness)
		var c = await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(await until(HZ*2,func(): return c.told.has("rings")),"two rings round him"):
			var notes: Dictionary = c.told
			t.check(not notes.has("traded"),"they turn first")
			if how=="step":
				f.teleport(foot_of(f)+Vector3(0.0,0.0,2.2),true)
				await Kit.steps(self,HZ*3/4)
				t.check(notes.has("slipped_out") and not notes.has("traded"),"who is gone when they close is spared")
			elif t.check(await until(HZ,func(): return notes.has("traded")),"traded"):
				t.check(notes.traded=="stone" and f.has_meta(&"traded_matter") and panel.has_meta(&"cloth_thing"),"he is stone, the block is cloth")
				await Kit.steps(self,3)
				t.check(is_equal_approx(float(f.mods.toughness),tough*2.0) and f.slow_factor<=0.71 and f.slow_timer>0.0,"slow, and hits count half")
				match how:
					"reverse": pairs_of(m).alchemy_contact(f.torso.global_position)
					"broken": panel.away()
					_: await Kit.steps(self,3*HZ)
				await Kit.steps(self,6)
				t.check(notes.has("given_back") and not f.has_meta(&"traded_matter") and is_equal_approx(float(f.mods.toughness),tough) and (not is_instance_valid(panel) or not panel.has_meta(&"cloth_thing")),"both are given back ("+how+")")
		await Kit.close(self,m)


func test_a_stone_goes_through_a_cloth_thing() -> void:
	var m = await lab_match(BOOK[ID])
	await lane(m,8.0,5.0)
	var own = foot_of(m.wizard(0).f)
	var panel = _wood(m)
	panel.global_position = own+Vector3(2.2,0.0,0.0)
	await Kit.steps(self,3)
	var c = await cast_pair(m,BOOK[ID],"raise",own+Vector3(1.6,0.0,0.0))
	if windy_paid(c,ID,"raise") and t.check(c.told.has("thing_traded"),"a thing in cloth"):
		var b: Breakable = null
		for e: Dictionary in c.traded.rows:
			if e.thing.has_meta(&"cloth_thing"):
				b = e.thing
		if t.check(b==panel,"the one he pointed at"):
			var at = b.global_position+UP*0.8
			var p = SpellPhysics.bolt({"cast":991,"school":"earth","from":at+Vector3(2.4,0.0,0.0),"to":at,"size":1,"charge":1.0,"caster":m.wizard(1).f,"draw":false,"speed":14.0,"J":24.0})
			var hp = b.hp
			t.check(await until(HZ/2,func(): return c.told.has("through_cloth")),"the stone goes through")
			t.check(p.vel.length()<5.5 and p.pos.x<b.global_position.x and is_equal_approx(b.hp,hp),"with a third of its pace")
	await Kit.close(self,m)


## A man among furniture is a man like any other: the ring finds room round him, and where there is none at all it shows.
func test_aimed_at_a_man_in_a_crowded_room_it_does_something() -> void:
	var done := 0
	var of := 0
	for row: Array in [["alchemy_lab",212,4.5],["alchemy_lab",31,6.0],["greenhouse",212,5.0],["greenhouse",97,6.5],["library",528,5.0]]:
		for form: String in ["bolt","burst"]:
			var m := await duel({"arena":row[0],"seed":row[1]})
			await lane(m,float(row[2]) if form=="bolt" else 1.8,m.wizard(1).f.torso.global_position.z)
			var f := m.wizard(1).f
			var c := await cast_pair(m,BOOK[ID],form,f.torso.global_position)
			if windy_paid(c,ID,form):
				var notes: Dictionary = c.told
				await until(HZ*3/2,func():return notes.has("pressure") or not is_instance_valid(c))
				of += 1
				done += 1 if notes.has("pressure") else 0
				print("   MATERIAL SWAP %s %s %d: %s" % [form,row[0],row[1],notes.keys()])
				t.check(notes.has("pressure") or notes.has("fizzled") or notes.has("ward"),"never nothing at all: %s" % [notes.keys()])
			await Kit.close(self,m)
	t.check(done>=of-2,"it reaches the man %d of %d times" % [done,of])
