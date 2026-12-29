extends "res://tests/dark_floor_kit.gd"
const ID := "flanker"
const ORDER := "beasts+illusion"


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


func test_the_return_crosses_the_opposite_shoulder_before_biting() -> void:
	var m := await lab_match(BOOK[ID])
	# Leave room around both shoulders for the entire swept return arc.
	# The paired shelter control adds a real slab behind the target.
	await lane(m,2.44,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var limit: float = c.budget
		if t.check(await until(2*HZ,func():return notes.has("first_wound")),"a paid contact started the flank"):
			t.check(hits.size()==1 and notes.picture==hits[0].part,"the silent copy grips the actual bite")
			t.check(not notes.has("second_wound") and c.pets.size()==1,"one animal must make the journey")
			var returned: bool = await until(HZ,func():return notes.has("second_wound"))
			if t.check(returned,"rear attack caused a second real injury, observed "+str(notes.keys())):
				t.check(notes.front.dot(notes.behind)<-0.78 and notes.has("pounced"),"across the body")
				t.check(hits.size()==2 and hits[0].h!=hits[1].h and hits[0].h.momentum()+hits[1].h.momentum()<=limit+0.0001,"distinct bites, one budget")
			await Kit.steps(self,HZ)
			t.check(hits.size()<=2,"the ghost cannot attack")
	await Kit.close(self,m)


func test_putting_a_back_to_stone_denies_the_second_bite() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.86,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("first_wound")),"the real first bite"):
			var place := f.torso.global_position-(notes.front as Vector3)*0.87
			place.y = 0.66
			var block := StaticBody3D.new()
			var shell := CollisionShape3D.new()
			var slab := BoxShape3D.new()
			slab.size = Vector3(2.39,1.29,0.27)
			shell.shape = slab
			block.add_child(shell)
			block.collision_layer = VoxelPart.LAYER_WORLD
			m.court.add_child(block)
			block.global_position = place
			block.look_at(place+notes.front,UP)
			t.check(await until(HZ,func():return notes.has("back_wall")),"the hunter could not fit behind the fighter")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()==1 and not notes.has("pounced"),"no shortcut through a wall")
	await Kit.close(self,m)


func test_light_peels_the_false_animal_off_the_bit_part() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.15,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("picture")),"the skin wound owns a ghost") and t.check(c.clings.size()==1,"one limb image"):
			var stamp: Dictionary = c.clings[0]
			var pt: Vector3 = stamp.p.to_global(stamp.local)
			c.lit_segment(pt-UP*0.28,pt+UP*0.28,0.09,null)
			t.check(c.shown and c.clings.is_empty() and c.pets.size()==1,"light reveals the animal and clears only the illusion")
			var fox: CharacterBody3D = c.pets[0]
			pairs_of(m).touch("psychic","bolt",fox.global_position+UP*0.26)
			t.check(notes.has("scared") and c.pets.is_empty(),"psychic takes the physical animal")
			await Kit.steps(self,HZ)
			t.check(not notes.has("second_wound"),"lost body cannot reach round")
	await Kit.close(self,m)


func test_no_step_no_attack_from_the_false_den() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.22,5.0)
	var f := m.wizard(1).f
	var goal := f.torso.global_position
	goal.y = 0.0
	f.teleport(goal+Vector3.FORWARD*3.83,true)
	var c := await cast_pair(m,BOOK[ID],"rune",goal)
	if windy_paid(c,ID,"rune") and t.check(c.pets.size()==1 and not c.trap.is_empty(),"a den and one real animal"):
		var notes: Dictionary = c.told
		var fox: CharacterBody3D = c.pets[0]
		t.check(fox.global_position.distance_to(c.trap.at)>0.48,"guardian behind the image")
		await Kit.steps(self,HZ)
		t.check(c.struck.is_empty() and not notes.has("sprung"),"the decoy cannot trigger itself")
		f.teleport(goal,true)
		t.check(await until(HZ*2,func():return notes.has("first_wound")),"the stepper faces the real bite")
	await Kit.close(self,m)


func test_a_creature_also_owns_the_false_image() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var id := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("picture")),"a creature wound leaves a picture"):
			t.check(notes.receipt==id and notes.picture.fighter==a,"creature is the original owner")
	await shut(d)
