extends "res://tests/dark_floor_kit.gd"
const ID := "stargrains"
const ORDER := "beasts+gravity"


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
	await moving_aperture(ID,ORDER)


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


func _outgoing(m: DuelMatch,f: Fighter,school: String) -> SolidPieces.Piece:
	var way := Vector3.FORWARD
	return m.court.solid.spawn({"caster":f,"pos":f.torso.global_position+way*0.63+UP*0.16,
		"vel":way*12.7,"g":0.0,"form":"bolt","school":school,"mass_kg":0.22})


func test_paid_orbit_bends_the_host_only_and_respects_form() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.28,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("orbit")),"a paid bite starts a single orbit"):
			var pet: CharacterBody3D = c.birds[0]
			var outgoing := _outgoing(m,f,"fire")
			var home := _outgoing(m,f,"metal")
			var other := _outgoing(m,m.wizard(0).f,"fire")
			var beam := _outgoing(m,f,"air")
			beam.form = "beam"
			var initial := outgoing.vel
			c._bend(pet,f.torso.global_position+UP*0.133,1.0/HZ)
			var theta := outgoing.vel.angle_to(initial)
			t.check(theta>0.0001 and home.vel.angle_to(initial)>theta*1.8,"iron bends harder on the same step")
			t.check(other.vel.is_equal_approx(initial) and beam.vel.is_equal_approx(initial),"wrong sender and wrong form keep their velocity")
			t.check(is_equal_approx(outgoing.vel.length(),initial.length()) and outgoing.caster==f and home.caster==f,"no speed or ownership theft")
	await Kit.close(self,m)


func test_raised_orbit_turns_incoming_bolts_but_never_absorbs_them() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.81,5.0)
	var me := m.wizard(0).f
	var enemy := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"raise",foot_of(me))
	if windy_paid(c,ID,"raise") and t.check(c.birds.size()==1,"one defensive constellation"):
		var pet: CharacterBody3D = c.birds[0]
		var p := _outgoing(m,enemy,"earth")
		var a := me.torso.global_position+UP*0.16
		p.pos = a+Vector3.BACK*1.44
		var initial := p.vel
		for _i in 32:
			c._bend(pet,a,1.0/HZ)
		var turn := initial.angle_to(p.vel)
		t.check(turn>0.001 and turn<=float(c.cfg.max_rad)*0.4,"the defensive turn has the lower cap")
		t.check(p.in_flight() and not p.ward_hit and p.caster==enemy,"the missile is still an enemy threat")
	await Kit.close(self,m)


func test_all_four_counters_remove_the_owner_token() -> void:
	for school: String in ["levitation","psychic","telekinesis","arcane"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.2,5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ*2,func():return notes.has("orbit")),"star grains on a real foe"):
				var pet: CharacterBody3D = c.birds[0]
				pairs_of(m).touch(school,"bolt",pet.global_position)
				t.check(c.birds.is_empty() and not f.has_meta(&"ord_stargrains") and not pet.has_meta(&"raised_by"),"the counter returns the summon place")
		await Kit.close(self,m)


func test_real_spent_chip_is_pulled_once_and_never_rearmed() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.33,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("orbit")),"the orbit belongs to the struck body"):
			var p := m.court.solid.spawn({"cls":"bone","mat":"bone_chunk","school":"necromancy","mass_kg":0.57,"size_m":0.156,"pos":foot_of(f)+Vector3.BACK*1.37+UP*0.12})
			p.hits = 1
			p.state = SolidPieces.REST
			p.rest_t = -10.0
			var a := p.pos
			t.check(await until(HZ,func():return notes.get("lifting",-1)==p.id),"the orbit selected this real chip")
			t.check(await until(HZ,func():return p.has_meta(&"ord_grain_spent")),"the chip is released after its approach")
			t.check(a.distance_to(p.pos)>0.28 and p.state!=SolidPieces.FLY and p.hits>=1 and not p.has_meta(&"ord_star_grit"),"no second ballistic payment")
	await Kit.close(self,m)


func test_stargrains_orbit_a_wounded_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var before: int = a.visual.cell_count()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("orbit")==a.get_instance_id()),"the real moving animal carries the orbit")
		t.check(a.last_spell_id==c.trial_id and a.visual.cell_count()<before,"there was a paid wound before the pull")
	await shut(d)

func test_two_raised_orbits_share_one_defensive_turn_limit() -> void:
	var m := await lab_match(BOOK[ID])
	# Keep the whole orbit clear of the column row and the outer wall.
	await lane(m,6.18,5.95)
	var me := m.wizard(0).f
	var target := m.wizard(1).f.torso.global_position
	var first := await cast_pair(m,BOOK[ID],"raise",target)
	if not windy_paid(first,ID,"raise") or not t.check(first.birds.size()==1,"one deployed guard before the second drawing"):
		await Kit.close(self,m)
		return
	# Pressing during fire grace would turn the camera instead of drawing.
	var ci := m.court.caster
	if not t.check(await until(HZ,func():return ci.can_begin(ci.wand_hand())),"the second stroke can begin"):
		await Kit.close(self,m)
		return
	# Both shields start on the same side. Fire through an open arc
	# while the first hull is on the opposite side of the caster.
	var orbit: WeakRef = weakref(first.birds[0])
	var prior: Dictionary = first.told
	m.casters[0].pool.mana = Tuning.f("mana.max")
	await draw_until(m.court,m.casters[0],BOOK[ID],"raise",func(start: int) -> Stroke: return pair_stroke(m,BOOK[ID],"raise",0.23,start))
	var clear_arc := await until(2*HZ, func():
		var knot := orbit.get_ref() as CharacterBody3D
		return not is_instance_valid(knot) or not ci.charged() or knot.global_position.x < me.torso.global_position.x-0.41)
	if not t.check(clear_arc and ci.charged() and orbit.get_ref()!=null, "the first guard clears the new launch: "+str(prior.keys())):
		await Kit.close(self,m)
		return
	aim_at(m,target)
	await tap(m.court,ci.wand_hand())
	await Kit.steps(self,1)
	var second: Node = pairs_of(m).last
	print("GUARD_SLOTS first=",prior.keys()," second=",second.told.keys() if is_instance_valid(second) else [])
	if windy_paid(second,ID,"raise") and t.check(is_instance_valid(first) and first!=second and first.ev!=second.ev
			and first.birds.size()==1 and second.birds.size()==1,"two real orbit slots"):
		var p := _outgoing(m,m.wizard(1).f,"earth")
		var a := me.torso.global_position+UP*0.16
		p.pos = a+Vector3.BACK*1.44
		var initial := p.vel
		for _i in 32:
			first._bend(first.birds[0],a,1.0/HZ)
		var once := p.vel
		for _i in 32:
			second._bend(second.birds[0],a,1.0/HZ)
		t.check(once.angle_to(initial)>0.001 and p.vel.is_equal_approx(once),"two persistent summons cannot double the shield")
		t.check(p.in_flight() and p.caster==m.wizard(1).f,"it remains a real enemy projectile")
	await Kit.close(self,m)
