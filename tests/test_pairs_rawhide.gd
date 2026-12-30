extends "res://tests/dark_floor_kit.gd"
const ID := "rawhide"
const ORDER := "alchemy+life"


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


func _partner(m: DuelMatch) -> Fighter:
	var f := m.wizard(1).f
	for person: Fighter in [m.wizard(0).f,f]:
		person.set_meta(&"duel_side",0)
		person.set_meta(&"duel_players",4)
	t.check(SpellHits.teammate(m.wizard(0).f.slot,f),"slots zero and one really are allies")
	return f


func test_the_band_grows_tight_on_a_bare_foe_before_a_real_slash_frees_it() -> void:
	var m := await duel()
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("wrapped")),"a golden bead formed a real band"):
			var p: VoxelPart = notes.wrapped
			var initial: float = c.stride_factor(f)
			await Kit.steps(self,HZ/2)
			var later: float = c.stride_factor(f)
			t.check(later<initial and later>=1.0-Tuning.f("combo.tanning.max_slow") and hits.size()==1,"one growing, bounded resistance")
			var at := p.to_global(Vector3.BACK*p.half_ext.z)
			f.apply_hit(p,{"type":"edge","point":at,"dir":-p.global_basis.z.normalized(),"axis":p.global_basis.x.normalized(),"impulse":3.17,"hardness":0.81,"sharpness":0.92,"nosever":true,"bone_safe":true})
			t.check(is_equal_approx(c.stride_factor(f),1.0),"the actual edge releases movement immediately")
			await Kit.steps(self,3)
			t.check(notes.has("slit") and not p.has_meta(&"ord_tanned_skin") and not f.has_meta(&"ord_rawhide_joint"),"no residual binding")
	await Kit.close(self,m)


func test_water_fire_and_a_preexisting_control_each_stop_a_second_restraint() -> void:
	for counter: String in ["water","fire","occupied"]:
		var m := await duel()
		await lane(m,6.53,5.0)
		var f := m.wizard(1).f
		t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if counter=="occupied":
				t.check(RuneTrap.claim_control(f,1.16),"a separate control owns this fighter")
				await Kit.steps(self,HZ)
				t.check(hits.size()==1 and not notes.has("wrapped") and not f.has_meta(&"ord_rawhide_joint"),"one body hit but no second control")
			elif t.check(await until(HZ*2,func():return notes.has("wrapped")),"an actual live band"):
				var p: VoxelPart = notes.wrapped
				pairs_of(m).touch(counter,"bolt",p.global_position)
				t.check(notes.has("wet" if counter=="water" else "burnt") and not f.has_meta(&"ord_rawhide_joint") and not p.has_meta(&"ord_tanned_skin"),counter+" freed the real joint")
		await Kit.close(self,m)


func test_the_friendly_bead_closes_a_bare_wound_without_adding_armor_or_a_blow() -> void:
	var m := await duel()
	await lane(m,5.71,5.0)
	var f := _partner(m)
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var p := f.torso
	p.artery = 1.29
	var hits := gravity_hits(m,f,ORDER)
	var before := _voxels(f)
	var c := await cast_pair(m,BOOK[ID],"bolt",p.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("bound")),"one real cut stopped"):
			var q: Dictionary = c.bands[f.get_instance_id()]
			t.check(q.p==p and p.artery+p.bleed==0.0 and hits.is_empty() and before==_voxels(f) and not f.has_meta(&"ord_rawhide_joint"),"no allied knock, control or wound")
			t.check(q.f==f and q.ally and q.cell.is_empty() and q.whole and not q.has("wand") and _bare_loadout(f) and not notes.has("soft_plate"),"direct wound dressing only")
			t.check(p.has_meta(&"ord_tanned_skin") and p.get_meta(&"ord_tanned_skin")==c,"the actual stitched limb carries the lease")
			pairs_of(m).alchemy_contact(p.global_position)
			t.check(not p.has_meta(&"ord_tanned_skin") and not c.bands.has(f.get_instance_id()) and p.artery+p.bleed==0.0 and _bare_loadout(f),"removing the band leaves the exposed wound closed")
	await Kit.close(self,m)


func test_nova_binds_only_the_worst_cut_and_never_manufactures_an_injury() -> void:
	var m := await duel()
	await lane(m,2.55,5.0)
	var f := _partner(m)
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var me := m.wizard(0).f
	var a: VoxelPart = f.arm.L.fore
	var b: VoxelPart = f.arm.R.fore
	a.artery = 1.61
	b.artery = 0.51
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("bound")),"the ally reached the band"):
			t.check(a.artery==0.0 and b.artery>0.0 and hits.is_empty() and not me.has_meta(&"ord_rawhide_joint"),"the worst wound alone was closed")
			await Kit.steps(self,HZ/3)
			t.check(b.artery>0.0 and not notes.has("pressure") and not notes.has("wrapped"),"rechecking a living zone never gives another stitch")
	await Kit.close(self,m)


func test_change_of_side_releases_the_hostile_joint_without_granting_a_stitch() -> void:
	var m := await duel()
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("wrapped")),"the actual bead caught a hostile limb"):
			var p: VoxelPart = notes.wrapped
			await Kit.steps(self,7)
			t.check(c.stride_factor(f)<1.0 and p.has_meta(&"ord_tanned_skin"),"the band had started to tighten")
			_partner(m)
			t.check(is_equal_approx(c.stride_factor(f),1.0),"no frame of drag on a new teammate")
			await Kit.steps(self,3)
			t.check(notes.has("released") and not notes.has("bound") and not f.has_meta(&"ord_rawhide_joint") and not p.has_meta(&"ord_tanned_skin"),"no stale control or unexpected heal")
	await Kit.close(self,m)


func _bare_loadout(f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_zero_approx(f.armor_weight()):
		return false
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			for ad: Dictionary in p.get_meta(&"armor",[]):
				if not Fighter._cosmetic(String(ad.id)):
					return false
	return true
