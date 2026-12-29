extends "res://tests/dark_floor_kit.gd"
const ID := "iron_beetle"
const ORDER := "beasts+metal"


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
		t.eq(offer.call(),"rune","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_wand_is_still_held_while_the_real_arm_sags() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.17,5.0)
	var wiz := m.wizard(1)
	var f := wiz.f
	var hand := wiz.wand_side()
	var other := "R" if hand=="L" else "L"
	var p: VoxelPart = f.arm[hand].fore
	var w := wiz.held_wand()
	var kg := p.mass
	var a := CastBody.injury_tremor(wiz,hand)
	var b := CastBody.injury_tremor(wiz,other)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("clamped")),"magnetic bite settled"):
			var q: Dictionary = f.get_meta(&"ord_iron_clamp")
			var mark := wiz.wand_mark(f.hand_world(hand)+Vector3(sin(f.yaw),0.0,cos(f.yaw))*6.0,hand)
			t.check(notes.bite==p and notes.clamped==p and w.holder==f and q.piece in m.court.solid.lodged_on(f),"the actual holder keeps the wand and a real metal pincer")
			t.check(is_equal_approx(p.mass,kg+Tuning.f("metal.lodge_mass")) and float(mark.y)<0.0 and float(mark.get("tuck",0.0))>0.0,"weight, sag and shorter reach agree")
			t.check(CastBody.injury_tremor(wiz,hand)>a and is_equal_approx(CastBody.injury_tremor(wiz,other),b),"the other arm remains steady")
			var ci: CasterInput = m.inputs[1]
			t.check(ci.swap_hand(),"the loaded arm can give up the wand")
			# Starting the swap and receiving the wand are different physics frames.
			t.check(await until(ceili(Tuning.f("casting.hand_swap_s")*HZ)+3,func():return wiz.wand_side()==other and wiz.held_wand()==w),"the same wand arrives in the opposite hand")
			t.check(CastBody.beetle_load(wiz,hand).is_empty(),"the old hand loses the penalty on transfer")
			await Kit.steps(self,2)
			t.check(notes.has("released") and not f.has_meta(&"ord_iron_clamp") and q.piece.state!=SolidPieces.LODGED and is_equal_approx(p.mass,kg),"the pincer and its exact mass detach together")
	await Kit.close(self,m)


func test_psychic_and_lightning_remove_the_live_hull() -> void:
	for counter: String in ["psychic","lightning"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,5.83,5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(2*HZ,func():return notes.has("clamped")),"a paid clamp before the counter"):
				var q: Dictionary = f.get_meta(&"ord_iron_clamp")
				var pet: CharacterBody3D = q.pet
				pairs_of(m).touch(counter,"bolt",pet.global_position+pet.hull.position)
				t.check(not pet.has_meta(&"raised_by") and c.loads.is_empty() and not f.has_meta(&"ord_iron_clamp") and q.piece.state!=SolidPieces.LODGED,"the counter frees metal, arm and summon slot")
		await Kit.close(self,m)


func test_real_wrist_wound_cannot_overwrite_shared_immunity() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.83,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(RuneTrap.claim_control(f,1.86),"another effect already owns control")
		t.check(await until(2*HZ,func():return notes.has("receipt")),"a real bite is still possible")
		await Kit.steps(self,5)
		t.check(not notes.has("clamped") and not f.has_meta(&"ord_iron_clamp"),"no second control")
	await Kit.close(self,m)


func test_nova_can_load_a_real_loose_wand_and_then_release_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.17,5.0)
	var owner_ := m.wizard(1)
	var c := await cast_pair(m,BOOK[ID],"nova",foot_of(owner_.f))
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		var w := owner_.f.release(owner_.wand_side())
		if t.check(is_instance_valid(w),"one genuine loose wand"):
			var kg := w.mass
			w.global_position = foot_of(m.wizard(0).f)+Vector3.BACK*1.48+UP*0.29
			w.linear_velocity = Vector3.ZERO
			w.angular_velocity = Vector3.ZERO
			if t.check(await until(HZ,func():return notes.has("ballast")),"a spare beetle chose the metal"):
				t.check(w==notes.ballast and w.holder==null and w.mass>kg and not w.freeze,"a physical burden with no forced transfer")
				t.check(await until(2*HZ,func():return not w.has_meta(&"ord_beetle_ballast")),"the loan ended")
				t.check(is_equal_approx(w.mass,kg),"initial wand mass restored")
	await Kit.close(self,m)


func test_a_paid_creature_bite_leaves_a_cell_anchor() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var before: int = a.visual.cell_count()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("clamped")),"the beetle reaches moving skin"):
			var q: Dictionary = a.get_meta(&"ord_iron_clamp")
			t.check(a.last_spell_id==c.trial_id and a.visual.cell_count()<before and q.link.holds() and q.side=="","it rides a surviving cell, with no phantom wand")
			pairs_in(d).touch("lightning","bolt",q.link.at())
			t.check(notes.has("released") and not a.has_meta(&"ord_iron_clamp"),"lightning frees the living creature")
	await shut(d)
