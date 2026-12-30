extends "res://tests/dark_floor_kit.gd"
const ID := "gold_trail"
const ORDER := "lightning+alchemy"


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
	await moving_aperture(ID,ORDER)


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
		t.eq(offer.call(),"wall","ground crossing")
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


func test_paid_arc_gilds_a_patch_not_a_whole_plate_and_reversal_restores_it() -> void:
	var m := await duel()
	# Use the same clear approach as the two-conductor control below.
	await lane(m,6.13,6.98)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica","manica"])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("leaf")),"real inlet after a paid hit"):
			var q: Dictionary = c.leaves.front()
			if t.check(q.has("cell") and not q.cell.is_empty(),"the arc ran over a metal plate"):
				var ad: Dictionary = q.cell.ad
				t.check(hits.size()==1 and q.live.size()>0 and q.live.size()<int(ad.alive) and ad.mat==q.base and is_same(ad.leaf_gold,q.live),"local facing only")
				t.check(Data.material("gold").get("conductive",false),"conductive gold data")
				var at: Vector3 = c._spot(q)
				# A paid arc may also mark nearby courtyard metal. Each extra
				# inlet must be an actual linked prop, never a second fitting.
				var links := []
				for other: Dictionary in c.leaves:
					if is_same(other,q):
						continue
					if t.check(other.has("prop") and other.confirmed and c._valid(other) and other.line==q.line and other.index>q.index and notes.has("links"),"each further inlet is a real metal link"):
						links.append(other)
				print("LEAF_ROUTE body=",q.p.part_name," inlets=",c.leaves.size()," props=",links.size()," links=",notes.get("links",0))
				t.check(q.confirmed and c._valid(q) and at.is_finite() and c.leaves.size()==1+links.size() and hits.size()==1 and q.f==f and q.p==hits[0].part,"one surviving inlet on the actual first contact %s" % [notes.keys()])
				pairs_of(m).alchemy_contact(at)
				t.check(not ad.has("leaf_gold") and not ad.has("leaf_gold_lease") and not ad.has("forge_owner") and not c.leaves.has(q) and notes.get("undone")==at,"one clean undo at the contacted fitting %s" % [notes.keys()])
				var reach := float(Tuning.value("lab.pairs").touch_m)+0.08
				for link: Dictionary in links:
					var remote: bool = at.distance_to(c._spot(link))>reach
					t.check(c.leaves.has(link)==remote and c._valid(link)==remote,"only local gold reverses")
				for link: Dictionary in links:
					if c.leaves.has(link):
						pairs_of(m).alchemy_contact(c._spot(link))
					t.check(not link.prop.has_meta(&"ord_gold_rivet"),"the prop released its own mark")
				t.check(c.leaves.is_empty() and c.receipts.is_empty() and hits.size()==1,"no stale leases or second blow")
	await Kit.close(self,m)


func test_replacing_or_scratching_a_live_patch_never_moves_it_to_new_gear() -> void:
	for mode: String in ["replace","scratch"]:
		var m := await duel()
		await lane(m,6.11,5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces(["lorica","manica"])
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("leaf")),"paid inlet"):
				var q: Dictionary = c.leaves.front()
				if t.check(not q.cell.is_empty(),"gilded real metal"):
					var ad: Dictionary = q.cell.ad
					if mode=="replace":
						f.set_armor_pieces([])
					else:
						for i: int in q.live:
							if ad.on[i]:
								ad.on[i] = 0
								ad.alive -= 1
					t.check(not c._valid(q),"disconnected immediately")
					await Kit.steps(self,2)
					t.check(not ad.has("leaf_gold") and not ad.has("forge_owner"),"no stale material after "+mode)
		await Kit.close(self,m)


func test_later_paid_arc_retraces_live_metal_and_rejects_an_unpainted_touch() -> void:
	var m := await duel()
	# Keep the real second conductor in front of the stock courtyard column.
	await lane(m,6.13,6.98)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica","manica"])
	var box := BoxShape3D.new()
	box.size = Vector3(0.48,1.87,0.51)
	var rod := Breakable.make(m.court,"ac_low_wall","iron",foot_of(f)+Vector3.FORWARD*2.24,0.0,box,UP*0.935,[],{},false)
	await Kit.steps(self,4)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return is_instance_valid(c) and c.leaves.size()>=2 and c.leaves[0].confirmed),"two actual conductors"):
			var q: Dictionary = c.leaves.front()
			var point: Vector3 = c._spot(q)
			t.check(c.leaves[1].get("prop")==rod,"an iron object carries the second mark")
			var second_ := await cast_pair(m,BOOK[ID],"bolt",point)
			if windy_paid(second_,ID,"bolt") and t.check(is_instance_valid(c),"the original path is still live"):
				var old := {"at":point+UP*0.83,"f":f,"part":q.p}
				var pool := [{"at":rod.global_position+UP*0.83,"kind":"metal","prop":rod}]
				t.check(c.gilt_next(second_,old,pool,4.15).is_empty(),"same wearer outside the patch has no preference")
				old.at = c._spot(q)
				var picked: Dictionary = c.gilt_next(second_,old,pool,4.15)
				t.check(picked.get("prop")==rod,"a surviving inlet leads to its own rod")
				t.check(c.gilt_next(second_,{"f":f,"at":old.at},pool,4.15).is_empty(),"no inferred limb on an unproven contact")
				var wrong := {"at":old.at,"f":f,"part":f.head if q.p!=f.head else f.torso}
				t.check(c.gilt_next(second_,wrong,pool,4.15).is_empty(),"an adjacent body part cannot borrow a live patch")
				t.check(c.gilt_next(second_,old,pool,0.36).is_empty(),"never extend the chain range")
				pairs_of(m).alchemy_contact(c._spot(c.leaves[1]))
				t.check(not rod.has_meta(&"ord_gold_rivet") and c.gilt_next(second_,old,pool,4.15).is_empty(),"a broken track stays broken")
	await Kit.close(self,m)


func test_a_bare_target_takes_a_real_burn_and_the_leaf_does_not_seek() -> void:
	var m := await duel()
	await lane(m,6.35,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	t.check(is_zero_approx(f.armor_weight()),"ordinary robe, no equipped armour")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return hits.size()==1),"bare skin takes a real direct hit"):
			t.check(notes.get("paid_off")==f and hits[0].h.kind=="burn" and not notes.has("retraced"),"no auto-targeting for the first pass")
			if is_instance_valid(c) and not c.leaves.is_empty():
				var q: Dictionary = c.leaves.front()
				t.check(q.get("f")==f and q.p==hits[0].part and q.cell.is_empty() and q.confirmed and is_instance_valid(q.cloth),"the mark follows this contacted sleeve, never a plate")
				if q.has("f") and q.cell.is_empty():
					t.check(q.cloth.open_all(PackedInt32Array(q.live.keys()))>0 and not c._valid(q),"tearing a touched sleeve removes the leaf")
	await Kit.close(self,m)
