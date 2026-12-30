extends "res://tests/dark_floor_kit.gd"
const ID := "falling_star"
const ORDER := "gravity+light"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await _live_clasp(ID,true)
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
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"bolt","a frontal Ward leaves the sky open")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.ward = true
		t.eq(offer.call(),"beam","guarded stationary target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","guarded footfall")
		foe.ward = false
		t.eq(offer.call(),"rune","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"burst","same close choice through Ward")
	await Kit.close(self,m)


func test_real_body_contact_in_a_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("pressure",-1)==who),"physical contact on a live toad")
	await shut(d)


func test_falling_star_respects_the_fixed_floor_roof_and_lift() -> void:
	await gravity_warning(ID,ORDER)


func test_the_same_body_burns_but_only_downward_gaze_is_dazzled() -> void:
	for low: bool in [true,false]:
		var m := await duel()
		await lane(m,6.1,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"paid sky marker"):
			var notes: Dictionary = c.told
			var cam: MagisterCam = m.inputs[1].cam
			var q: Dictionary = c.marks[0]
			var to: Vector3 = q.at+UP*0.123-f.head.global_position
			cam.yaw = atan2(to.x,to.z)
			cam.pitch = -1.21 if low else 0.8
			t.check(await until(HZ,func():return not hits.is_empty()),"the star made a real landing")
			t.check(hits.size()==1 and hits[0].h.heat>0.0 and hits[0].h.velocity.y<0.0,"one downward scorch")
			t.check(notes.has("flash")==low and notes.has("averted")!=low,"only an eye aimed at the spot receives the flash")
			t.eq(pairs_of(m).blinded(f),low,"actual visual status, not just a coloured burst")
			t.check(not pairs_of(m).blinded(m.wizard(0).f),"never blind the caster")
		await Kit.close(self,m)


func test_shadow_stops_the_glaring_light_without_removing_the_falling_mass() -> void:
	var m := await duel()
	await lane(m,5.94,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"paid marker"):
		var q: Dictionary = c.marks[0]
		var notes: Dictionary = c.told
		m.inputs[1].cam.pitch = -1.21
		c.felt("shadow",q.at+UP*0.43,0.7,1.0,q.at)
		t.check(notes.has("dim") and q.dim,"dimmed the star")
		t.check(await until(HZ,func():return not hits.is_empty()),"gravity still lands")
		t.check(hits.size()==1 and not notes.has("flash") and not pairs_of(m).blinded(f),"shadow ate only the light")
	await Kit.close(self,m)


func test_warning_illuminates_a_real_smoke_bank_before_contact() -> void:
	# Draw both paid spells before opening the bank. Smoke is already
	# drifting by the time a single caster finishes a second drawing.
	var m := await duel({"pairs_both_seats":true})
	await lane(m,5.94,5.93)
	var left: CasterInput = m.inputs[0]
	var right: CasterInput = m.inputs[1]
	var origin := m.wizard(0).f
	var rival := m.wizard(1).f
	m.casters[1].symbols = BOOK[ID].duplicate()
	m.casters[1].forms_allowed = Pairs.forms_of(BOOK[ID]).duplicate()
	var wall := pair_stroke(m,BOOK.rolling_smoke,"wall",0.23,0,0)
	var shot := pair_stroke(m,BOOK[ID],"bolt",0.23,0,1)
	await draw_wall_grid([left,right],[wall,shot])
	if not t.check(left.charged() and right.charged(),"both paid hands are waiting to aim"):
		await Kit.close(self,m)
		return
	var midpoint := (foot_of(origin)+foot_of(rival))*0.5
	aim_at(m,midpoint,0)
	left.press(left.wand_hand())
	await frames(2)
	left.unpress(left.wand_hand())
	await Kit.steps(self,2)
	var smoke: Node = pairs_of(m).last
	if not windy_paid(smoke,"rolling_smoke","wall"):
		await Kit.close(self,m)
		return
	var mists: Dictionary = smoke.told
	var fog: Dictionary = {}
	var nearest := INF
	# Only an original Wall bank can qualify. No extra release is injected.
	for tick in HZ:
		if not is_instance_valid(smoke) or smoke.retired:
			break
		for bank: Dictionary in smoke.banks:
			var at: Vector3 = bank.at
			var gap := at.distance_to(midpoint)
			if gap<nearest and not bank.lit and smoke._inside(bank,at+UP*0.1) and smoke.obscures(rival.torso.global_position,at+UP*0.1):
				nearest = gap
				fog = bank
		if not fog.is_empty():
			break
		await Kit.steps(self,1)
	if not t.check(not fog.is_empty() and is_instance_valid(smoke) and smoke.source==origin and mists.has("rolling") and right.charged(),"a real wall bank obscures the footprint before the star"):
		await Kit.close(self,m)
		return
	var serial_: int = smoke._index
	var count: int = smoke.banks.size()
	var at_cast: Vector3 = fog.at
	t.check(count>0 and fog.phase>0 and fog.phase<=serial_ and not fog.gone and not fog.lit and smoke._inside(fog,at_cast+UP*0.1),"the chosen smoke patch already occupies the aim point")
	aim_at(m,at_cast,1)
	right.press(right.wand_hand())
	await frames(2)
	right.unpress(right.wand_hand())
	await Kit.steps(self,2)
	var c: Node = pairs_of(m).last
	if windy_paid(c,ID,"bolt") and t.check(c.source==rival and c.marks.size()==1 and is_instance_valid(smoke) and c!=smoke,"star cast above an existing bank"):
		var q: Dictionary = c.marks[0]
		var notes: Dictionary = c.told
		var point: Vector3 = q.at
		print("STAR_RECEIPT bank=",at_cast," at=",point," phase=",fog.phase," marks=",notes.keys())
		t.check(smoke._index==serial_ and (point-at_cast).slide(UP).length()<minf(float(fog.half),smoke.radius(fog)),"the star targets the original bank with no substitute")
		await Kit.steps(self,HZ/6)
		t.check(fog.lit and fog.gone and mists.has("lit") and notes.has("shine"),"the luminous footprint cuts a hole in the bank")
		t.check(not notes.has("landed"),"the reveal precedes the landing")
	await Kit.close(self,m)


func test_shadow_on_the_wrong_side_of_stone_never_dims_the_marker() -> void:
	var m := await duel()
	await lane(m,5.94,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"real sky marker"):
		var q: Dictionary = c.marks[0]
		var notes: Dictionary = c.told
		var box := BoxShape3D.new()
		box.size = Vector3(0.58,1.01,0.11)
		Breakable.make(m.court,"ac_low_wall","stone",q.at+Vector3.BACK*0.64,0.0,box,UP*0.51,[],{},false)
		await Kit.steps(self,3)
		var shade: Vector3 = q.at+UP*0.38+Vector3.BACK*0.97
		if t.check(not c.sees(shade,q.at+UP*0.12),"actual stone separates the shadow and marker"):
			c.felt("shadow",shade,1.21,1.0,shade)
			t.check(not notes.has("dim") and not q.get("dim",false),"no darkening through cover")
			t.check(await until(HZ,func():return not hits.is_empty()),"the clear downward path remains usable")
			t.check(notes.has("shine") and hits.size()==1,"one bright impact")
	await Kit.close(self,m)
