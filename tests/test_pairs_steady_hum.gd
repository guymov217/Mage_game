extends "res://tests/root_floor_kit.gd"
const ID := "steady_hum"
const ORDER := "sound+life"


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


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func _same(m: DuelMatch) -> void:
	for body: Fighter in [m.wizard(1).f,m.wizard(0).f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)


func _fresh(f: Fighter) -> void:
	f.stagger = 0.47
	f.daze(0.69)


func _cover(case_: String) -> void:
	var m := await duel()
	await lane(m,6.47,5.0)
	_same(m)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if case_=="gust":
			if t.check(not c.fronts.is_empty(),"a paid front"):
				var a: Vector3 = c.fronts.front().at
				c.gust(a,0.57)
			await Kit.steps(self,HZ)
			t.check(notes.has("dispersed") and not f.has_meta(&"ord_steady_hum"),"air strips the front before contact")
		else:
			f.torso.bleed = 1.89
			f.stagger = 0.0
			f.daze_t = 0.0
			if case_=="existing":
				f.daze(1.31)
			if t.check(await until(HZ,func():return notes.has("steadied")),"the live ripple reached an ally"):
				t.check(hits.is_empty() and f.torso.bleed>0.0,"no allied injury or wound repair")
				t.check(c.steadies(f) and not c.steadies(m.wizard(0).f),"the reached body alone")
				if case_=="existing":
					var before := f.daze_t
					await Kit.steps(self,4)
					t.check(before>0.0 and f.daze_t>0.0 and f.daze_t<before,"the prior timer runs down normally")
					f.daze_t = 0.0
				_fresh(f)
				t.check(f.daze_t==0.0 and f.stagger==0.0,"two independent status starts blocked")
				if case_=="fire":
					c.flame(f.torso.global_position,0.53)
				elif case_=="expiry":
					await Kit.steps(self,ceili(Tuning.f("combo.steady_hum.s")*HZ)+3)
				elif case_=="team":
					f.set_meta(&"duel_side",1)
					t.check(not c.steadies(f),"same-tick allegiance is checked before absorption")
					await Kit.steps(self,2)
				else:
					c.retire()
				t.check(not f.has_meta(&"ord_steady_hum"),"no stale song")
				_fresh(f)
				t.check(f.daze_t>0.5 and f.stagger>0.3,"the same two status starts work after release")
	await Kit.close(self,m)


func test_new_stagger_after_a_fire_counter() -> void:
	await _cover("fire")


func test_finite_protection() -> void:
	await _cover("expiry")


func test_a_changed_team_loses_the_coat() -> void:
	await _cover("team")


func test_air_stops_the_front() -> void:
	await _cover("gust")


func test_prior_daze_continues_until_cancelled_or_spent() -> void:
	await _cover("existing")


func test_real_hit_still_lands_under_the_hum() -> void:
	var m := await lab_match(BOOK[ID],{"pairs_both_seats":true,"foe":"still"})
	await lane(m,5.55,5.0)
	var me := m.wizard(0).f
	var start: int = m.casters[0].events.size()
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position)
	var receipts: Array = m.casters[0].events.slice(start).filter(func(ev: CastEvent):return ev.mana_before>ev.mana_after or ev.blood_debt>0.0)
	if windy_paid(c,ID,"imbue") and t.check(receipts.size()==1 and receipts[0]==c.ev,"one paid release from this hand") and t.check(c.steadies(me),"the caster receives their own coat"):
		var hits := gravity_hits(m,me,"arcane+light")
		var incoming := await rival_casts(m,BOOK["afterspot"])
		if windy_paid(incoming,"afterspot","bolt"):
			if t.check(await until(HZ,func():return not hits.is_empty()),"an actual hostile contact still lands"):
				t.check(c.steadies(me) and hits.size()==1 and hits[0].h.momentum()>0.0,"the one wound still carries momentum")
				c.retire()
				_fresh(me)
				t.check(me.stagger>0.35 and me.daze_t>0.47,"end of cast admits fresh disruption immediately")
	await Kit.close(self,m)


