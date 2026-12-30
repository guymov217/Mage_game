extends "res://tests/root_floor_kit.gd"
const ID := "sky_mirror"
const ORDER := "levitation+psychic"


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
	await terrain_offer(ORDER,"wall")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func _armed(m: DuelMatch) -> Node:
	var ci: CasterInput = m.inputs[1]
	var f := m.wizard(1).f
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.23,first))
	if not t.check(m.casters[0].charge!=null,"the first bolt is paid and ready"):
		return null
	m.casters[1].symbols = ["M"]
	aim_at(m,m.wizard(0).f.torso.global_position,1)
	var s := stroke("M","bolt",0.23,0.0)
	ci.press(ci.wand_hand())
	var i := 1
	var fr := 0
	while true:
		fr += 1
		while i<s.size() and s.times[i]<=float(fr)/HZ:
			ci.look(s.points[i]-s.points[i-1])
			i += 1
		await frames(1)
		if float(fr)/HZ>=maxf(s.released_at,s.times[-1]) and i>=s.size():
			break
	ci.unpress(ci.wand_hand())
	await frames(1)
	if not t.check(ci.charged() and m.casters[0].charge!=null,"both charged separately through their own pens"):
		return null
	aim_at(m,f.torso.global_position)
	await tap(m.court,m.court.caster.wand_hand())
	await Kit.steps(self,1)
	return pairs_of(m).last


func _trial(case_: String) -> void:
	var m := await duel()
	await lane(m,3.85,5.0)
	var f := m.wizard(1).f
	var c := await _armed(m)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("horizon")),"the onlooker meets the moving orb"):
			if case_=="light":
				c.felt("light",f.head.global_position,0.25,1.0,c.ev.tip)
				t.check(notes.has("cleared") and not f.has_meta(&"ord_sky_mirror"),"Light clears the condition")
			var hand: Caster = m.casters[1]
			var axis := Vector3.LEFT
			if case_!="level":
				axis = (axis+Vector3.UP*0.54).normalized()
			var look: Vector3 = m.inputs[1].cam.look_dir()
			if t.check(hand.charge!=null,"a real return bolt remains charged"):
				var shot: CastEvent = hand.charge.ev
				t.check(hand.fire({"point":hand.wizard.tip()+axis*6.0}),"ordinary directional release")
				t.check(shot.aim_dir.dot(axis)>0.999 and look.dot(m.inputs[1].cam.look_dir())>0.999,"same initial aim and view")
				await Kit.steps(self,7)
				if case_=="up":
					if t.check(notes.has("after"),"the airborne shot bends toward level"):
						var a: Vector3 = notes.before
						var b: Vector3 = notes.after
						t.check(a.y>b.y and b.y>0.0 and is_equal_approx(a.length(),b.length()),"reduced pitch without a forced inversion")
				else:
					t.check(not notes.has("after"),"level and cleared shots keep their course")
	await Kit.close(self,m)


func test_upward_fire_loses_some_pitch_after_launch() -> void:
	await _trial("up")


func test_a_flat_shot_beats_the_mark() -> void:
	await _trial("level")


func test_light_removes_the_mark() -> void:
	await _trial("light")


func test_gravity_drops_the_eye_before_the_touch() -> void:
	var m := await duel()
	await lane(m,6.1,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		c.felt("gravity",c.gates[0].at,0.61,1.0,c.ev.tip)
		await Kit.steps(self,HZ*2)
		t.check(notes.has("dropped") and hits.is_empty() and not notes.has("horizon"),"no gaze from a falling eye")
	await Kit.close(self,m)


func test_backing_into_the_orb_still_has_a_body_but_no_mirror() -> void:
	var m := await duel()
	await lane(m,6.1,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		aim_at(m,f.torso.global_position+Vector3.RIGHT*7.3,1)
		await Kit.steps(self,HZ*2)
		t.check(hits.size()==1 and notes.has("averted") and not notes.has("horizon"),"averted viewer takes just a thump")
	await Kit.close(self,m)


func test_only_the_aggressor_gets_the_coat_answer() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_gravity_does_not_pass_through_a_wall_to_the_sky_mirror() -> void:
	var m := await duel()
	await lane(m,6.21,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.gates.size()==1,"real moving sphere"):
		var q: Dictionary = c.gates[0]
		var notes: Dictionary = c.told
		var shape := BoxShape3D.new()
		shape.size = Vector3(2.7,2.36,0.11)
		Breakable.make(m.court,"ac_column","stone",q.at+Vector3.FORWARD*0.48,0.0,shape,Vector3.ZERO,[],{},false,1.0)
		await Kit.steps(self,3)
		var behind: Vector3 = q.at+Vector3.FORWARD*0.89
		t.check(not c.sees(behind,q.at) and behind.distance_to(q.at)<float(q.r)+0.69,"the sphere is in range but hidden by the slab")
		c.felt("gravity",behind,0.69,1.0,c.ev.tip)
		t.check(q.mode!="fall" and q in c.gates and not notes.has("dropped"),"no loss through cover")
		c.felt("gravity",q.at,0.23,1.0,c.ev.tip)
		t.check(q.mode=="fall" and notes.get("dropped",-1)==q.id,"a visible counter brings that same sphere down")
	await Kit.close(self,m)
