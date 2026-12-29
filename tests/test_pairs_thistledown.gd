extends "res://tests/dark_floor_kit.gd"
const ID := "thistledown"
const ORDER := "air+nature"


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
	await friendly_flue(ID,ORDER)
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
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func _hedge(m: DuelMatch) -> Node:
	await lane(m,8.39,5.0)
	var gap := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f),0.49)
	var c := await cast_pair(m,BOOK[ID],"wall",gap)
	if windy_paid(c,ID,"wall") and t.check(await until(HZ*2,func():return is_instance_valid(c) and c.stand.trees.size()>1 and c.stand.cover!=null and float(c.stand.trees[0].t)>float(c.cfg.arm_s)+0.09),"wooden fringe opened"):
		return c
	return null


func test_open_sightlines_between_physical_bushes() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _hedge(m)
	if is_instance_valid(c):
		var a: Dictionary = c.stand.trees[0]
		var b: Dictionary = c.stand.trees[1]
		var center: Vector3 = a.at+Vector3.UP*0.48
		var opening: Vector3 = center.lerp(b.at+Vector3.UP*0.48,0.50)
		var d: Vector3 = c.flat_aim()*0.68
		t.check(c.stand.trees.size()<=Tuning.i("combo.thistledown.bushes") and a.body!=b.body and a.body.kind=="wood","distinct real wood inside one stand")
		t.check(not c.sees(center-d,center+d) and c.sees(opening-d,opening+d),"cover with a real gap")
	await Kit.close(self,m)


func test_a_contacting_blade_cuts_only_one_stem() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _hedge(m)
	if is_instance_valid(c):
		var n: int = c.stand.trees.size()
		var pt: Vector3 = c.stand.trees[0].at+Vector3.UP*0.24
		var cover: SpellFx = c.stand.cover
		c.blade(pt-c.flat_aim(),pt+c.flat_aim(),0.063)
		t.check(c.stand.trees.size()==n-1 and c.told.has("felled") and not cover.done,"a local cut leaves the other cover intact")
	await Kit.close(self,m)


func test_dry_wood_takes_fire_and_can_be_watered() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _hedge(m)
	if is_instance_valid(c):
		var stem: Dictionary = c.stand.trees[0]
		var at: Vector3 = stem.at+Vector3.UP*0.51
		c.flame(at,0.16)
		t.check(stem.burn>0.0 and c.told.has("kindled"),"dry thorns caught fire")
		c.water(at,0.21)
		t.check(stem.burn<=0.0 and stem.wet>0.0 and c.told.has("watered"),"water saved that stem")
	await Kit.close(self,m)


func test_real_crossing_scratches_without_a_grip() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _hedge(m)
	if is_instance_valid(c):
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var stem: Dictionary = c.stand.trees[1]
		var marks: Dictionary = c.told
		var who := f.get_instance_id()
		f.teleport(stem.at+c.flat_aim()*0.49,true)
		if t.check(await until(HZ,func():return marks.has("scratched") and not hits.is_empty()),"entered an actual fringe"):
			t.check(marks.scratched.fighter==f and c.scratches.has(who) and f.state=="stand","wound on an intact leg, no grip")
			var spent := 0.0
			for hit: Dictionary in hits:
				spent += hit.h.momentum()
			t.check(spent>0.0 and spent<=c.budget+0.001,"a scratch shares the pressure budget")
	await Kit.close(self,m)


func test_sawing_a_gap_removes_the_pressure_at_that_spot() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _hedge(m)
	if is_instance_valid(c):
		var at: Vector3 = c.stand.trees[0].at
		var other: Vector3 = c.stand.trees[1].at
		var mid := at+Vector3.UP*0.39
		c.blade(mid-c.flat_aim(),mid+c.flat_aim(),0.028)
		await Kit.steps(self,HZ/6)
		t.check(c.posts.all(func(foot):return foot.distance_to(at)>0.58),"no pressure left in the cut")
		t.check(c.posts.any(func(foot):return foot.distance_to(other)<0.21),"adjacent pressure still present")
	await Kit.close(self,m)