func _counter_rush(action: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.23,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var ci: CasterInput = m.inputs[1]
	var hits := gravity_hits(m,f,ORDER)
	# Start the run during the charged shot. The first hit still pushes
	# against that run, then the separate beat may trim a real advance.
	var pen: CasterInput = m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke:return pair_stroke(m,BOOK[ID],"bolt",0.23,first))
	if not t.check(pen.charged(),"a live Bolt waiting for a running opponent"):
		await Kit.close(self,m)
		return
	aim_at(m,me.torso.global_position,1)
	ci.human = false
	ci.move_axis = Vector2.LEFT if action=="side" else Vector2(0,1)
	await Kit.steps(self,HZ/3)
	var velocity := f.torso.linear_velocity.slide(UP)
	print("BEAT_RELEASE ",action," v ",velocity," state ",f.state)
	t.check(velocity.length()>0.28 and not f.in_air(),"running on the ground at release")
	var mark := f.torso.global_position
	var lead_s: float = me.torso.global_position.distance_to(mark)/float(Tuning.value("lab.steady_hum").speed_mps)
	aim_at(m,mark+velocity*lead_s)
	await tap(m.court,pen.wand_hand())
	await Kit.steps(self,1)
	var c: Node = pairs_of(m).last
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var id := f.get_instance_id()
		if t.check(await until(HZ,func():return notes.get("warning")==id and hits.size()==1),"the attack landed before the chest warning"):
			t.check(not notes.has("steadied") and not c.steadies(f) and not notes.has("checked_rush"),"no ally coat and no instant brake")
			var beat: Dictionary = c.beats[id]
			var warn_s := float(Tuning.value("lab.steady_hum").warn_s)
			var span_s := float(Tuning.value("lab.steady_hum").return_s)
			var cap_s := Tuning.f("knockback.reel_max_s")
			t.check(float(beat.due)-c.age>=warn_s-2.0/HZ and float(beat.due)-c.age<=cap_s and is_equal_approx(float(beat.end)-float(beat.due),span_s),"one bounded warning and one ordinary response window")
			var before := f.torso.global_position
			var axis := (me.torso.global_position-before).slide(UP).normalized()
			aim_at(m,me.torso.global_position,1)
			ci.human = false
			if action=="air":
				pairs_of(m).touch("air","bolt",before)
				t.check(notes.get("dispersed_beat")==id,"wind at the chest dispersed the warning")
			var wish := -axis.cross(UP) if action=="side" else axis
			# Hold the same controller direction through recoil, then measure
			# the full second in which the opponent controls their feet.
			var forced := f.reel_t
			ci.move_axis = Vector2(wish.dot(ci.cam.flat_right()),wish.dot(ci.cam.flat_forward()))
			t.check(await until(ceili(HZ*cap_s)+2,func():return f.reel_t<=0.0),"bounded recoil released this opponent")
			t.check(not notes.has("checked_rush") and hits.size()==1,"forced movement cannot spend a rush check")
			before = f.torso.global_position
			print("BEAT_RECOVER ",action," forced ",forced," due ",beat.due," end ",beat.end)
			var top := 0.0
			for step: int in HZ:
				ci.move_axis = Vector2(wish.dot(ci.cam.flat_right()),wish.dot(ci.cam.flat_forward()))
				await Kit.steps(self,1)
				top = maxf(top,f.torso.linear_velocity.dot(wish))
			ci.move_axis = Vector2.ZERO
			print("BEAT_RUN ",action," top ",top," moved ",(f.torso.global_position-before).dot(wish)," ",notes.keys()," ",f.state)
			var travel := (f.torso.global_position-before).slide(UP)
			if action=="advance":
				if t.check(notes.has("listening") and notes.has("checked_rush"),"ordinary forward movement triggered the delayed check"):
					var q: Dictionary = notes.checked_rush
					var delta: Vector3 = q.dv
					t.check(q.id==id and float(q.inward)>=float(Tuning.value("lab.steady_hum").rush_mps) and q.axis.dot(axis)>0.9,"only movement toward the caster")
					t.check(delta.dot(q.axis)<0.0 and delta.slide(q.axis).length()<0.001 and absf(delta.y)<0.001,"pure opposing impulse")
					t.check(delta.length()<=float(Tuning.value("lab.steady_hum").brake_mps)+0.001 and delta.length()<float(q.inward),"can neither launch nor reverse a rush")
			elif action=="side":
				t.check(travel.slide(axis).length()>0.23 and notes.get("passed_beat")==id and not notes.has("checked_rush"),"a real sidestep keeps its momentum")
			else:
				t.check(travel.dot(axis)>0.24 and not notes.has("checked_rush"),"a dispersed warning cannot brake the same rush")
			t.check(hits.size()==1 and not f.has_meta(&"ord_steady_hum"),"one body contact and no hostile support")
	await Kit.close(self,m)


func test_attack_checks_one_rush_after_warning() -> void:
	await _counter_rush("advance")


func test_a_side_step_and_air_both_counter_the_beat() -> void:
	await _counter_rush("side")
	await _counter_rush("air")


func test_friendly_pressure_never_arms_a_hostile_beat() -> void:
	var m := await duel()
	await lane(m,6.23,5.0)
	_same(m)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.get("steadied")==f.get_instance_id()),"the same paid bolt steadies an ally"):
			t.check(c.steadies(f) and c.expected.is_empty() and c.beats.is_empty(),"no pending attack on a friend")
			aim_at(m,m.wizard(0).f.torso.global_position,1)
			m.inputs[1].human = false
			m.inputs[1].move_axis = Vector2(0,1)
			await Kit.steps(self,HZ)
			t.check(hits.is_empty() and not notes.has("warning") and not notes.has("pressure") and not notes.has("checked_rush"),"a running friend receives only support")
	await Kit.close(self,m)
