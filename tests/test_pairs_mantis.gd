extends "res://tests/dark_floor_kit.gd"
const ID := "mantis"
const ORDER := "beasts+blades"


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


func test_repeated_shallow_scissors_share_the_budget() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.17,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var budget: float = c.budget
		t.check(await until(HZ*2,func():return hits.size()>=2),"at least two actual slashes")
		var spent := 0.0
		for q: Dictionary in hits:
			var h: HitEvent = q.h
			spent += h.momentum()
			var depth := float(h.get_meta(&"crush",0.0))
			t.check(depth>0.0 and depth<=0.05 and h.kind=="cut","a shallow scythe")
			t.check(h.has_meta(&"bone_safe") and not h.can_sever and not q.part.severed,"no broken-stage exception")
		t.check(spent<=budget+0.001,"one shared allowance for the entire flurry")
	await Kit.close(self,m)


func test_bait_then_spend_the_real_bolt() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.1,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"raise",f.torso.global_position)
	if windy_paid(c,ID,"raise") and t.check(not c.pets.is_empty(),"a real raised mantis"):
		var pet: CharacterBody3D = c.pets[0]
		var notes: Dictionary = c.told
		var d: Vector3 = c.flat_aim()
		var shot := func() -> void:
			m.court.solid.spawn({"caster":f,"pos":pet.global_position+UP*0.28+d*1.51,"vel":-d*18.0,
				"g":0.0,"form":"bolt","school":"earth","mass_kg":1.02})
		shot.call()
		t.check(await until(HZ/4,func():return notes.has("duck")),"real projectile forces a sidestep")
		if t.check(is_instance_valid(pet),"survives the bait"):
			t.check(notes.get("duck",Vector3.ZERO).length()>0.52,"hull actually moved")
			shot.call()
			var prey: WeakRef = weakref(pet)
			t.check(await until(HZ/2,func():return prey.get_ref()==null),"the second shot catches the committed insect")
	await Kit.close(self,m)


func test_earth_dulls_the_first_blow_and_psychic_ends_the_hunt() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.0,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.pets.is_empty(),"a running mantis"):
		var pet: CharacterBody3D = c.pets[0]
		var notes: Dictionary = c.told
		pairs_of(m).touch("earth","bolt",pet.global_position+UP*0.28)
		if t.check(await until(HZ,func():return not hits.is_empty()),"the hunter reached a body"):
			t.check(notes.has("dulled") and hits[0].h.kind=="blunt","a dull edge does not cut")
			pairs_of(m).touch("psychic","bolt",pet.global_position+UP*0.28)
			t.check(c.pets.is_empty(),"the slot is released")
	await Kit.close(self,m)


func test_actual_beast_paid_for_the_scythes() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var id := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("receipt")==id and notes.has("slash")),"a moving animal actually lost cells")
	await shut(d)

func test_a_ward_interception_cannot_consume_the_only_dodge() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.11,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"raise",f.torso.global_position)
	if windy_paid(c,ID,"raise") and t.check(not c.pets.is_empty(),"a paid hunter with a fresh dodge"):
		var pet: CharacterBody3D = c.pets[0]
		var d: Vector3 = c.flat_aim()
		var shot: SolidPieces.Piece = m.court.solid.spawn({"caster":f,"pos":pet.global_position+UP*0.28+d*1.51,"vel":-d*18.0,"g":0.0,"form":"bolt","school":"earth","mass_kg":1.02})
		shot.state = SolidPieces.WAIT_WARD
		c._duck(pet)
		t.check(not pet.cut_back and not c.told.has("duck"),"a projectile held at Ward cannot spend the sidestep")
		shot.state = SolidPieces.FLY
		c._duck(pet)
		t.check(pet.cut_back and c.told.has("duck"),"a live hostile bolt can still bait the movement")
	await Kit.close(self,m)
