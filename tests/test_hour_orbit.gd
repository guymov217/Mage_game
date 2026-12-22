extends "res://tests/duel_a_kit.gd"
## The player casts with real samples. Incoming projectiles have known
## impulse, direction and owner and traverse SolidPieces' ordinary sweep.
const Kit := preload("res://tests/duel_c_kit.gd")
const Orbit := preload("res://scripts/duel/school_orbit.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Lab := preload("res://scripts/ordan/book/spell_lab.gd")
const HZ := 120


func _ink() -> Stroke:
	return stroke("hourglass","orbit",0.23,0.0,12,{"speed":1.2})


func _room() -> DuelMatch:
	var m := Kit.start(self,{"mode":"bot","party":true,"school_lab":true,"probe":true,"clear_lane":true,
		"round_s":120.0,"final_test_at_s":110.0,"school_symbols":["hourglass"]})
	t.check(await Kit.fight(self,m),"school lab with Time")
	m.inputs[0].human = false
	m.inputs[0].frame_clock = true
	m.cams[0].frame_clock = true
	await Kit.steps(self,45)
	return m


func _release(m: DuelMatch) -> Orbit:
	var cs := m.court.casting
	var o := m.court.get_node("SchoolOrbit") as Orbit
	var path := _ink()
	await draw(m.court,path,m.court.caster.wand_hand())
	await Kit.steps(self,70)
	var ev := cs.last_event
	if not t.check(ev != null and ev.spec != null and ev.result != null, "one actual release"):
		return null
	print("   hour read ",ev.result.ending," ",ev.spec.subject," ",ev.spec.form," quality ",ev.spec.quality,
		" polarity ",ev.spec.polarity," price ",ev.mana_before - ev.mana_after," slots ",o.left())
	if not t.check(ev.spec.subject == "time" and ev.spec.form == "orbit" and cs.charge == null \
			and o.ring != null and o.left() == 3 and o.school == "time","paid hourglass and flat loop, no aim click"):
		return null
	var ex := Grammar.extras(ev.spec)
	t.check(ex.orbit.control and is_equal_approx(ex.cost_parts.control,Tuning.f("combo.tier_cost_control")) \
		and is_equal_approx(ev.mana_before - ev.mana_after,ev.spec.mana_cost) and ev.spec.mana_cost > 0.0,
		"control tier charged once at release")
	t.check(o.body_J > 0.0 and cs.pool.orbit_regen == Tuning.f("orbit.regen_mult") and o.ring._crest.size() > 40,
		"positive body share, regen tax and distinct amber clock faces")
	var copies := []
	t.check(o.launch(ev,copies) == null and copies.is_empty() and o.left() == 3,"no second ring from a paid event")
	return o


func _incoming(m: DuelMatch, o: Orbit, school: String, scale: float, id: int) -> SolidPieces.Piece:
	# Graze the tube rather than hit the caster. The actual incoming
	# body must still be in flight at the end of the time window.
	var start := o.centre() + Vector3.RIGHT * (float(o.data.ring_radius_m) + 0.15) + Vector3.BACK * 1.50
	return SpellPhysics.bolt({"school":school,"cast":id,"caster":m.wizard(1).f,"from":start,
		"to":start + Vector3.FORWARD,"size":0,"charge":1.0,"J":o.body_J * scale,"speed":4.0})


func _cross(m: DuelMatch, o: Orbit, school: String, scale: float, id: int, through := false) -> SolidPieces.Piece:
	var p := _incoming(m,o,school,scale,id)
	if through:
		p.set_meta(&"space_crossed",true)
	var n := o.left()
	for i in HZ:
		if p.has_meta(&"orbit_intercept") or not p.in_flight():
			break
		await Kit.steps(self,1)
	if not t.check(p.has_meta(&"orbit_intercept") and p.state == SolidPieces.FLY and p.contacts == 0 \
			and o.left() == n - 1, "real crossing spends exactly one tick " + school):
		return null
	return p


func test_chaos_and_heavy_shots_pass_and_the_last_clock_still_expires() -> void:
	var m := await _room()
	var o := await _release(m)
	if o != null:
		var chaos := await _cross(m,o,"chaos",1.0,77001)
		if chaos != null:
			t.check(o.melted == 1 and o.intercepts == 0 and is_equal_approx(chaos.vel.length(),4.0)
				and is_equal_approx(chaos.mass_kg * 4.0,o.body_J),"Chaos breaks the tick with no loss")
			await Kit.steps(self,45)
			t.eq(o.left(),2,"the far side cannot take a second tick")
			chaos.state = SolidPieces.GONE
		for k: float in [2.5,0.5]:
			var p := await _cross(m,o,"water",k,77002 if k > 1.0 else 77003)
			if p == null:
				break
			var expected: float = o.body_J * (k - 1.0 if k > 1.0 else k)
			t.check(is_equal_approx(p.vel.length(),1.20) and is_equal_approx(p.mass_kg * 4.0,expected),
				"30 percent travel, stronger missile loses just the share")
			var pos := p.pos
			var ticks := roundi(HZ / maxf(k,1.0))
			await Kit.steps(self,ticks - 3)
			t.check(p.in_flight() and is_equal_approx(p.vel.length(),1.20)
				and pos.distance_to(p.pos) > 0.25 and o.hours.flights.size() == 1,"true slow until just before deadline")
			await Kit.steps(self,6)
			print("   hour missile ",k," ticks ",ticks," vel ",p.vel," state ",p.state," momentum ",p.mass_kg*p.vel.length())
			t.check(o.hours.flights.is_empty() and not o.hours.is_physics_processing() and p.contacts == 0 \
				and p.vel.is_equal_approx(Vector3.FORWARD * 4.0) and is_equal_approx(p.mass_kg * p.vel.length(),expected)
				and p.caster == m.wizard(1).f,"live original recovers only its surviving momentum")
			p.state = SolidPieces.GONE
		t.check(o.left() == 0 and o.intercepts == 2 and o not in m.court.solid.blade_walls and m.court.casting.pool.orbit_regen == 1.0,
			"no invisible orbit after three crossings")
	await Kit.close(self,m)


func test_portal_history_only_interrupts_an_existing_delay() -> void:
	var m := await _room()
	var o := await _release(m)
	if o != null:
		# Gate crossings are one-way. A prior crossing cannot be
		# mistaken for another gate entering this flight mid-delay.
		var before := await _cross(m,o,"water",0.5,77401,true)
		if before != null:
			await Kit.steps(self, HZ-3)
			t.check(o.hours.flights.size()==1 and is_equal_approx(before.vel.length(),1.2),
				"a shot arriving from a gate still spends a full second slowed")
			await Kit.steps(self, 6)
			t.check(before.in_flight() and before.vel.is_equal_approx(Vector3.FORWARD * 4.0)
				and o.hours.flights.is_empty(),"its free velocity resumes at expiry")
			before.state = SolidPieces.GONE
		var during := await _cross(m,o,"water",0.5,77402)
		if during != null:
			during.set_meta(&"space_crossed",true)
			await Kit.steps(self,3)
			t.check(o.hours.flights.is_empty() and is_equal_approx(during.vel.length(),1.2),
				"a new gate owns even a parallel exit with unchanged speed")
			during.state = SolidPieces.GONE
	await Kit.close(self,m)


func test_no_acceleration_of_a_redirected_or_spent_shot() -> void:
	var m := await _room()
	var o := await _release(m)
	if o != null:
		var p := await _cross(m,o,"water",0.5,77201)
		if p != null:
			p.vel = Vector3.UP * 0.70
			await Kit.steps(self,3)
			t.check(p.vel.is_equal_approx(Vector3.UP * 0.70) and o.hours.flights.is_empty(),"no boost after a new direction")
			p.state = SolidPieces.GONE
		var ended := await _cross(m,o,"earth",0.6,77202)
		if ended != null:
			ended.state = SolidPieces.GONE
			await Kit.steps(self,4)
			t.check(ended.state == SolidPieces.GONE and o.hours.flights.is_empty(),"a spent body never returns")
		var read := m.court.casting.last_event.result
		m._final_test()
		await Kit.steps(self,3)
		t.check(o.left() == 0 and not o.allowed(read),"final exam extinguishes and gates the ring")
	await Kit.close(self,m)


func test_real_clock_strike_is_one_slow_or_a_normal_ward_contact() -> void:
	for mode in ["slow","ward","immune"]:
		var m := await _room()
		var o := await _release(m)
		if o != null:
			var w := m.wizard(1)
			var f := w.f
			var pane := DuelWard.of(w)
			var ci: CasterInput = m.inputs[1]
			var hits := []
			m.court.hits.landed.connect(func(ev,v,_part,_res):
				if v == f:
					hits.append(ev))
			if mode == "ward":
				ci.press(1-ci.wand_hand())
			if mode == "immune":
				t.check(RuneTrap.claim_control(f,0.24),"another control owns this window")
			await Kit.steps(self,5)
			var target := o.centre() - pane.facing() * (float(o.data.ring_radius_m) + 0.42)
			f.teleport(target)
			await Kit.steps(self,30)
			var p := o.last_shard
			print("   hour strike ",mode," slots ",o.left()," hits ",hits.size()," slow ",f.slow_timer," factor ",f.slow_factor)
			if t.check(p != null and p.school == "time" and o.left() == 2 and o.strikes == 1,"one physical amber tick"):
				if mode == "ward":
					t.check(p.ward_hit and pane.strikes.size() == 1 and hits.is_empty(),"facing Ward stops a strike")
					ci.unpress(1-ci.wand_hand())
				else:
					print("   hour contact ",p.outcome," contacts ",p.contacts," body hits ",p.hits,
						" events ",hits.map(func(ev): return [ev.school,ev.spell_name,ev.part,ev.momentum()]))
					t.check(p.state == SolidPieces.GONE and p.hits == 1 and hits.size() == 1
						and hits[0].school == "time" and not hits[0].can_sever,"one actual body blow")
				if mode == "slow":
					t.check(f.slow_timer > 0.68 and f.slow_timer <= 1.0 and is_equal_approx(f.slow_factor,0.7)
						and o.time_locks == 1 and not RuneTrap.claim_control(f,0.1),"one paid slow at 70 percent with immunity")
					await Kit.steps(self,HZ)
					t.check(f.slow_timer <= 0.0 and o.time_locks == 1,"normal movement resumes despite later slots")
				else:
					t.check(f.slow_timer <= 0.0 and o.time_locks == 0,"no slowdown through " + mode)
		await Kit.close(self,m)


func test_only_the_local_school_lab_offers_the_paid_clock() -> void:
	var m := await _room()
	var cs := m.court.casting
	var read := cs.recognizer.recognize(_ink(),cs.read_opts())
	t.check(cs.form_allowed("orbit",read),"available to the reader")
	m.opts.ranked = true
	t.check(not cs.form_allowed("orbit",read),"no ranked room")
	m.opts.ranked = false
	m.networked = true
	t.check(not cs.form_allowed("orbit",read),"no network")
	m.networked = false
	await Kit.close(self,m)
	var practice := Lab.open(self,true) as Lab
	await Kit.steps(self,5)
	t.check(not practice.court.casting.form_allowed("orbit",read),"ordinary practice remains basic")
	practice.queue_free()
	await Kit.steps(self,4)
	var old := Loc.code()
	Loc.apply("en")
	var en := Picker.time_orbit_advice()
	for lang: Array in Loc.LANGS:
		Loc.apply(lang[0])
		var tip := Picker.time_orbit_advice()
		for i in 2:
			t.check(not tip[i].is_empty() and (tip[i] != en[i] or lang[0] == "en")
				and HubFonts.face(true).get_string_size(tip[i],HORIZONTAL_ALIGNMENT_LEFT,-1,14).x <= 888,
				"legible localized line " + str(lang[0]))
	Loc.apply(old)
