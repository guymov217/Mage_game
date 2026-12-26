extends "res://tests/duel_a_kit.gd"
## The stroke, flick and second click travel through the local controller.
## Only the lane setup and the loose stone, airborne Bolt and roof are fixtures.
const Kit := preload("res://tests/duel_c_kit.gd")
const Guide := preload("res://tests/test_school_picker.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Trial := preload("res://scripts/duel/school_bolt.gd")
const Front := preload("res://scripts/duel/school_pressure.gd")
const Art := preload("res://scripts/duel/school_pressure_art.gd")
const UP := Vector3.UP


func _room() -> DuelMatch:
	var m := Kit.start(self, {"mode":"bot", "party":true, "school_lab":true, "probe":true,
		"clear_lane":true, "round_s":120.0, "final_test_at_s":110.0, "school_symbols":["spiral","anchor"]})
	m.court.caster.human = false
	m.court.caster.frame_clock = true
	m.court.magister.frame_clock = true
	var start := (m.court.spawns[0] as Marker3D).global_position
	var end := (m.court.spawns[1] as Marker3D).global_position
	m.wizard(1).f.teleport(start.lerp(end,0.5))
	t.check(await Kit.fight(self,m), "local two-seat school lab")
	await Kit.steps(self,48)
	return m


func _aim(c: Courtyard, at: Vector3) -> void:
	var cam := c.magister
	for i in 7:
		var delta := at - cam.global_position
		cam.yaw = atan2(delta.x,delta.z)
		cam.pitch = atan2(delta.y,Vector2(delta.x,delta.z).length())
		cam.place(0.0)


func _release(m: DuelMatch, down: bool, point: Vector3) -> Front:
	var c := m.court
	var ids := ["anchor","spiral"] if down else ["spiral","anchor"]
	var pen := Guide.GuidePen.new(12)
	pen.direction = Picker.flick(ids[-1])
	var ink := pen.draw({"symbols":ids,"ending":"bolt","size":0.23,"speed":1.2,"noise":0.0,
		"comma_s":0.55,"events":true,"hz":120,"screen":get_viewport().get_visible_rect().size})
	_aim(c,point)
	await draw(c,ink,c.caster.wand_hand())
	if not t.check(c.caster.charged(),"charged " + str(ids)):
		return null
	var ev := c.casting.charge.ev as CastEvent
	if not t.check(Front.matches(ev) and Trial.Wire.paid(m,ev) and ev.spec.subject == GlyphBank.school_of(ids[0]) \
			and absf(ev.spec.mana_cost - (ev.mana_before - ev.mana_after)) < 0.001,"exact ordered paid Bolt"):
		return null
	t.check(Grammar.matrix_entry(ev.spec.subject,ev.spec.payload).name == ("Downburst" if down else "Topple"),"catalogue name")
	await frames(12)
	_aim(c,point)
	await tap(c,c.caster.wand_hand())
	var lab: Trial = c.get_node("PartyMagic").lab
	if not t.check(lab.pressure != null and not ev.auto_fired and ev.fired_at > ev.charged_at \
			and ev.get_meta(&"pressure_cast",-1) == lab.serial and ev.lock_point.distance_to(point) < 0.55,
			"actual click on chosen point " + str(ev.lock_point) + " vs " + str(point)):
		return null
	var serial := lab.serial
	lab.launch(ev)
	t.check(lab.serial == serial and lab.pressure.last.cast == serial, "same event cannot buy a second front")
	return lab.pressure


func _block(c: Courtyard, point: Vector3, roof: bool) -> void:
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var stone := BoxShape3D.new()
	stone.size = Vector3(3.5,0.12,3.5) if roof else Vector3(3.5,3.5,0.14)
	collider.shape = stone
	wall.add_child(collider)
	wall.collision_layer = VoxelPart.LAYER_WORLD
	c.add_child(wall)
	wall.global_position = point


func _case(m: DuelMatch, mode: String) -> void:
	var c := m.court
	var foe := m.wizard(1).f
	var ci: CasterInput = m.inputs[1]
	var pane := DuelWard.of(m.wizard(1))
	var down := mode in ["slam","leave","roof"]
	var point := foe.torso.global_position
	if down:
		point = point.slide(UP) + Vector3.RIGHT * 1.02
	var hits := []
	c.hits.landed.connect(func(ev,f,_part,_res): hits.append([ev,f]))
	var wind := await _release(m,down,point)
	if wind == null:
		return
	var r := wind.last
	var before := foe.torso.global_position
	var stone: SolidPieces.Piece
	var shot: SolidPieces.Piece
	var cloud := {}
	var far := {}
	var tip := m.wizard(0).tip()
	if down:
		t.check(wind.stage == "warning" and (before - wind.origin).slide(UP).length() < Front.RADIUS_M,
			"warning starts on the floor with the defender inside")
		if mode == "leave":
			m.cams[1].yaw = 0.0
			ci.move_axis = Vector2.RIGHT
		await Kit.steps(self,49)
		t.check(hits.is_empty() and r.claims == 0 and wind.stage == "warning", "no early pressure")
		if mode == "roof":
			_block(c,wind.origin + UP * 2.57,true)
		if mode == "slam":
			c.matter.surface._cloud(c.matter,9871,wind.origin)
			cloud = c.matter.clouds[-1]
			c.matter.surface._cloud(c.matter,9872,tip)
			far = c.matter.clouds[-1]
			await Kit.steps(self,15)
			# A real swept Bolt already crossing the marker as it fires.
			shot = SpellPhysics.bolt({"cast":6011,"school":"water","caster":foe,
				"from":wind.origin + UP * 2.1 + Vector3.FORWARD * 0.74,
				"to":wind.origin + UP * 2.1 + Vector3.BACK, "size":0,"charge":1.0,"speed":10.0,"J":4.0})
			await Kit.steps(self,13)
			t.check(shot != null and shot.vel.y < -9.0 and shot.vel.length() <= 10.01 and shot.caster == foe \
				and shot.cast == 6011 and r.bolts == 1, "downdraft redirects one live Bolt without stealing or accelerating it")
			t.check(cloud.density == 0.0 and far.density > 0.0, "only nearby steam clears")
	elif mode == "ward":
		var toward := tip - before
		m.cams[1].yaw = atan2(toward.x,toward.z)
		ci.press(1-ci.wand_hand())
	elif mode == "cover":
		_block(c,tip.lerp(before,0.5),false)
	elif mode == "immune":
		t.check(RuneTrap.claim_control(foe,0.25), "previous control owns the slot")
	else:
		stone = c.solid.spawn({"mat":"stone_pebble","pos":before + Vector3.RIGHT * 0.65 - UP * 0.98,
			"vel":Vector3.ZERO, "size_m":0.075,"mass_kg":0.1})
		stone.state = SolidPieces.LOOSE
		stone.hits = 1
	var peak := 0.0
	var fell := foe.state == "down"
	var moving := false
	for i in 161:
		await Kit.steps(self,1)
		moving = moving or (float(r.spent) > 0.0 and float(r.spent) < float(r.budget) * 0.80)
		fell = fell or foe.state == "down"
		peak = maxf(peak,(foe.torso.global_position - before).dot(wind.heading))
	ci.move_axis = Vector2.ZERO
	print("   pressure ",mode," ",r.result," time ",r.contact_s," dv ",r.spent,"/",r.budget,
		" forward ",peak," down ",fell," hits ",hits.size()," debris ",r.debris," bolts ",r.bolts)
	t.check(wind.stage.is_empty() and wind.motion.is_empty() and not wind.is_physics_processing(), "field retired")
	t.check(wind.lab.contact.pending.is_empty() and wind.lab.contact.last.is_empty(), "no ordinary extra reply")
	if mode in ["ward","leave","roof","cover"]:
		t.check(hits.is_empty() and r.claims == 0 and not wind.lab.ready_at.has(1), "real escape " + mode)
		if mode == "ward":
			t.check(r.result == "ward" and pane.strikes.size() == 1 and pane.hp < 100.0, "one shield fee")
			ci.unpress(1-ci.wand_hand())
		elif mode == "leave":
			t.eq(r.result,"outside","ordinary footwork cleared the warning")
		else:
			t.eq(r.result,"cover","fresh cover blocks the pressure")
		return
	if not t.check(hits == [[r.event,foe]] and r.hits == 1,"one physical contact, no second strike"):
		return
	var ev := r.event as HitEvent
	t.check(not ev.can_sever and ev.caster_id == 0 and ev.momentum() <= float(r.momentum) + 0.001 \
		and not Knockback.own_push.has(ev.get_instance_id()), "one non-severing blow within budget, push claim retired")
	if mode == "immune":
		t.check(r.claims == 0 and r.spent == 0.0, "no extra control or cooldown through immunity")
		return
	t.check(r.claims == 1 and r.spent > 0.0 and r.spent <= r.budget + 0.001, "one capped control")
	if down:
		t.check(r.result == "slam" and r.contact_s >= Front.WARNING_S - 0.001 and ev.velocity.normalized().y < -0.99 \
			and fell, "actual knockdown after full warning")
	else:
		t.check(r.result == "topple" and moving and peak > 0.14 and ev.velocity.dot(wind.heading) > 0.0, "fall accelerates over time")
		t.check(r.debris == 1 and stone.hits >= 1 and stone.bounces == 0, "spent rubble slides without a fresh hit")


func test_topple_real_cone_ward_cover_and_immunity() -> void:
	for mode: String in ["topple","ward","cover","immune"]:
		var m := await _room()
		await _case(m,mode)
		await Kit.close(self,m)


func test_downburst_real_delay_escape_shelter_and_passing_bolt() -> void:
	for mode: String in ["slam","leave","roof"]:
		var m := await _room()
		await _case(m,mode)
		await Kit.close(self,m)


func test_pressure_directions_and_hints() -> void:
	var old := Loc.code()
	var english := []
	Loc.apply("en")
	for pair in [["spiral","anchor"],["anchor","spiral"]]:
		english.append(Picker.bolt_hint(pair))
	for lang: Array in Loc.LANGS:
		Loc.apply(lang[0])
		var lines := [Picker.bolt_hint(["spiral","anchor"]),Picker.bolt_hint(["anchor","spiral"])]
		t.check(lines[0] != lines[1] and not lines.has(""), "distinct directions " + str(lang[0]))
		for i in 2:
			var w := HubFonts.face(true).get_string_size(Loc.t("Bolt") + "   ·   " + lines[i],HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
			t.check(w <= 888 and (lang[0] == "en" or lines[i] != english[i]), "translated and fits " + str(lang[0]))
	Loc.apply(old)
	var fx := Art.new()
	add_child(fx)
	for down in [false,true]:
		var limits := PackedFloat32Array()
		limits.resize(Art.N)
		limits.fill(Front.RADIUS_M if down else Front.REACH_M)
		for s in [0.2,0.55,0.72]:
			fx.paint(down,s,-UP if down else Vector3.FORWARD,limits,Front.FLARE,Front.REACH_M,20.0,
				Front.WARNING_S,Front.HEIGHT_M,Front.FADE_S)
			t.eq(fx.pen.get_surface_count(),1,"visible field with one mesh")
	fx.queue_free()
