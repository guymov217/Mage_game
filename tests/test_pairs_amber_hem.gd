extends "res://tests/time_scale_kit.gd"
const ID := "amber_hem"
const ORDER := "time+size"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await time_scale_bot(ORDER)
	await friendly_lens(ID, ORDER)


func test_motion_while_the_rod_fires() -> void:
	await moving_lens(ID,ORDER)


func test_one_shared_claim_with_independent_foot_and_hand_positions() -> void:
	for back in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m,5.43,5.0)
		var f := m.wizard(1).f
		var aim := f.torso.global_position
		var c := await small_cast(m,ID,aim) if back else await cast_pair(m,BOOK[ID],"bolt",aim)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("time_slow")),"the size lease and local clock overlap"):
				t.check(c.changes.size()==1 and c.used.size()==1 and c.hour._inside.size()==1,"a single control")
				t.eq(float(notes.snap)<1.0,back,"size direction")
				var shins := RuneTrap.shins_of(f)
				t.eq(shins.size(),2,"two real shins receive the clock")
				var supported := false
				var before_slow := 1.0
				var slow := false
				for boot: VoxelPart in shins:
					var here := boot.global_position
					var raw := f.torso.global_position.lerp(here,float(notes.snap))
					var physical := Vector3(raw.x, f.ground_level+(here.y-f.ground_level)*float(notes.snap), raw.z)
					if not back and not f.in_air() and physical.y >= f.ground_level and c.sees(here,physical) and c.hour.rate(physical)<1.0:
						supported = true
						t.check(is_equal_approx(c.hour.limb_speed(f,here), c.hour.rate(physical)), "grounded growth has the local rate")
					before_slow = minf(before_slow, float(c.hour.rates.get(boot.get_instance_id(),1.0)))
					print("AMBER FOOT ",boot.part_name," scale=",notes.snap," actual=",here," projected=",raw,
						" stance=",f.ground_level," air=",f.in_air()," growth=",physical,
						" rate=",c.hour.limb_speed(f,here)," walking=",c.hour.speed(f))
					if c.hour.limb_speed(f,boot.global_position)<1.0:
						slow = true
				t.check(slow and c.hour.speed(f)<1.0,"the real shins read inside time")
				if not back:
					t.check(supported,"at least one grown shin actually reaches the fixed clock above the floor")
				t.check(is_equal_approx(before_slow,c.hour.speed(f)),"movement reads the slower grounded leg")
				var reach := f.torso.global_position+Vector3.BACK*0.79
				t.eq(c.hour.limb_speed(f,reach)<1.0,back,"the same reach clears only the grown body's edge")
				t.eq(c.hour.limb_speed(f,f.torso.global_position+Vector3.BACK*2.1),1.0,"a distant point stays free at either scale")
				pairs_of(m).touch("chaos","bolt",notes.amber)
				t.eq(c.hour.speed(f),1.0,"the real movement limiter releases before size ends")
				t.check(notes.has("popped") and not f.has_meta(&"hour_grip") and f.has_meta(&"measure_owner"),"Chaos frees the limbs independently of size")
				pairs_of(m).touch("size","bolt",f.torso.global_position)
				t.check(notes.has("restored") and not f.has_meta(&"measure_owner"),"opposing Size restores bulk")
		await Kit.close(self,m)


func test_wall_clock_releases_a_real_scaled_crossing() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.2,5.0)
	var c := await cast_pair(m,BOOK[ID],"wall",Vector3(0.0,0.0,5.0))
	if windy_paid(c,ID,"wall"):
		if t.check(await until(HZ,func():return not c.shells.is_empty()),"a real wall opened"):
			var q: Dictionary = c.shells[0]
			var a: Vector3 = q.a+Vector3.LEFT*1.27
			var p := m.court.solid.spawn({"mat":"stone_pebble","school":"earth","form":"bolt","cls":"stone",
				"pos":a,"vel":Vector3.RIGHT*8.0,"g":0.0,"mass_kg":0.62,"size_m":0.098})
			var radius := p.radius
			if t.check(await until(HZ/3,func():return p.has_meta(&"ord_hour_growth")),"a travelling pebble touched amber"):
				t.check(p.radius>radius and p.draw_s>1.0,"render and collision dimensions agree")
				await Kit.steps(self,HZ/12)
				t.check(p.pos.distance_to(a)<1.02,"real sweep has slowed")
				t.check(await until(HZ,func():return not p.has_meta(&"ord_hour_growth")),"the pebble left the clock")
				t.check(is_equal_approx(radius,p.radius) and is_equal_approx(p.draw_s,1.0),"its real scale returns at the rim")
	await Kit.close(self,m)
