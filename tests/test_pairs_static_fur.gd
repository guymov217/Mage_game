extends "res://tests/dark_floor_kit.gd"
const ID := "static_fur"
const ORDER := "lightning+beasts"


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


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get('primary',-1)==who and notes.get("pressure",-1)==who),"contact on a live toad")
	await shut(d)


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
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","do not spend the Bolt on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","hidden step")
		foe.airborne = true
		t.eq(offer.call(),"","no rune under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func _open_run(f: Fighter,body: CharacterBody3D,metres: float) -> void:
	# Run along the open lane. Crossing the column line hides the
	# target and correctly makes the fresh animal lose the trail.
	var shift := Vector3.RIGHT*metres
	var foot := foot_of(f)+shift
	t.check(body.clear_line(body.global_position+UP*0.34,foot+UP*0.34),"open floor between the hatch and the moved runner")
	f.teleport(foot,true)
	for pose: Variant in f.feet.values():
		if pose!=null:
			for key: String in ["anchor","from","land"]:
				pose[key] += shift


func test_the_actual_stride_pays_one_second_burn() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.81,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("summon")),"arc lands and reserves one body"):
			t.check(hits.size()==1 and hits[0].h.kind=="burn" and notes.born==1,"direct burn before pursuit")
			var pet: CharacterBody3D = c.pets[0]
			t.eq(pet.get_meta(&"raised_by",-1),m.wizard(0).f.get_instance_id(),"the paid caster owns the animal")
			_open_run(f,pet,4.26)
			if t.check(await until(HZ*3,func():return notes.has("released")),"hunter catches the actual runner"):
				var k := clampf(float(notes.distance)*Tuning.f("combo.lt_beasts.charge_per_m")/Tuning.f("combo.lt_beasts.max"),0.0,1.0)
				t.check(k>0.31 and is_equal_approx(float(notes.released),k),"measured travel becomes charge")
				t.check(hits.size()==2 and hits[1].h.kind=="burn" and hits[1].h.charge_e>0.38 and hits[1].part==notes.bite,"a single charged bite on a real part")
				await Kit.steps(self,HZ/2)
				t.eq(hits.size(),2,"spent animal cannot bite twice")
	await Kit.close(self,m)


func test_early_close_bite_does_not_start_charged() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.43,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("released")),"the stationary fighter takes a nip"):
			t.check(notes.released<0.23 and not notes.has("charged"),"the distance from the wand earns no charge")
	await Kit.close(self,m)


func test_stepping_into_real_water_dumps_static() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.42,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("summon")),"live animal"):
			var body = c.pets[0]
			_open_run(f,body,4.41)
			# A single puddle is capped at flat_m. Cover the final strides
			# so the animal cannot recharge on dry floor before its bite.
			var radius := float(pairs_of(m).water_floor.cfg.flat_m)
			var closing := func() -> bool:
				return is_instance_valid(body) and body.path>0.73 and not body.target(float(c.cfg.bite_m)+radius,false).is_empty()
			if t.check(await until(HZ*2,closing),"several dry steps before the final approach"):
				var charge := float(body.route.store)
				var start: Vector3 = body.global_position
				var wet: Dictionary = pairs_of(m).water_floor.lay(start.move_toward(foot_of(f),radius*0.5),radius,3.0)
				t.check(charge>0.09 and not wet.is_empty() and pairs_of(m).soaked(start),"charged runner inside an actual pool")
				if t.check(await until(HZ*2,func():return notes.has("released")),"nip still happens"):
					print("STATIC_POOL radius=",wet.get("r",0.0)," before=",charge," drained=",notes.get("drained",0.0)," bite=",notes.released)
					t.check(is_equal_approx(float(notes.get("drained",0.0)),charge) and notes.bite.fighter==f,"the stored charge was lost before biting this runner")
					t.check(notes.get("drained",0.0)>0.09 and notes.released<0.052 and not notes.has("limp"),"a real pool dumps the charge but leaves the bite")
	await Kit.close(self,m)


func test_psychic_removes_only_the_runner_after_the_arc() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.2,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("summon")),"one cap ticket"):
			var pet: Node3D = c.pets[0]
			pairs_of(m).touch("psychic","blunt",pet.global_position+Vector3.UP*0.244)
			await Kit.steps(self,HZ)
			t.check(not is_instance_valid(pet) and notes.has("scared") and hits.size()==1 and not notes.has("bite"),"no bite after dismissal")
	await Kit.close(self,m)

func test_each_pacing_leg_starts_at_its_own_hatch() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.72,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"wall",foot_of(m.wizard(0).f).lerp(foot_of(f),0.56))
	if windy_paid(c,ID,"wall"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("born")),"delayed paid wall unfolds a real animal"):
			var body: CharacterBody3D = c.pets[0]
			var route: Dictionary = body.route
			if t.check(route.has("born"),"a travelling clock exists on this hatch"):
				t.check(float(route.born)>=float(c.cfg.arm_s) and is_equal_approx(float(route.exit)-float(route.born),float(c.cfg.pace_s)),"the warning is separate from the moving interval")
				var point: Vector3 = c._goal(body,{},1.0/HZ)
				var dt := float(c.age)-float(route.born)
				var goal: Vector3 = route.center+body.direction*(1.28+sin(dt*4.82)*1.21)
				t.check(point.is_equal_approx(goal),"the sweep follows the age of this runner")
	await Kit.close(self,m)
