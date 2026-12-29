extends "res://tests/moss_kit.gd"
const ID := "dark_bleed"
const ORDER := "shadow+blood"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await moss_bot(ORDER)
	await friendly_lens(ID, ORDER)


func test_live_intercept() -> void:
	await moving_lens(ID,ORDER)


func test_real_cut_doubles_in_shade_only_and_the_wound_is_never_rewritten() -> void:
	var m := await duel()
	await lane(m,6.1,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var lamps := preload("res://scripts/duel/pairs/snuffer_lamps.gd").fixtures(m.court)
	for item: Light3D in lamps:
		item.hide()
	var lamp := OmniLight3D.new()
	m.court.add_child(lamp)
	lamp.omni_range = 5.2
	lamp.light_energy = 2.1
	lamp.hide()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(is_zero_approx(c.ev.blood_debt),"Blood is the payload, the caster does not open an arm")
		if t.check(await until(HZ,func():return marks.has("nick")),"the wisp reached real skin"):
			if t.check(hits.size()==1,"one paid strike only"):
				var h: HitEvent = hits[0].h
				var p: VoxelPart = hits[0].part
				t.check(h.kind=="cut" and not h.can_sever and h.get_meta(&"bone_safe",false),"a shallow, non-severing edge")
				await Kit.steps(self,2)
				var flow := p.bleed+p.artery
				var dark := p.bleed_step(0.0,0.0,0.0,0.0,0.0)
				t.check(flow>0.0 and is_equal_approx(dark,flow*Tuning.f("blades.serrated_bleed_mult")),"a live cut in a dark room")
				t.check(is_equal_approx(flow,p.bleed+p.artery),"shade never enlarges the cut itself")
				lamp.global_position = f.torso.global_position+Vector3.UP*0.51
				lamp.show()
				await Kit.steps(self,2)
				t.check(not c.in_shade(p) and is_equal_approx(p.bleed_step(0.0,0.0,0.0,0.0,0.0),p.bleed+p.artery),"a real lamp restores ordinary flow")
				lamp.hide()
				await Kit.steps(self,2)
				t.check(c.in_shade(p),"returning to shade before expiry resumes the same mark")
				pairs_of(m).touch("light","bolt",f.torso.global_position)
				t.check(not c.in_shade(p),"Light interrupts the mark even where the fixture is dark")
				await Kit.steps(self,5*HZ)
				t.check(not f.has_meta(&"ord_dark_bleed") and hits.size()==1,"full retirement, no extra blows")
	await Kit.close(self,m)


func test_worn_armour_requires_skin_loss_and_direct_shutdown_clears_marks() -> void:
	for metal: bool in [true,false]:
		var m := await duel()
		await lane(m,6.14,5.0)
		var f := m.wizard(1).f
		if metal:
			f.set_armor_pieces(["lorica","manica"])
		else:
			f.set_armor_pieces([])
		await Kit.steps(self,4)
		t.eq(f.armor_cells(["torso"]).on>0,metal,"actual chest protection for this pass")
		var paid_hits := []
		m.court.hits.landed.connect(func(h: HitEvent, target: Fighter, part: VoxelPart, result: Dictionary) -> void:
			if target!=f or h.get_meta(&"pair","")!=ORDER:
				return
			var cells := 0
			for group: Dictionary in result.get("removed",[]):
				if group.get("part")==part:
					cells += group.get("indices",[]).size()
			var cut := cells>0 and float(result.get("dmg",0.0))>0.0
			for guard: String in ["stopped","blocked","clot","cloth_only","cocoon"]:
				if result.get(guard,false):
					cut = false
			paid_hits.append({"cast":h.get_meta(&"dusk_nick",0),"flesh":cut}))
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var marks: Dictionary = c.told
			var uid := c.get_instance_id()
			if t.check(await until(HZ,func():return not paid_hits.is_empty()),"a paid contact with this defender"):
				t.check(paid_hits.size()==1 and paid_hits.front().cast==uid,"credit belongs to this wisp")
				t.eq(marks.has("nick"),paid_hits.front().flesh,"a plate alone cannot create a bleeding mark")
				if not metal:
					t.check(marks.has("nick") and f.has_meta(&"ord_dark_bleed") and f.get_meta(&"ord_dark_bleed")==c,"uncovered skin carries an owned mark")
				if is_instance_valid(c):
					c.queue_free()
				await Kit.steps(self,2)
				t.check(not f.has_meta(&"ord_dark_bleed"),"a surviving body loses only the outgoing wisp")
		await Kit.close(self,m)
