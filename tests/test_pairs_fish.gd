extends "res://tests/dark_floor_kit.gd"
const ID := "fish"
const ORDER := "beasts+alchemy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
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
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)



func test_imbue_changes_the_worn_greave_and_restores_that_dictionary() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,4.71,5.0)
	var me := m.wizard(0).f
	me.set_armor_pieces(["greaves"])
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"imbue") and t.check(not c.hides.is_empty(),"real worn scales"):
		var q: Dictionary = c.hides[0]
		if t.check(not q.item.is_empty(),"an original greave"):
			var ad: Dictionary = q.item.ad
			t.check(ad.mat=="fish" and not ClashSound.is_metal(ad.mat) and q.cells.size()==int(ad.alive),"slippery metal becomes soft and nonmagnetic")
			t.check(q.p.has_meta(&"ord_fish_skin"),"a grip can see this limb")
			var kg := float(q.p.mass)-float(q.kg)
			pairs_of(m).alchemy_contact(q.p.to_global(q.lp))
			t.check(ad.mat==q.mat and not ad.has("forge_owner") and not q.p.has_meta(&"ord_fish_skin"),"reverse frees the exact gear")
			t.check(is_equal_approx(q.p.mass,kg),"mass restored")
	await Kit.close(self,m)


func test_raised_foldling_selects_and_softens_only_one_piece_of_metal() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.47,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	var c := await cast_pair(m,BOOK[ID],"raise",foot_of(f))
	if windy_paid(c,ID,"raise"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*3,func():return notes.has("fish")),"paid bite on a guarded leg"):
			t.check(notes.has("receipt") and c.hides.size()==1 and notes.fish.fighter==f,"one paid enemy patch")
			var q: Dictionary = c.hides[0]
			if t.check(not q.item.is_empty(),"a real plate chosen before flesh"):
				t.check(q.cells.size()>0 and q.cells.size()<int(q.item.ad.alive),"only the cells under the jaw soften")
				var untouched := 0
				for limb: VoxelPart in RuneTrap.shins_of(f):
					if not limb.has_meta(&"ord_fish_skin"):
						untouched += 1
				t.check(untouched>0,"other leg still grippable")
	await Kit.close(self,m)


func test_nova_flips_a_loose_stone_and_reverses_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,4.73,5.0)
	var at := foot_of(m.wizard(0).f)+Vector3.BACK*1.14+UP*0.079
	var p := m.court.solid.spawn({"mat":"stone_pebble","cls":"stone","school":"earth","pos":at,"size_m":0.13,"mass_kg":0.18})
	p.state = SolidPieces.REST
	var id := p.id
	var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"nova") and t.check(p.cls=="fish" and p.id==id and p.mass_kg<0.18,"the same stone flops"):
		pairs_of(m).alchemy_contact(p.pos)
		t.check(p.cls=="stone" and is_equal_approx(p.mass_kg,0.18) and not p.has_meta(&"ord_fish_scrap"),"same stone and mass on reverse")
	await Kit.close(self,m)


func test_waiting_rune_creates_actual_slippery_cells_only_at_crossing() -> void:
	var m := await duel()
	await lane(m,5.34,5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)
	f.teleport(at+Vector3.FORWARD*4.41,true)
	var c := await cast_pair(m,BOOK[ID],"rune",at)
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(not notes.has("slab"),"no floor before a step")
		f.teleport(at,true)
		t.check(await until(HZ,func():return notes.has("slab") and notes.has("slips")),"real friction change")
	await Kit.close(self,m)


func test_actual_tooth_wound_on_a_moving_creature_precedes_slippery_skin() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var count: int = a.visual.cell_count()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*3,func():return notes.has("fish")),"enemy wound"):
			t.check(notes.get("receipt",0)==who and a.visual.cell_count()<count,"toad lost actual cells before slickness")
	await shut(d)
