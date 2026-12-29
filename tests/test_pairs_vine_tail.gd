extends "res://tests/dark_floor_kit.gd"
const ID := "vine_tail"
const ORDER := "life+beasts"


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


func test_a_physical_bite_then_a_single_contested_sprout() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.22,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return hits.size()>=2 and notes.has("bite")),"a seed then a close bite"):
			t.check(hits[0].h.kind=="blunt" and hits[1].h.kind=="cut" and notes.bite==hits[1].part,"two distinct physical contacts")
			var pet: CharacterBody3D = c.pets[0]
			var foot := pet.global_position
			f.teleport(foot+Vector3.FORWARD*3.56,true)
			pet.retire("slain")
			if t.check(notes.has("sprouted"),"the dying runner handed off one sprout"):
				var a: Vector3 = notes.sprouted
				t.check(c.pets.is_empty() and a.distance_to(foot)<0.19,"the pickup is at the final footprint")
				me.torso.bleed = 2.1
				me.head.bleed = 0.83
				me.teleport(a,true)
				t.check(await until(HZ*2,func():return notes.has("picked")),"one friendly step")
				t.check(notes.get("healed")==me.torso and me.torso.bleed==0.0 and me.head.bleed>0.0,"only one cut closes")
				t.check(not is_instance_valid(c) or c.sprout.is_empty(),"one use")
	await Kit.close(self,m)


func test_an_enemy_can_deny_but_cannot_borrow_the_heal() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.63,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("hatched")),"a runner hatched"):
			c.pets[0].retire("slain")
			if t.check(notes.has("sprouted"),"a sprout on the floor"):
				f.torso.bleed = 1.56
				f.teleport(notes.sprouted,true)
				t.check(await until(HZ*2,func():return notes.has("denied")),"an opposing foot denied the pickup")
				t.check(notes.get("denied")==f.get_instance_id() and not notes.has("healed") and f.torso.bleed>0.0,"no healing across teams")
	await Kit.close(self,m)


func test_fire_consumes_the_new_sprout() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.48,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("hatched")),"actual animal"):
			c.pets[0].retire("slain")
			if t.check(notes.has("sprouted"),"seedling available"):
				pairs_of(m).touch("fire","bolt",notes.sprouted)
				t.check(c.sprout.is_empty() and notes.has("burned") and not notes.has("picked"),"fire before the first step")
	await Kit.close(self,m)


func test_psychic_never_leaves_a_pickup_in_the_story_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("hatched") and a.visual.cell_count()<cells),"the moving beast lost real cells"):
			c.felt("psychic",c.pets[0].global_position+UP*0.27,0.37,1.0,Vector3.INF)
			t.check(c.pets.is_empty() and not notes.has("sprouted"),"no sprout on a psychic removal")
	await shut(d)
