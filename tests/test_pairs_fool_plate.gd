extends "res://tests/dark_floor_kit.gd"
const ID := "fool_plate"
const ORDER := "illusion+alchemy"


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
	await windy_sleeve(ID)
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


func test_real_patch_and_three_false_sheens() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.11,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("pyrite")),"a real glyph caught the greave"):
			var q: Dictionary = c.patina.claims[0]
			if t.check(not q.whole and not q.gear.is_empty(),"a gear patch survived"):
				var plate: Dictionary = q.gear.ad
				t.check(plate.pyrite_cells.size()>0 and plate.pyrite_cells.size()<plate.alive and hits.size()==1,"a patch rather than the entire layer")
				t.check(q.decoys.size()==3 and not c.has_method("pyrite_sinks"),"three false glints and no lightning attraction")
				pairs_of(m).touch("light","flash",q.p.to_global(q.lp))
				t.check(c.opened and q.decoys.is_empty() and plate.has("pyrite_cells"),"Light removes only false seams")
				pairs_of(m).alchemy_contact(q.p.to_global(q.lp))
				t.check(notes.has("undone") and not plate.has("pyrite_cells") and not q.p.has_meta(&"ord_fools_gold"),"reverse Alchemy releases the exact plate")
	await Kit.close(self,m)


func test_steel_or_stone_breaks_a_real_bare_patch() -> void:
	for school: String in ["blades","earth"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.71,5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces([])
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1 and c.pictures.size()==3,"one real bead"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("pyrite")),"a struck patch of robe"):
				var q: Dictionary = c.patina.claims[0]
				var p: VoxelPart = q.p
				var h := HitEvent.new()
				h.caster_id = m.wizard(0).f.slot
				h.kind = "blunt" if school=="earth" else "cut"
				h.school = school
				h.velocity = Vector3.RIGHT*8.1
				h.point = p.to_global(q.lp)
				h.mass_kg = 1.0
				h.set_meta(&"bone_safe",true)
				HitQueue.current.push(h,f,p,8.1,h.point,225,Vector3.RIGHT)
				m.court.hits.drain()
				t.check(notes.get("shattered")==p and notes.get("ember")==p,school+" sparked and split only its own seam")
				t.check(c.patina.claims.is_empty() and not p.has_meta(&"ord_fools_gold"),"spent seam cannot be broken twice")
		await Kit.close(self,m)


func test_new_greave_never_inherits_the_old_stamp() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.21,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("pyrite")),"a greave was marked"):
			var q: Dictionary = c.patina.claims[0]
			f.set_armor_pieces([])
			f.set_armor_pieces(["greaves"])
			await Kit.steps(self,4)
			t.check(not q.p.has_meta(&"ord_fools_gold") and not q.gear.is_empty() and not q.gear.ad.has("forge_owner"),"released the old gear")
			for armor: Dictionary in q.p.get_meta(&"armor",[]):
				t.check(not armor.has("pyrite_cells") and not armor.has("forge_owner"),"new gear stays clean")
	await Kit.close(self,m)


func test_temporary_gilding_expires_without_a_second_hit() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.27,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("pyrite")),"a paid real impact landed"):
			var part: VoxelPart = notes.pyrite
			t.check(part.has_meta(&"ord_fools_gold"),"metal patch still present")
			t.check(await until(HZ*4,func():return not part.has_meta(&"ord_fools_gold")) and hits.size()==1,"temporary material expired without another wound")
	await Kit.close(self,m)


func test_a_paid_coat_weakens_local_steel_only_until_the_grip_opens() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,2.01,5.0)
	var source := m.wizard(0).f
	var rival := m.wizard(1)
	var f := rival.f
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position)
	if windy_paid(c,ID,"imbue"):
		var hand := "R" if rival.wand_side()=="L" else "L"
		f.equip(hand,Data.preset("longsword"))
		var blade: Weapon = f.weapons[hand]
		var limits := {}
		for i: int in blade.vox.size():
			if blade.alive[i] and blade.vox[i][4]=="edge" and blade.vox[i][3]=="steel":
				limits[i] = blade.wear_limit(i)
		if t.check(limits.size()>2,"a held steel blade"):
			var index: int = limits.keys()[0]
			var grip := source.torso.global_position
			var touch := grip+grip.direction_to(f.torso.global_position)*0.51
			# Stage a close weapon at grab contact and execute the
			# paid coat's reply and the actual queued wound together.
			blade.global_position += touch-blade.to_global(blade.voxel_places()[index]*blade.vs)
			source.grabbed_by = f
			c.advance(1.0/HZ)
			source.grabbed_by = null
			m.court.hits.drain()
			if t.check(c.told.get("edge")==blade and not c.edge.is_empty(),"Imbue chose the close weapon"):
				var affected := 0
				for i: int in limits:
					if c.edge.cells.has(i):
						affected += 1
						t.check(blade.wear_limit(i)<limits[i],"contact steel became brittle")
					else:
						t.eq(blade.wear_limit(i),limits[i],"remote steel stays intact")
				t.check(affected>0 and affected<limits.size(),"only a local edge patch")
				t.check(f.release(hand)==blade and not blade.has_meta(&"ord_fool_edge"),"release clears the lease in the same tick")
				for i: int in limits:
					t.eq(blade.wear_limit(i),limits[i],"no brittle edge on the loose weapon")
				await Kit.steps(self,1)
				t.check(c.edge.is_empty(),"the cast lets go too")
	await Kit.close(self,m)
