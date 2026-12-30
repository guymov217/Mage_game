extends "res://tests/dark_floor_kit.gd"
const ID := "drag_root"
const ORDER := "life+nature"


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
		t.eq(offer.call(),"wall","ground crossing")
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


func test_the_pod_allows_short_steps_but_refuses_a_dash_and_hop_until_burned() -> void:
	var m := await duel()
	await lane(m,5.74,5.0)
	var w := m.wizard(1)
	var f := w.f
	var dash := DuelDodge.of(w)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("drag")),"a real ankle caught"):
			var q: Dictionary = c.knots[f.get_instance_id()]
			t.check(not dash.can_dash() and not w.jump() and not RuneTrap.claim_control(f,0.1),"one shared escape limit")
			# Wait out the initial jolt, then measure one full third of
			# a second of walking inside this same ankle claim.
			await Kit.steps(self,HZ/2)
			var ci: CasterInput = m.inputs[1]
			ci.human = false
			var wish := Vector3.BACK
			ci.move_axis = Vector2(wish.dot(ci.cam.flat_right()),wish.dot(ci.cam.flat_forward()))
			await Kit.steps(self,HZ/10)
			t.check(f.has_meta(&"ord_drag_root") and f.state=="stand" and not dash.can_dash(),"the same ankle remains bound during the step")
			var a := f.torso.global_position
			for i: int in HZ/3:
				ci.move_axis = Vector2(wish.dot(ci.cam.flat_right()),wish.dot(ci.cam.flat_forward()))
				await Kit.steps(self,1)
			ci.move_axis = Vector2.ZERO
			print("ROOT_STEP ",(f.torso.global_position-a).dot(wish)," ",f.state," rooted ",f.has_meta(&"ord_drag_root")," leg ",q.p.freeze)
			var progress := (f.torso.global_position-a).dot(Vector3.BACK)
			t.check(progress>0.017 and progress<0.62 and not q.p.freeze and f.has_meta(&"ord_drag_root"),"short steps with a live knee")
			pairs_of(m).touch("fire","blunt",q.p.global_position)
			t.check(notes.has("burnt") and not f.has_meta(&"ord_drag_root") and hits.size()==1,"the clump alone burned away")
			t.check(await until(HZ/2,func():return dash.can_dash()),"ordinary dodge restored")
	await Kit.close(self,m)


func test_drag_is_a_tradeoff_even_a_following_telekinetic_launch_only_rocks() -> void:
	var m := await duel()
	await lane(m,5.94,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("drag")),"paid seed acquired its own victim"):
			var kn := m.court.knock
			var before := kn.record.size()
			Knockback.push_only(f,480.0,Vector3.BACK,f.torso.global_position,"telekinesis")
			if t.check(kn.record.size()>before,"actual follow-up push"):
				var row: Dictionary = kn.record.back()
				t.check(row.f==f and row.tier==Knockback.ROCK and not kn.gripped(f),"the launch is downgraded")
				t.check(float(row.dv)>0.0 and float(row.dv)<=Tuning.f("combo.anchored.max_shove_m")/Tuning.f("combo.anchored.brake_s")+0.001,"a small nonzero push")
			t.check(await until(2*HZ,func():return not f.has_meta(&"ord_drag_root")),"the anchor expires after one window")
	await Kit.close(self,m)


func test_ally_gets_the_brace_and_one_existing_cut_closed_without_damage_or_push() -> void:
	var m := await duel()
	await lane(m,6.13,5.0)
	var f := m.wizard(1).f
	for body: Fighter in [f,m.wizard(0).f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	var p := f.torso
	var i := p.alive.find(1)
	if t.check(i>=0,"fixture has a living voxel"):
		p.remove_voxels([i],false)
		p.open_wound(p.local_of(i),UP,false)
		p.bleed = 3.4
		f.head.bleed = 0.91
		var before := _voxels(f)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",p.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(HZ,func():return notes.has("brace")),"allied foot caught the travelling pod")
			t.check(notes.get("sealed")==p and p.bleed==0.0 and f.head.bleed>0.0,"only the more serious cut")
			t.check(hits.is_empty() and not notes.has("paid_off") and not notes.has("pressure") and before==_voxels(f),"no entry hit or friendly launch")
	await Kit.close(self,m)


func test_shared_control_immunity_keeps_the_contact_but_not_the_drag() -> void:
	var m := await duel()
	await lane(m,5.86,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(RuneTrap.claim_control(f,0.42),"reserve another control while the seed is airborne")
		t.check(await until(HZ,func():return hits.size()==1),"the pod still made contact")
		t.check(not f.has_meta(&"ord_drag_root") and not notes.has("drag"),"no stacked slow")
	await Kit.close(self,m)


func _standing_hedge(cut: bool) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,8.25,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var start: int = m.casters[0].events.size()
	var c := await cast_pair(m,BOOK[ID],"raise",Vector3(0,0,5))
	var receipts: Array = m.casters[0].events.slice(start).filter(func(ev: CastEvent):return ev.mana_before>ev.mana_after or ev.blood_debt>0.0)
	if windy_paid(c,ID,"raise") and t.check(receipts.size()==1 and receipts[0]==c.ev,"one paid release from this hand"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("hedge")),"one paid hedge"):
			var at: Vector3 = notes.hedge
			await Kit.steps(self,HZ/4)
			t.check(not notes.has("pressure") and not c.roots.is_empty(),"no earlier crossing")
			if cut:
				var blade := at+Vector3.UP*0.24
				c.blade(blade-Vector3.RIGHT,blade+Vector3.RIGHT,0.15)
				t.check(notes.has("cut") and c.roots.is_empty(),"physical bar removed")
			f.teleport(at,true)
			await Kit.steps(self,HZ/3)
			t.check(notes.has("drag")!=cut and notes.has("pressure")!=cut,"crossing is dangerous only at a live stem")
			t.eq(hits.size(),0 if cut else 1,"contact follows the real stem")
	await Kit.close(self,m)


func test_a_cut_gap_stays_safe_on_the_next_crossing() -> void:
	await _standing_hedge(false)
	await _standing_hedge(true)
