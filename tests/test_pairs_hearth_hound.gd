extends "res://tests/root_floor_kit.gd"
const ID := "hearth_hound"
const ORDER := "fire+beasts"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"rune")



func test_real_moving_target_and_actual_fireball() -> void:
	var m := await duel()
	await lane(m,6.47,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		var limit := float(c.budget)
		t.check(c.pets.is_empty() and not c.thrown.is_empty(),"no hunter before a real impact")
		for p: VoxelPart in f.parts:
			if not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.18)
		if t.check(await until(2*HZ,func():return marks.has("bite")),"a moving dry foe draws the post-impact bite"):
			await Kit.steps(self,6)
			if t.check(hits.size()==2,"the ball and exactly one real bite"):
				t.check(hits[0].h.kind=="blunt" and hits[1].h.kind=="cut" and hits[0].h.momentum()+hits[1].h.momentum()<=limit+0.001,"separate blows inside one budget")
	await Kit.close(self,m)


func test_native_school_column_is_not_also_a_hunter() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,5.7,5.0)
	var rise: Script = preload("res://scripts/spells/duel_raise.gd")
	var pairs: Node = pairs_of(m)
	var before := int(pairs.serial)
	var cast := await cast_pair(m,BOOK[ID],"raise",foot_of(m.wizard(1).f)-Vector3.RIGHT*1.3)
	var ev: CastEvent = m.casters[0].last_event
	if t.check(ev!=null and ev.spec.subject+"+"+ev.spec.payload==ORDER and ev.spec.form=="raise","a real Fire then Beasts Raise"):
		t.check(cast==null and not ev.has_meta(&"unique_pair") and pairs.serial==before,"one paid native room owner")
		t.check(ev.mana_before>ev.mana_after and is_equal_approx(ev.mana_before-ev.mana_after,ev.spec.mana_cost),"one quoted payment")
		var n := 0
		for node: Node in m.court.get_children():
			if is_instance_of(node,rise) and node.spec==ev.spec:
				n += 1
				t.check(node.coupling!=null,"the original native floor coupling")
		t.eq(n,1,"a single pillar")
	await Kit.close(self,m)


func test_water_stops_the_unhatched_fireball() -> void:
	var m := await duel()
	await lane(m,8.34,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"an unhatched ball"):
		var notes: Dictionary = c.told
		c.water(c.thrown.front().pos,0.59)
		await Kit.steps(self,HZ)
		t.check(notes.has("doused") and not notes.has("appeared") and hits.is_empty(),"no hatch or delayed hit")
	await Kit.close(self,m)


func _meal(case_: String) -> void:
	var m := await duel()
	await lane(m,7.63,5.0)
	var f := m.wizard(1).f
	var at := foot_of(m.wizard(0).f)+Vector3.RIGHT*2.03
	var box := BoxShape3D.new()
	box.size = Vector3(0.57,0.73,0.68)
	var b := Breakable.make(m.court,"","wood",at,0.0,box,UP*0.365,[],{},false)
	b.has_chunk_model = false
	b.local_box = AABB(UP*0.365-box.size*0.5,box.size)
	if case_=="held":
		b.set_meta(&"ord_tk_held",true)
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK[ID],"burst",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"burst") and t.check(c.pets.size()==1,"one real lunging animal"):
		var notes: Dictionary = c.told
		var pet: Variant = c.pets.front()
		var kg := float(pet.mass_kg)
		var until_s := float(pet.until)
		match case_:
			"held":
				t.check(not c._open_fuel(pet,b,at+UP*0.35),"reserved timber cannot be selected")
				await Kit.steps(self,HZ/3)
				t.check(is_instance_valid(b) and not b.broken and not notes.has("ate") and pet.fuel==0,"the hound leaves the other caster's prop intact")
			"gone":
				b.away()
				await Kit.steps(self,18)
				t.check(not notes.has("ate") and kg==pet.mass_kg,"stale food cannot grow a real body")
			"wet":
				m.court.matter.contact_prop(b,at+UP*0.41,"water")
				await Kit.steps(self,18)
				t.check(not notes.has("ate") and not b.broken,"wet wood does not feed")
			"blade":
				var probe := SolidPieces.Piece.new()
				probe.school = "blades"
				var rid: RID = pet.get_rid()
				t.check(rid in m.court.solid._excluded(probe),"real blade sweep passes through the living ember")
				probe.school = "earth"
				t.check(rid not in m.court.solid._excluded(probe),"a stone can still collide")
				c.water(pet.global_position+pet.hull.position,0.43)
				t.check(c.pets.is_empty(),"water removes the actual hull")
			_:
				if t.check(await until(HZ,func():return notes.has("ate")),"nearby wood diverts the first bite"):
					t.check(pet.mass_kg>kg and pet.until>until_s and pet.amount<=Tuning.f("combo.fire_beasts.max_growth"),"real mass and lifetime increase under cap")
					t.check(not is_instance_valid(b) or b.broken,"one real prop consumed")
					await Kit.steps(self,3)
					t.eq(pet.fuel,1,"cannot consume a crate twice")
	await Kit.close(self,m)


func test_growth_is_paid_with_real_wood() -> void:
	await _meal("dry")


func test_destroyed_stock_cannot_feed_the_hound() -> void:
	await _meal("gone")


func test_wet_wood_is_safe() -> void:
	await _meal("wet")


func test_blades_pass_water_extinguishes_earth_collides() -> void:
	await _meal("blade")


func test_a_paid_hunter_cannot_consume_wood_under_telekinesis() -> void:
	await _meal("held")
