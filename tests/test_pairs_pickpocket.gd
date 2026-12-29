extends "res://tests/dark_floor_kit.gd"
const ID := "pickpocket"
const ORDER := "telekinesis+space"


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
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_the_same_wand_moves_and_the_other_hand_can_draw() -> void:
	var m := await duel()
	await lane(m,7.46,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var ci: CasterInput = m.inputs[1]
	var before := ci.wand_hand()
	var w := m.wizard(1).held_wand()
	var old := w.global_position
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("plucked")),"the paid hand pulls the original wand"):
			t.check(notes.deposited==w and w.holder==null and old.distance_to(w.global_position)>Tuning.f("combo.disarm_max_m"),"the caster-side portal can exceed the local disarm cap")
			t.check(absf((w.global_position-me.torso.global_position).slide(UP).length()-Tuning.f("combo.pickpocket.drop_m"))<0.41,"an accessible destination in front of the caster")
			t.check(ci.wand_hand()==1-before and ci.holds_wand(1-before) and not ci.holds_wand(before),"only the spare hand can continue")
			t.check(not me.pick_up("L",w) and w.holder==null,"foreign caster cannot equip the wand")
			var near := w.global_position+Vector3.BACK*0.48
			near.y = me.torso.global_position.y-me.torso_y*me.S
			f.teleport(near,true)
			t.check(await until(HZ,func():return w.holder==f),"the owner walks over to reclaim it")
			t.check(m.wizard(1).held_wand()==w and not f.has_meta(&"ord_pick_claim"),"the exact wand returns to normal input")
	await Kit.close(self,m)


func test_arcane_breaks_a_real_pull_without_teleporting_the_wand() -> void:
	var m := await duel()
	await lane(m,6.77,5.0)
	var f := m.wizard(1).f
	var w := m.wizard(1).held_wand()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.pulls.has(f.get_instance_id()),"the dry hand is still gripping"):
		var notes: Dictionary = c.told
		var q: Dictionary = c.pulls[f.get_instance_id()]
		pairs_of(m).touch("arcane","bolt",q.exit)
		await Kit.steps(self,HZ)
		t.check(notes.has("sealed") and not notes.has("deposited") and w.holder==f and not f.has_meta(&"ord_pick_claim"),"Arcane saves the real wand")
	await Kit.close(self,m)


func test_imbue_recovers_only_the_wand_that_was_coated() -> void:
	# This is a mantle. Use the same live school lesson as the other
	# mantle cases, since the regular duel book excludes Imbue.
	var m := await lab_match(BOOK[ID])
	await lane(m,5.16,5.0)
	var owner_ := m.wizard(0)
	var w := owner_.held_wand()
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		var notes: Dictionary = c.told
		t.check(owner_.f.release(owner_.wand_side())==w,"the physical grip really opened")
		t.check(await until(HZ,func():return notes.has("recalled")),"a ring catches the loose wand")
		t.check(owner_.held_wand()==w and w.holder==owner_.f and not w.freeze,"one working wand and one holder")
	await Kit.close(self,m)


func test_a_floor_ring_can_swallow_a_loose_wand() -> void:
	var m := await duel()
	await lane(m,7.82,5.0)
	var rival := m.wizard(1)
	var f := rival.f
	var at := foot_of(f)+Vector3.LEFT*2.47
	var c := await cast_pair(m,BOOK[ID],"rune",at)
	if windy_paid(c,ID,"rune") and t.check(not c.trap.is_empty(),"a real floor ring"):
		var notes: Dictionary = c.told
		var w := f.release(rival.wand_side())
		if t.check(is_instance_valid(w),"the enemy dropped the original weapon"):
			w.global_position = c.trap.at+UP*0.34
			w.angular_velocity = Vector3.ZERO
			w.linear_velocity = Vector3.ZERO
			if t.check(await until(HZ,func():return notes.has("swallowed")),"the loose object itself touches the ring"):
				t.check(notes.swallowed==w and w.holder==null and not notes.has("pressure") and c.trap.is_empty(),"only the weapon crossed")
	await Kit.close(self,m)


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var id := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("pressure",-1)==id),"the hand reaches real flesh even on an unarmed target")
		t.check(not notes.has("plucked") and not notes.has("ring"),"no invented weapon or disarm")
	await shut(d)


