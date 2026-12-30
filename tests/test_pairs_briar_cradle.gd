extends "res://tests/dark_floor_kit.gd"
const ID := "briar_cradle"
const ORDER := "nature+space"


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
	var m := await duel()
	await lane(m,5.7,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.24,first))
	if t.check(ci.charged(),"the ordinary duel has a charged Bolt"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.48)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"the rival moved before release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(HZ,func():return not hits.is_empty()),"the paid cast reached the moving rival")
			await Kit.steps(self,HZ)
			t.check(hits.size()==(2 if notes.has("landing") else 1) and notes.has("pressure"),"the only second wound is a paid landing")
	await Kit.close(self,m)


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


func test_crossing_drop_and_real_cushioned_wound_share_one_immunity_deadline() -> void:
	var m := await duel()
	await lane(m,5.79,5.0)
	var f := m.wizard(1).f
	var id := f.get_instance_id()
	var y := f.torso.global_position.y
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("passed")),"an actual vertical crossing"):
			var deadline: float = RuneTrap._cc_until[id]
			t.check(f.torso.global_position.y>y+1.73 and f.torso.linear_velocity.y<0.0 and c.cradles[id].fall.passes==1,"up through the ring, moving down")
			if t.check(await until(HZ*2,func():return notes.has("caught")),"one woven ankle grip at landing"):
				var knot: Node = c.cradles[id].knot
				await Kit.steps(self,3)
				t.check(is_equal_approx(float(notes.landing),float(notes.floor_load)*Tuning.f("combo.nature_space.cushion")) and hits.size()==2,"one thorn and one real cushioned landing")
				t.check(knot.left>0.0 and knot.span<=Tuning.f("combo.nature_space.hold_s") and RuneTrap._cc_until[id]==deadline,"the remainder of one claim")
				t.check(c.fold_mouths().is_empty() and not f.has_meta(&"floor_door_cast") and not f.has_meta(&"freefall_first"),"no stale mouth or dodge after landing")
				await Kit.steps(self,HZ)
				t.check(not is_instance_valid(knot) or knot.done,"the basket opens")
	await Kit.close(self,m)


func test_cut_the_basket_in_flight_to_trade_the_grip_for_full_weight() -> void:
	for counter: String in ["fire","blades"]:
		var m := await duel()
		await lane(m,5.82,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("passed")),"the fall is paid"):
				var q: Dictionary = c.cradles[f.get_instance_id()]
				pairs_of(m).touch(counter,"cut" if counter=="blades" else "blunt",q.at+Vector3.UP*0.29)
				if t.check(await until(HZ*2,func():return notes.has("landing")),"gravity still brings him back"):
					await Kit.steps(self,4)
					t.check(notes.has("parted") and is_equal_approx(float(notes.landing),float(notes.floor_load)) and hits.size()==2,"no discount after "+counter)
					t.check(not notes.has("caught") and not f.has_meta(&"floor_door_cast"),"no grip or gate left")
		await Kit.close(self,m)


func test_arcane_cancels_the_mouth_and_immunity_leaves_only_a_thorn() -> void:
	for counter: String in ["seal","immune"]:
		var m := await duel()
		await lane(m,6.19,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		if counter=="immune":
			t.check(RuneTrap.claim_control(f,1.61),"earlier control")
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if counter=="seal" and t.check(await until(HZ,func():return notes.has("basket")),"readable first ring"):
				pairs_of(m).touch("arcane","blunt",c.cradles[f.get_instance_id()].exit)
				t.check(notes.has("sealed"),"the mouth closed")
			await Kit.steps(self,HZ*2)
			t.check(hits.size()==1 and notes.has("pressure") and not notes.has("passed") and not notes.has("caught"),"no fall or second claim")
		await Kit.close(self,m)


func test_sleeve_releases_the_holders_real_joint_before_the_escape() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,5.7,5.0)
	var me := m.wizard(0).f
	var holder := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"imbue",holder.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		var notes: Dictionary = c.told
		holder.teleport(foot_of(me)+Vector3.RIGHT*1.82,true)
		var joint := Social.new(m.court).hand_joint(holder,"R",me.torso)
		holder.holding = {"target":{"f":me},"side":"R","part":me.torso,"limb":null,"joint":joint,"extra":null}
		me.grabbed_by = holder
		t.check(is_instance_valid(joint),"a social joint really exists")
		await Kit.steps(self,6)
		t.check(not is_instance_valid(joint) and me.grabbed_by==null and holder.holding==null and notes.has("freed"),"the real connection was removed")
		t.check(notes.get("returned")==holder.get_instance_id() and not notes.has("passed"),"the holder takes the thorn, only the wearer escapes")
		await Kit.steps(self,HZ)
		t.check(not me.has_meta(&"floor_door_cast"),"the rescue cannot leave a lease")
	await Kit.close(self,m)


func test_arcane_near_the_overhead_lip_must_reach_its_visible_side() -> void:
	var m := await duel()
	await lane(m,6.19,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("basket")),"the paid thorn opened the cradle"):
			var exit: Vector3 = c.cradles[f.get_instance_id()].exit
			var screen := BoxShape3D.new()
			screen.size = Vector3(0.092,0.66,0.82)
			Breakable.make(m.court,"ac_low_wall","stone",exit+Vector3.RIGHT*0.33,0.0,screen,Vector3.ZERO,[],{},false,0.28)
			await Kit.steps(self,2)
			var near_ := exit+Vector3.RIGHT*0.64
			t.check(not c.sees(near_,exit),"a physical screen separates the two sides")
			c.arcane(near_,0.17)
			t.check(not notes.has("sealed") and c.cradles.has(f.get_instance_id()),"the near miss does not cross masonry")
			c.arcane(exit,0.17)
			await Kit.steps(self,HZ)
			t.check(notes.has("sealed") and not notes.has("passed") and hits.size()==1,"the real exposed lip closes before the fall")
	await Kit.close(self,m)
