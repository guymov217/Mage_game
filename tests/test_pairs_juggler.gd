extends "res://tests/dark_floor_kit.gd"
const ID := "juggler"
const ORDER := "beasts+levitation"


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
	await _moving(ID,ORDER)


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


func _moving(id: String, order: String) -> void:
	var m := await lab_match(BOOK[id])
	await lane(m,5.6,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,order)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[id],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[id],"bolt",0.24,first))
	if t.check(ci.charged(),"a real Bolt is waiting"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.53)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"actual motion at release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,id,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(HZ,func():return not hits.is_empty()),"intercept the advancing rival")
			await Kit.steps(self,HZ/2)
			t.check(notes.has("pressure") and hits.size()>=1 and hits.size()<=4,"bounded contacts on this moving body")
	await Kit.close(self,m)


func test_second_bite_bats_without_renewing_control() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.93,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var id := f.get_instance_id()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("floating")),"a real paid bite begins one float"):
			var end: float = c.rides[id].end
			var start: Vector3 = c.rides[id].start
			if t.check(await until(HZ,func():return notes.has("bat")),"second physical touch"):
				t.check(hits.size()>=2 and f.torso.global_position.y>start.y+0.05,"two actual contacts and a lifted torso")
				t.check(c.rides.has(id) and is_equal_approx(end,c.rides[id].end),"no lease extension")
				t.check(not is_instance_valid(f.grabbed_by),"casting remains available")
			await Kit.steps(self,HZ*2)
			t.check(not is_instance_valid(c) or c.rides.is_empty(),"normal gravity resumes")
	await Kit.close(self,m)


func test_gravity_cancels_the_ride_without_deleting_the_runner() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.97,5.0)
	var f := m.wizard(1).f
	var initial := f.torso.gravity_scale
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("floating")),"a real airborne victim"):
			pairs_of(m).touch("gravity","bolt",f.torso.global_position)
			t.check(c.rides.is_empty() and notes.has("grounded") and not c.pets.is_empty(),"gravity cancels only the float")
			await Kit.steps(self,HZ/2)
			t.check(c.rides.is_empty() and f.torso.gravity_scale==initial,"a later contact cannot buy the float back")
	await Kit.close(self,m)


func test_psychic_interrupts_the_guard() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.36,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"raise",f.torso.global_position)
	if windy_paid(c,ID,"raise") and t.check(not c.pets.is_empty(),"a real guard"):
		var actor: CharacterBody3D = c.pets[0]
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ/2)
		t.check(not notes.has("bite"),"the guard respects its home radius")
		pairs_of(m).touch("psychic","bolt",actor.global_position+UP*0.28)
		t.check(c.pets.is_empty() and not actor.has_meta(&"raised_by"),"psychic frees its slot")
	await Kit.close(self,m)


func test_a_moving_beast_pays_for_the_first_hit() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var id := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("receipt")==id and notes.has("bite")),"a moving beast lost actual cells")
	await shut(d)