func test_same_wand_recapture_and_freeze_cannot_restart_the_disarm() -> void:
	var m := await duel()
	await lane(m,8.2,5.0)
	var wiz := m.wizard(1)
	var f := wiz.f
	var side := wiz.wand_side()
	var w := wiz.held_wand()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("plucked")),"a paid loss"):
			var max_time := Tuning.f("combo.pickpocket.recall_s")
			t.check(max_time<3.0,"a dropped wand has a short fallback")
			w.freeze = true
			await Kit.steps(self,HZ/2)
			var before: Dictionary = f.get_meta(&"ord_pick_claim")
			var remaining: float = before.left
			preload("res://scripts/duel/pairs/pick_claim.gd").lease(f,w,side)
			var after: Dictionary = f.get_meta(&"ord_pick_claim")
			t.check(is_equal_approx(remaining,after.left) and remaining<max_time-0.21,"another ring cannot reset the first deadline")
			t.check(await until(ceili(remaining*HZ)+5,func():return w.holder==f),"an otherwise unowned frozen wand returns on schedule")
			t.check(not w.freeze and wiz.held_wand()==w and not w.has_meta(&"ord_pick_owner") and not f.has_meta(&"ord_pick_claim"),"normal grip and no orphan lease")
	await Kit.close(self,m)


func test_a_dry_two_hand_brace_buys_time_but_a_wet_grip_does_not() -> void:
	var m := await duel()
	await lane(m,7.16,5.0)
	var wiz := m.wizard(1)
	var f := wiz.f
	var w := wiz.held_wand()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.pulls.has(f.get_instance_id()),"a real pull with a valid drawn target"):
		var q: Dictionary = c.pulls[f.get_instance_id()]
		var was := f.two_handed
		var side := f.two_side
		f.two_handed = false
		var duration: float = c._warning(f,q.side,q.p,false)
		f.two_side = q.side
		f.two_handed = true
		var braced: float = c._warning(f,q.side,q.p,false)
		var wet: float = c._warning(f,q.side,q.p,true)
		f.two_handed = was
		f.two_side = side
		t.check(duration>0.0 and braced>duration and wet==0.0,"dry bracing grants counterplay without protecting a wet hand")
		pairs_of(m).touch("arcane","bolt",q.exit)
		t.check(c.pulls.is_empty() and w.holder==f,"an actual reaction saved the physical wand")
	await Kit.close(self,m)


func test_foreign_transit_keeps_the_wand_until_release_and_the_active_hand_catches_it() -> void:
	var m := await duel()
	await lane(m,7.3,5.0)
	var wiz := m.wizard(1)
	var f := wiz.f
	var side := wiz.wand_side()
	var spare := "R" if side=="L" else "L"
	var w := wiz.held_wand()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("plucked")),"a paid disarm"):
			w.set_meta(&"pinch_transit",f.get_instance_id())
			w.freeze = true
			preload("res://scripts/duel/pairs/pick_claim.gd").step(wiz,Tuning.f("combo.pickpocket.recall_s")+0.1,spare)
			t.check(w.holder==null and f.has_meta(&"ord_pick_claim"),"an active loan cannot be stolen back")
			w.remove_meta(&"pinch_transit")
			preload("res://scripts/duel/pairs/pick_claim.gd").step(wiz,1.0/HZ,spare)
			t.check(w.holder==f and f.weapons[spare]==w and not w.freeze,"recovery follows an active spare-hand stroke")
	await Kit.close(self,m)
