extends "res://tests/dark_floor_kit.gd"
const ID := "force_press"
const ORDER := "arcane+blood"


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
		foe.facing = PI*0.5
		foe.open_cut = true
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		foe.open_cut = false
		t.eq(offer.call(),"","save it without a visible wound")
		foe.open_cut = true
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


const Stitch := preload("res://scripts/duel/pairs/life_suture.gd")


func test_nearest_prior_artery_is_pressed_once_at_the_cap_for_mana_only() -> void:
	var m := await duel()
	await lane(m,5.98,5.0)
	var f := m.wizard(1).f
	var pen: Caster = m.casters[0]
	var debt := pen.pool.blood_debt_total
	var h := gravity_hits(m,f,ORDER)
	for p: VoxelPart in f.parts:
		p.artery = 2.71
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("pressed")),"one prior artery fed the press"):
			t.check(notes.pulses==1 and is_equal_approx(float(notes.loss),Tuning.f("combo.payload_share")*Tuning.f("blades.wound_bleed_cap")),"one capped payment")
			t.check(notes.pressed.artery==0.0 and Stitch.wounds(f).size()>=2,"only one artery closed")
			await Kit.steps(self,8)
			t.check(h.size()==1 and h[0].h.kind=="blunt" and not notes.has("sprout") and pen.pool.blood_debt_total==debt,"one force impact without paying a Blood debt")
	await Kit.close(self,m)


func test_clean_or_stitched_foe_still_takes_the_blunt_push_without_bleeding() -> void:
	for stitch: bool in [false,true]:
		var m := await duel()
		await lane(m,5.88,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var initial := foot_of(f)
		if stitch:
			f.torso.bleed = 0.96
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if stitch:
				t.check(Stitch.close(f.torso),"Life gets there before contact")
			await Kit.steps(self,HZ)
			t.check(hits.size()==1 and notes.has("pressure") and not notes.has("pressed") and initial.distance_to(foot_of(f))>0.012,"clean impact never manufactures a payload")
		await Kit.close(self,m)


func test_beam_needs_another_real_cut_and_a_live_line_to_squeeze_again() -> void:
	var m := await duel()
	await lane(m,6.15,5.0)
	var f := m.wizard(1).f
	f.arm["L"].fore.bleed = 1.78
	f.arm["R"].fore.bleed = 1.76
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		if t.check(notes.get("pulses",0)==1,"the first sample pressed only one cut"):
			var first: VoxelPart = notes.pressed
			t.check(await until(HZ,func():return notes.get("pulses",0)==2),"the held ray reached the next cut")
			t.check(notes.pressed!=first and first.bleed==0.0,"no repeated payment on a closed limb")
			m.court.caster.unpress(m.court.caster.wand_hand())
			await Kit.steps(self,4)
			f.head.bleed = 1.2
			await Kit.steps(self,HZ/2)
			t.check(notes.pulses==2 and f.head.bleed>0.0,"no remote pulse after release")
	await Kit.close(self,m)


func test_explicit_seals_and_cautery_are_skipped_even_when_nearer() -> void:
	var m := await duel()
	await lane(m,5.91,5.0)
	var f := m.wizard(1).f
	var open: VoxelPart = f.arm["L"].fore
	var cold: VoxelPart = f.arm["R"].fore
	cold.artery = 1.7
	cold.set_meta(&"cocoon_dry",true)
	open.bleed = 1.42
	f.torso.bleed = 1.39
	f.torso.set_meta(&"char_until",VoxelPart.clock()+3.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("pressed")),"an exposed cut existed"):
			t.check(notes.pressed==open and cold.artery>0.0 and not notes.has("dazed") and RuneTrap.claim_control(f,0.1),"skip paused flow and do not claim control")
	cold.remove_meta(&"cocoon_dry")
	await Kit.close(self,m)


func _rejected_arcane(tag: String,order: String,guard: String) -> void:
	var m := await duel()
	await lane(m,6.52,5.0)
	var f := m.wizard(1).f
	if tag=="force_press":
		f.arm.L.fore.artery = 2.6
	var evidence := {}
	var result := []
	m.court.hits.landed.connect(func(h: HitEvent,target: Fighter,part: VoxelPart,res: Dictionary):
		if target==f and h.get_meta(&"pair","")==order:
			result.append({"res":res,"ev":h,"part":part}))
	var c := await cast_pair(m,BOOK[tag],"bolt",f.torso.global_position)
	if windy_paid(c,tag,"bolt"):
		var notes: Dictionary = c.told
		var previous := f.untouchable
		var serial: int = c.cast_id
		# The projectile has to earn a real queued body contact. Stage
		# the defender independently before Fighter tests that impact.
		var observe := func(target: Fighter) -> void:
			if target!=f:
				return
			for row: Dictionary in m.court.hits._q:
				if row.f!=f or row.get("cast",-1)!=serial or row.ev.get_meta(&"pair","")!=order:
					continue
				evidence["ev"] = row.ev
				evidence["part"] = row.part
				if guard=="stone":
					evidence["set"] = Stone.petrify(f,"torso",-1,null,true) and row.part.stone
				elif guard=="shield":
					var side := "L" if f.weapons.L==null else "R"
					if f.weapons[side]!=null:
						return
					f.equip(side,Data.preset("roundShield"))
					var shield: Weapon = f.weapons[side]
					if not is_instance_valid(shield) or not shield.is_shield or shield.holder!=f:
						return
					var box := shield.local_box()
					var center: Vector3 = row.ev.point-SpellHits.dir_of(row.ev)*0.26*f.S
					shield.global_position = center-shield.global_basis*box.get_center()
					evidence["set"] = box.has_point(shield.to_local(center))
				else:
					f.untouchable = true
					evidence["set"] = f.untouchable
				return
		c.body_affected.connect(observe,CONNECT_ONE_SHOT)
		var arrived := await until(HZ,func():return not result.is_empty())
		f.untouchable = previous
		t.check(evidence.get("set",false),guard+" prepared against an actual queued contact")
		if t.check(arrived and result.size()==1,guard+" one paid impact entered the body resolver"):
			t.check(result[0].ev==evidence.get("ev") and result[0].part==evidence.get("part"),guard+" identical receipt and part")
			t.check(result[0].res.get("blocked",false) and bool(result[0].res.get("stone",false))==(guard=="stone"),guard+" normal body rejection")
		await Kit.steps(self,HZ)
		t.check(notes.has("pressure") and not notes.has("pressed") and not notes.has("loss") and not notes.has("marked"),tag+" no blood conversion or guide on rejection")
		t.check(not notes.has("elbow") and not notes.has("knee") and not notes.has("parasite") and not notes.has("well") and not notes.has("snap"),tag+" no brace, life seal or delayed pull on rejection")
		if tag=="force_press":
			t.check(f.arm.L.fore.artery>0.0,"the established artery was not consumed")
	await Kit.close(self,m)


func test_rejected_force_press_does_not_install_a_secondary_effect() -> void:
	await _rejected_arcane("force_press","arcane+blood","shield")


func test_rejected_force_brace_does_not_install_a_secondary_effect() -> void:
	await _rejected_arcane("force_brace","arcane+life","stone")


func test_rejected_life_seal_does_not_install_a_secondary_effect() -> void:
	await _rejected_arcane("life_seal","life+arcane","shield")


func test_rejected_snap_well_does_not_install_a_secondary_effect() -> void:
	await _rejected_arcane("snap_well","arcane+gravity","untouchable")


func test_rejected_blood_sigil_does_not_install_a_secondary_effect() -> void:
	await _rejected_arcane("blood_sigil","blood+arcane","shield")
