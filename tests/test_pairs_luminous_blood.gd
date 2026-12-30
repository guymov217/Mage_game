extends "res://tests/dark_floor_kit.gd"
const ID := "luminous_blood"
const ORDER := "light+blood"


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


const Stitch := preload("res://scripts/duel/pairs/life_suture.gd")
const TrueLight := preload("res://scripts/duel/pairs/flare_reveal.gd")


func _close_all(f: Fighter) -> void:
	for p: VoxelPart in Stitch.wounds(f):
		Stitch.close(p)


func test_real_loss_marks_only_its_owner_and_sealing_stops_the_trail() -> void:
	var m := await duel()
	await lane(m,6.13,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	f.arm["L"].fore.bleed = 1.21
	var health := f.blood
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(f.has_meta(&"ord_luminous_blood"),"the ray arrived without a flight"):
		var a := f.get_meta(&"ord_luminous_blood") as Node
		if t.check(await until(HZ,func():return TrueLight.marked(f)),"real loss reached the ground"):
			t.check(f.blood<health and hits.size()==1 and hits[0].h.kind=="burn" and not TrueLight.marked(me),"actual loss and one optical pit on the victim")
			var mark: Vector3 = a.points[0].at
			_close_all(f)
			await Kit.steps(self,HZ/4)
			var n := int(a.points.size())
			f.teleport(mark+Vector3.BACK*3.74,true)
			await Kit.steps(self,HZ/2)
			t.check(not TrueLight.marked(f) and a.points.size()==n,"dry steps make no track and clean ground hides again")
			f.teleport(mark,true)
			t.check(await until(HZ/2,func():return TrueLight.marked(f)),"the old stain still betrays its owner")
			t.check(a.points.size()==n and not f.has_meta(&"ord_red_veil") and RuneTrap.claim_control(f,0.1),"no new mark, control or colour denial")
	await Kit.close(self,m)


func test_new_cut_after_the_ray_counts_but_dry_steps_and_the_shooter_do_not() -> void:
	var m := await duel()
	await lane(m,5.81,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(f.has_meta(&"ord_luminous_blood"),"luminous contact"):
		var a := f.get_meta(&"ord_luminous_blood") as Node
		_close_all(f)
		await Kit.steps(self,HZ/2)
		var n := int(a.points.size())
		f.teleport(f.torso.global_position*Vector3(1,0,1)+Vector3.BACK*2.82,true)
		await Kit.steps(self,HZ/3)
		t.check(a.points.size()==n and not m.wizard(0).f.has_meta(&"ord_luminous_blood"),"walking never creates blood")
		f.arm["R"].fore.bleed = 1.13
		t.check(await until(HZ,func():return a.points.size()>n and TrueLight.marked(f)),"a later actual loss outlives the ray")
	await Kit.close(self,m)


func test_strongest_existing_flow_wins_and_only_the_nearest_cut_gets_the_rush() -> void:
	var m := await duel()
	await lane(m,6.13,5.0)
	var f := m.wizard(1).f
	for side: String in ["L","R"]:
		f.arm[side].fore.bleed = 1.03
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(f.has_meta(&"ord_luminous_blood"),"lit pair"):
		var a := f.get_meta(&"ord_luminous_blood") as Node
		var p: VoxelPart = a.nearest
		if t.check(is_instance_valid(p),"real nearest wound"):
			var other: VoxelPart = f.arm["R"].fore if p==f.arm["L"].fore else f.arm["L"].fore
			var amt := p.bleed+p.artery
			var boost := Tuning.f("combo.luminous_blood.bleed_mult")
			t.check(a.boosts(p) and not a.boosts(other),"one cut at a time")
			t.check(is_equal_approx(p.bleed_step(0.0,0.0,0.0,0.0,0.0),amt*boost),"actual drain changes, no permanent wound rewrite")
			p.set_meta(&"razor_wet_until",VoxelPart.clock()+0.2)
			var wet := Tuning.f("blades.wet_bleed_mult")
			t.check(is_equal_approx(p.bleed_step(0.0,0.0,0.0,0.0,0.0),maxf(amt*boost,p.bleed*wet+p.artery)),"wet and luminous do not multiply")
			p.remove_meta(&"razor_wet_until")
			t.check(await until(HZ*2,func():return not a.boosts(p)),"the rush expired")
	await Kit.close(self,m)


func test_beam_refreshes_one_tracker_without_stacking_or_sharing_the_stain() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.88,5.0)
	var f := m.wizard(1).f
	f.arm["L"].fore.bleed = 1.29
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam") and t.check(await until(HZ,func():return f.has_meta(&"ord_luminous_blood")),"beam contact"):
		var a := f.get_meta(&"ord_luminous_blood") as Node
		var limit := float(a.expiry)
		t.check(await until(HZ,func():return a.expiry>limit),"continuing contact maintains the same boost")
		t.check(f.get_meta(&"ord_luminous_blood")==a and not TrueLight.marked(m.wizard(0).f),"owner and tracker unchanged")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)


func test_luminous_stains_stay_public_but_a_changed_side_ends_the_rush() -> void:
	var m := await duel()
	await lane(m,5.92,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var arm: VoxelPart = f.arm["L"].fore
	arm.bleed = 1.73
	var before := f.blood
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(f.has_meta(&"ord_luminous_blood"),"one paid lit contact"):
		var a := f.get_meta(&"ord_luminous_blood") as Node
		if t.check(await until(HZ/2,func():return TrueLight.marked(f) and not a.points.is_empty()),"lit by a real loss"):
			t.check(f.blood<before and a.boosts(arm) and not TrueLight.marked(me),"live payment, exposed owner and active rush")
			var n := int(a.points.size())
			if DisplayServer.get_name()!="headless":
				for v: VoxelShape in [a.bead_view,a.wound_view]:
					t.check(v.layers==1 and v.light.layers==1 and v.count>0,"world geometry and Energy readable by both viewers")
			for body: Fighter in [f,me]:
				body.set_meta(&"duel_players",4)
				body.set_meta(&"duel_side",0)
			t.check(not a.boosts(arm),"no increased loss on a new ally")
			_close_all(f)
			await Kit.steps(self,HZ/4)
			t.check(a.nearest==null and a.points.size()==n and not TrueLight.marked(me),"no extra stain or transferred reveal")
			if DisplayServer.get_name()!="headless":
				t.check(a.wound_view.count==0 and a.bead_view.count>0,"only old beads survive a closed wound")
			for body: Fighter in [f,me]:
				body.remove_meta(&"duel_players")
				body.remove_meta(&"duel_side")
			arm.bleed = 1.09
			t.check(a.clock_s<a.expiry and not a.boosts(arm),"a later cut cannot inherit the abandoned rush")
	await Kit.close(self,m)
