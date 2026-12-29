extends "res://tests/glass_rule_kit.gd"
const ID := "moths"
const ORDER := "light+beasts"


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
	await moving_lens(ID,ORDER)


func test_paid_contact_on_an_actual_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ*2,func():return marks.get("pressure",-1)==who and marks.has("paid_off")),"one paid strike reached the toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_lens(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"paid book ready"):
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
		t.eq(offer.call(),"","no direct shot into a guard")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","a planted rival")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","a noisy runner")
		foe.airborne = true
		t.eq(offer.call(),"","no trap on airborne feet")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func test_one_swarm_hides_a_line_but_never_stops_the_next_ray() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.45,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c._out(),"the instant hit raised a swarm"):
		var a: Vector3 = c.cloud.global_position
		var d := Vector3.RIGHT*1.67
		var marks: Dictionary = c.told
		t.check(c.cloud.get_meta(&"raised_by",-1)==m.wizard(0).f.get_instance_id(),"a single summon")
		t.check(pairs_of(m).obscures(a-d,a+d) and not c.obscures(a-d+UP*2.1,a+d+UP*2.1),"wings hide only their actual volume")
		t.check(c.sees(a-d,a+d),"the swarm did not put a wall across the lane")
		c.lit_segment(a-d,a+d,0.11,null)
		t.check(marks.has("burned") and not c._out() and not c.obscures(a-d,a+d),"a through ray consumes it without a collision")
	await Kit.close(self,m)


func test_a_moth_nip_is_a_separate_small_cut_after_the_hot_pit() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.24,5.0)
	var f := m.wizard(1).f
	var foot := foot_of(f)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		var budget: float = c.budget
		await Kit.steps(self,roundi(HZ*0.54))
		f.teleport(foot,true)
		t.check(hits.size()==1 and hits[0].h.kind=="burn","the light touched first")
		if t.check(await until(HZ,func():return hits.size()>1),"the wings reached the face"):
			await Kit.steps(self,roundi(HZ*0.43))
			t.check(marks.get("nip")==f.head and hits.size()==2 and hits[1].h.kind=="cut","only one nip on the head")
			t.check(hits[0].h.momentum()+hits[1].h.momentum()<=budget,"one drawing's impulse")
	await Kit.close(self,m)


func test_psychic_removes_the_three_burst_flocks_as_one_summon() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,2.37,5.0)
	var c := await cast_pair(m,BOOK[ID],"burst",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"burst") and t.check(c._out(),"the fan released wings"):
		var marks: Dictionary = c.told
		var lease: Node3D = c.cloud
		t.check(c.flecks.size()==3 and lease.has_meta(&"raised_by"),"three traces share one lease")
		pairs_of(m).touch("psychic","bolt",lease.global_position)
		t.check(marks.has("scared") and not lease.has_meta(&"raised_by") and not c._out(),"one scare frees the slot immediately")
		await Kit.steps(self,HZ)
		t.check(not marks.has("nip"),"no bite after dispersal")
	await Kit.close(self,m)


func test_a_fire_contact_burns_a_paid_curtain_at_its_edge() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.52,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"wall",foot_of(f).lerp(foot_of(m.wizard(0).f),0.45))
	if windy_paid(c,ID,"wall") and t.check(c._out(),"a living curtain"):
		var marks: Dictionary = c.told
		var at: Vector3 = c.cloud.global_position
		var d: Vector3 = c.flat_aim()
		var edge := at+d.cross(UP)*1.39
		t.check(c.obscures(edge-d,edge+d),"the side of the curtain also blocks sight")
		pairs_of(m).touch("fire","bolt",at+UP*3.71)
		t.check(c._out(),"a distant flame misses it")
		pairs_of(m).touch("fire","bolt",edge)
		t.check(not c._out() and marks.has("burned") and not c.obscures(edge-d,edge+d),"a local flame consumes all wings")
	await Kit.close(self,m)


func test_burning_a_curtain_ends_the_crossing_as_well_as_the_picture() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.64,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var middle := foot_of(f).lerp(foot_of(m.wizard(0).f),0.5)
	var c := await cast_pair(m,BOOK[ID],"wall",middle)
	if windy_paid(c,ID,"wall") and t.check(c._out() and not c.posts.is_empty(),"one paid, armed curtain"):
		var marks: Dictionary = c.told
		var foot: Vector3 = c.posts[c.posts.size()/2]
		pairs_of(m).touch("fire","bolt",c.cloud.global_position)
		t.check(marks.has("burned") and c.posts.is_empty() and not c.hazard(foot).is_finite(),"the physical danger left the lane")
		f.teleport(foot,true)
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not marks.has("pressure"),"crossing the cleared line cannot trigger an invisible needle")
	await Kit.close(self,m)
