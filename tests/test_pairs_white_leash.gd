extends "res://tests/dark_floor_kit.gd"
const ID := "white_leash"
const ORDER := "arcane+beasts"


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
		t.eq(offer.call(),"wall","moving lane")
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


func test_force_is_paid_and_the_chained_bite_is_separate() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.36,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ*2,func():return hits.size()>=2),"impact followed by a real bite"):
			t.check(hits[0].h.kind=="blunt" and hits[1].h.kind=="cut","the jaw spends its own share after the shell")
			t.check(hits[0].h.momentum()+hits[1].h.momentum()<=cap+0.001,"a single cast allowance")
			t.check(notes.get("radius",INF)<=Tuning.f("combo.arcane_beasts.leash_m"),"skin inside the white boundary")
			var pet: CharacterBody3D = c.pets[0]
			pairs_of(m).touch("psychic","bolt",pet.global_position+UP*0.3)
			t.check(c.pets.is_empty() and not pet.has_meta(&"raised_by"),"the animal and its slot are gone")
	await Kit.close(self,m)


func test_post_waits_for_entry_and_space_breaks_the_chain() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.6,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var spot := m.wizard(0).f.torso.global_position+(f.torso.global_position-m.wizard(0).f.torso.global_position).slide(UP).normalized()*3.23
	spot.y = 0.0
	var c := await cast_pair(m,BOOK[ID],"raise",spot)
	if windy_paid(c,ID,"raise"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("anchor")),"a dog chained to the paid post"):
			var a: Vector3 = notes.anchor
			var d := (f.torso.global_position-a).slide(UP).normalized()
			f.teleport(a+d*4.19,true)
			await Kit.steps(self,HZ/2)
			t.check(hits.is_empty() and not notes.has("bite"),"the dog does not cross to a rival outside")
			var dog: CharacterBody3D = c.pets[0]
			f.teleport(a+d*1.25,true)
			t.check(await until(HZ,func():return notes.has("bite")),"an entrant gets bitten")
			if t.check(is_instance_valid(dog),"guard survived"):
				t.check(dog.global_position.distance_to(a)<=c.leash,"swept body inside leash")
				var mid := dog.global_position.lerp(a,0.5)+UP*0.2
				pairs_of(m).touch("space","bolt",mid)
				t.check(c.pets.is_empty() and notes.has("unbound"),"Space severs the actual span")
	await Kit.close(self,m)


func test_two_wall_posts_have_different_anchors() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.13,5.0)
	var spot := m.wizard(1).f.torso.global_position+Vector3.RIGHT*1.31
	spot.y = 0.0
	var c := await cast_pair(m,BOOK[ID],"wall",spot)
	if windy_paid(c,ID,"wall"):
		if t.check(await until(HZ*2,func():return is_instance_valid(c) and c.pets.size()==2),"both ends of the pane are paid"):
			var a: Vector3 = c.pets[0].origin
			var b: Vector3 = c.pets[1].origin
			t.check(a.distance_to(b)>2.0,"two distinct posts")
			c.felt("space",a+UP*0.18,0.13,1.0,Vector3.INF)
			t.check(c.pets.size()==1 and c.pets[0].origin==b,"a local cut spares the other leash")
	await Kit.close(self,m)


func test_paid_sections_and_anchor_on_a_moving_animal() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.has("anchor") and a.visual.cell_count()<cells),"the impact opened actual hide before the patrol")
	await shut(d)
