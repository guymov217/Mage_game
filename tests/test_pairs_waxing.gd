extends "res://tests/aperture_kit.gd"
const ID := "waxing"
const ORDER := "size+blades"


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
	await aperture_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_real_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_depth_grows_but_no_clean_part_can_open() -> void:
	var depths := []
	for gap: float in [3.0,10.24]:
		var m := await lab_match(BOOK[ID])
		await lane(m,gap,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.30)
		if windy_paid(c,ID,"bolt"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ,func(): return hits.size() == 1),"real crescent"):
				var h: HitEvent = hits[0].h
				var p: VoxelPart = hits[0].part
				t.check(not h.can_sever and h.has_meta(&"drop_limit") and h.has_meta(&"bone_safe"),"guard retained")
				t.check(not p.severed and not f._stage_one(p,p.to_local(h.point)) and not marks.has("qualified"),"no new first stage")
				depths.append(float(h.get_meta(&"depth_k")))
		await Kit.close(self,m)
	if t.check(depths.size()==2,"both landed"):
		t.check(depths[1]>depths[0],"the long contact is deeper")


func test_reverse_contracts_and_earth_intercepts() -> void:
	await cancel_shot(ID,ORDER)
	var m := await lab_match(BOOK[ID])
	await lane(m,10.1,5.0)
	var c := await small_cast(m,ID,m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("pressure")),"reverse stroke lands"):
			t.check(is_equal_approx(float(marks.scale_hit),Tuning.f("size.min_scale")) and not marks.has("qualified"),"long reverse never finishes")
	await Kit.close(self,m)


func test_only_full_distance_can_finish_an_old_fracture() -> void:
	for gap: float in [4.75,10.74]:
		var m := await lab_match(BOOK[ID],{"foe":"still"})
		await lane(m,gap,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var ci := m.court.caster
		await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.31,first))
		if t.check(ci.charged(),"real blade ready"):
			var limb: VoxelPart = f.by_name.shinR
			if f.by_name.shinL.global_position.x < limb.global_position.x:
				limb = f.by_name.shinL
			f._fracture(limb,Vector3.ZERO,13.0,{},1)
			t.check(limb.fracture == 1 and not limb.severed,"the fracture predates flight")
			aim_at(m,limb.global_position)
			await tap(m.court,ci.wand_hand())
			await Kit.steps(self,1)
			var c: Node = pairs_of(m).last
			if windy_paid(c,ID,"bolt"):
				var marks: Dictionary = c.told
				if t.check(await until(HZ,func(): return hits.size()==1),"queued hit on the aimed shin"):
					t.check(hits[0].part==limb and not hits[0].h.can_sever,"the automatic sever route is disabled")
					t.eq(marks.get("finished")==limb,gap>8.0,"the long edge alone completes the prior stage")
					t.eq(limb.severed,gap>8.0,"physical sever agrees with the ledger")
					t.check(f.alive and not f.head.severed,"one part")
		await Kit.close(self,m)
