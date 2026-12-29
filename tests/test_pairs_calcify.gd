extends "res://tests/dark_floor_kit.gd"
const ID := "calcify"
const ORDER := "necromancy+alchemy"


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


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.has("patch") and notes.get("pressure",-1)==who),"contact on a live toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	await aperture_bot(ORDER)


func test_ossified_patch_is_brittle_and_stock_cannot_be_spent_twice() -> void:
	for reply: String in ["unmake","life","blunt"]:
		var m := await duel()
		await lane(m,6.06,5.0)
		var f := m.wizard(1).f
		var weights := {}
		for p: VoxelPart in f.parts:
			weights[p] = p.mass
		# A chest hit can bind the wand instead of marking a body patch.
		var c := await cast_pair(m,BOOK[ID],"bolt",f.head.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("patch")),"the paid spear marked a real part"):
				var q: Dictionary = c.chalk.coats[0]
				var p: VoxelPart = q.p
				var at := p.to_global(q.lp)
				t.check(not q.whole and notes.ossified==p and not notes.has("whole"),"only the struck patch")
				match reply:
					"unmake":
						pairs_of(m).alchemy_contact(at)
						t.check(notes.has("undone") and not notes.has("stock"),"no free bone on reversal")
					"life":
						pairs_of(m).touch("life","bolt",at)
						t.check(notes.has("dusted") and not notes.has("stock"),"Life dusts the patch")
					"blunt":
						var h := HitEvent.new()
						h.caster_id = 0
						h.kind = "blunt"
						h.school = "earth"
						h.velocity = Vector3.RIGHT*10.4
						h.mass_kg = 1.0
						h.point = at
						h.can_sever = false
						HitQueue.current.push(h,f,p,h.momentum(),at,692,Vector3.RIGHT)
						m.court.hits.drain()
						if t.check(notes.has("shattered") and notes.has("stock"),"real follow-up frees a physical piece"):
							var bone: SolidPieces.Piece = notes.stock
							var stock := {"piece":bone,"part":null}
							t.check(bone in m.court.solid.pieces and bone.cls=="bone" and bone.state==SolidPieces.LOOSE,"a real chunk")
							t.check(c.Fingers.spend(stock) and not c.Fingers.spend(stock),"one later raise")
				t.check(not p.has_meta(&"ord_calcified") and is_equal_approx(p.mass,float(weights[p])),"exact mass restored")
		await Kit.close(self,m)


func test_rune_ossifies_one_boot_and_the_other_boot_is_untouched() -> void:
	var m := await duel()
	await lane(m,5.34,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	var at := foot_of(f)
	f.teleport(at+Vector3.FORWARD*4.4,true)
	var c := await cast_pair(m,BOOK[ID],"rune",at)
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(not notes.has("patch"),"no remote greave")
		f.teleport(at,true)
		if t.check(await until(HZ,func():return notes.has("patch")),"one boot takes the touch"):
			var q: Dictionary = c.chalk.coats[0]
			if t.check(not q.gear.is_empty(),"real greave"):
				var ad: Dictionary = q.gear.ad
				var count := int(ad.alive)
				t.check(ad.has("ossified_cells") and q.cells.size()>0 and q.cells.size()<count,"the marked patch is smaller than a plate")
				for p: VoxelPart in RuneTrap.shins_of(f):
					if p!=q.p:
						t.check(not p.has_meta(&"ord_calcified"),"other shin clean")
				pairs_of(m).alchemy_contact(q.p.to_global(q.lp))
				t.check(not ad.has("ossified_cells") and not ad.has("forge_owner") and ad.alive==count,"reverse clears only our cells")
	await Kit.close(self,m)


func test_nova_touches_existing_loose_matter_and_preserves_identity() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,1.73,5.0)
	var me := m.wizard(0).f
	var at := foot_of(me)+Vector3.BACK*1.18+UP*0.073
	var pebble := m.court.solid.spawn({"mat":"stone_pebble","cls":"stone","school":"earth","pos":at,"size_m":0.13,"mass_kg":0.18})
	pebble.state = SolidPieces.REST
	var id := pebble.id
	var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return pebble.cls=="bone"),"the actual resting stone becomes bone"):
			t.check(pebble.id==id and notes.has("converted") and pebble.mat=="bone_chunk","same piece changed")
			pairs_of(m).alchemy_contact(pebble.pos)
			t.check(pebble.id==id and pebble.cls=="stone" and pebble.mat=="stone_pebble" and is_equal_approx(pebble.mass_kg,0.18),"same piece restored")
	await Kit.close(self,m)


func test_only_the_held_rod_weakens_other_schools_once() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.1,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var w := m.wizard(1).held_wand()
		var pen: Caster = m.casters[1]
		if t.check(is_instance_valid(w) and c.chalk.wand(f,w.tip_world()),"one physical wand bound"):
			for school: String in ["earth","necromancy"]:
				var ev := CastEvent.new()
				ev.spec = SpellSpec.new()
				ev.spec.subject = school
				ev.spec.power = 1.0
				pen._ivory_power(ev)
				pen._ivory_power(ev)
				var want := 1.0 if school=="necromancy" else float(c.cfg.rod_k)
				t.check(is_equal_approx(ev.spec.power,want),"one application with a necromancy exception")
			pairs_of(m).alchemy_contact(w.global_position)
			t.check(not w.has_meta(&"calcified_rod"),"rod returned")
	await Kit.close(self,m)


func test_reversal_returns_the_exact_swept_shape_of_a_real_loose_piece() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,2.82,5.0)
	var spot := foot_of(m.wizard(0).f)+Vector3.BACK*1.29+UP*0.23
	var brace := m.court.solid.spawn({"mat":"stone_pebble","cls":"stone","school":"earth","pos":spot,
		"cubes":[VoxelShape.cube(Vector3.ZERO,0.091,Color.WHITE,0.0)],"size_m":0.23,"mass_kg":0.52})
	brace.state = SolidPieces.REST
	brace.half = Vector3(0.24,0.11,0.07)
	var before := brace.half
	var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		if t.check(await until(HZ,func():return brace.cls=="bone"),"the original body becomes a bone"):
			t.check(not brace.half.is_equal_approx(before),"the transmuted piece uses its own collision")
			pairs_of(m).alchemy_contact(brace.pos)
			t.check(brace.cls=="stone" and brace.half.is_equal_approx(before),"the returned brace has its own dimensions, including the long axis")
			t.check(is_equal_approx(SolidPieces.reach(brace,brace.basis.x),before.x),"a second spell meets the original swept boundary")
	await Kit.close(self,m)
