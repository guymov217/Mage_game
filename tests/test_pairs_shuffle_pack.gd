extends "res://tests/dark_floor_kit.gd"
const ID := "shuffle_pack"
const ORDER := "illusion+beasts"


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


func test_a_real_projectile_can_only_spend_one_shuffle() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.28,5.0)
	var foe_ := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"raise",foe_.torso.global_position)
	if windy_paid(c,ID,"raise") and t.check(c.pets.size()==1 and c.prints.size()==3,"four images, one actor"):
		var pet: CharacterBody3D = c.pets[0]
		var notes: Dictionary = c.told
		var hp: float = pet.hp
		var key := pet.get_instance_id()
		var shoot := func() -> void:
			var face: Vector3 = pet.face
			m.court.solid.spawn({"caster":foe_,"pos":pet.global_position+UP*0.28+face*0.99,"vel":-face*19.0,
				"g":0.0,"form":"bolt","school":"earth","mass_kg":1.12})
		shoot.call()
		if t.check(await until(HZ/3,func():return notes.has("swap")),"a live hit caught the first fox") and t.check(is_instance_valid(pet),"the slot survived"):
			var swap: Dictionary = notes.swap
			t.eq(swap.id,key,"same hunter")
			t.check(pet.global_position.is_equal_approx(swap.to) and swap.from.distance_to(swap.to)>0.5,"the hull reached the decoy")
			t.check(c.prints[swap.slot].is_equal_approx(swap.from) and pet.hp==hp and c.trades==1,"no damage and one spent escape")
			shoot.call()
			t.check(await until(HZ/3,func():return notes.has("slain")),"the next impact kills the same one")
			t.check(not is_instance_valid(pet) or pet.dead,"no unregistered real fox remains")
	await Kit.close(self,m)


func test_preemptive_light_and_area_scatter() -> void:
	for element: String in ["light","earth","psychic"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,7.83,5.0)
		var c := await cast_pair(m,BOOK[ID],"raise",m.wizard(1).f.torso.global_position)
		if windy_paid(c,ID,"raise") and t.check(c.pets.size()==1,"one living fox"):
			var pet: CharacterBody3D = c.pets[0]
			var notes: Dictionary = c.told
			pairs_of(m).touch(element,"burst",pet.global_position+UP*0.27)
			if element=="light":
				t.check(c.prints.is_empty() and notes.has("revealed") and c.pets.size()==1,"light clears only false shapes")
				t.check(not c.trade(pet),"no false landing spot")
			else:
				t.check(c.pets.is_empty() and not notes.has("swap"),"area and psychic bypass the shuffle")
				t.check(notes.has("scared" if element=="psychic" else "swept"),"matched the actual counter")
		await Kit.close(self,m)


func test_silent_flight_and_real_bites_share_one_budget() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.71,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var limit: float = c.budget
		t.check(c.thrown.size()==1 and c.traces.size()==3,"one real bolt, three soundless coordinates")
		t.check(await until(HZ*2,func():return notes.has("receipt")),"the real fox bit after the solid hit")
		await Kit.steps(self,HZ/2)
		var total := 0.0
		for q: Dictionary in hits:
			total += q.h.momentum()
		t.check(notes.has("entry") and notes.has("rustle") and hits.size() in [2,3],"no phantom hits")
		t.check(total>0.0 and total<=limit+0.0001,"shared impulse")
	await Kit.close(self,m)


func test_familiar_skins_follow_the_summoner_and_drop_on_light() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.11,5.0)
	var owner := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue") and t.check(c.masks.size()==3,"three clothed silhouettes"):
		await Kit.steps(self,6)
		for skin: Node3D in c.masks:
			t.check(skin._caster==owner and not skin is CollisionObject3D,"the same exact caster, no extra body")
		t.check(c.reflection(owner,m.wizard(1).f.torso.global_position).is_finite(),"visible image available to the seeker")
		c.lit_segment(owner.torso.global_position,owner.torso.global_position+UP,0.1,owner)
		t.check(c.masks.is_empty() and c.prints.is_empty() and c.pets.size()==1,"real coat survives light")
		t.check(not c.reflection(owner,owner.torso.global_position).is_finite(),"the seeker has no ghost")
	await Kit.close(self,m)


func test_creature_room_gets_exactly_one_hunter() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var id := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("receipt")==id),"the real animal took cells from the targeted creature")
		t.eq(notes.get("summon"),notes.get("appeared"),"one physical registration")
	await shut(d)
