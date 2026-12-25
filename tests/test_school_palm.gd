extends Node
## The same real mouse trajectory that proves X+C does not arm Trawl
## must now make a fixed press. The defender uses ordinary input too.
const Kit := preload("res://tests/duel_c_kit.gd")
const Lane := preload("res://tests/test_school_trawl.gd")
const Lab := preload("res://scripts/duel/school_bolt.gd")
const Palm := preload("res://scripts/duel/school_palm.gd")
const Art := preload("res://scripts/duel/school_palm_art.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const U := Vector3.UP
var t


func _ceiling(c: Courtyard,at: Vector3) -> void:
	var roof := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var beam := BoxShape3D.new()
	beam.size = Vector3(3.2,0.1,3.2)
	collider.shape = beam
	roof.add_child(collider)
	roof.collision_layer = VoxelPart.LAYER_WORLD
	c.add_child(roof)
	roof.global_position = at + U*2.40


func _attempt(pilot: Lane,m: DuelMatch,mode: String) -> void:
	var c := m.court
	var lab: Lab = c.get_node("PartyMagic").lab
	var victim := m.wizard(1)
	var ci: CasterInput = m.inputs[1]
	var original := ci.wand_hand()
	var fore: VoxelPart = victim.f.arm[CastBody.side_of(original)].fore
	var hits := []
	var contacts := []
	c.hits.landed.connect(func(_ev,f,_part,_res): hits.append(f.slot))
	c.solid.contacted.connect(func(p: SolidPieces.Piece,h: Dictionary):
		if p.has_meta(&"school_trial") and h.first:
			contacts.append({"p":p,"at":h.at,"normal":h.normal,"body":h.body}))
	var ev := await pilot._shoot(m,"reverse")
	if ev == null:
		return
	t.check(Palm.matches(ev) and ev.has_meta(&"palm_cast") and lab.trawl==null,"X followed by C paid once")
	for i in 96:
		if not contacts.is_empty():
			break
		await Kit.steps(self,1)
	if not t.check(contacts.size()==1 and contacts[0].p == lab.last_body and not contacts[0].body \
			and contacts[0].normal.y>0.90 and lab.last_body.cast==ev.get_meta(&"palm_cast",-1),
			"one real gravity body contacts paving"):
		return
	var palm := lab.palm
	if not t.check(palm != null and palm.active and palm.stage=="warning" and palm.at.distance_to(contacts[0].at)<0.22,
			"the anchored palm warns at the contact"):
		return
	var saved := palm.last
	var at := palm.at
	var origin := fore.global_position
	var caster_hand: CasterInput = m.inputs[0]
	var shoulder := victim.f.torso.global_position
	var away := (shoulder-at).slide(U).normalized()
	var before_mana := ci.caster.pool.mana
	# Steering the attacker's camera does not move this marker.
	pilot._aim(c,at+away.cross(U)*3.0)
	match mode:
		"roof":
			_ceiling(c,at)
		"leave":
			ci.move_axis=Vector2(away.dot(ci.cam.flat_right()),away.dot(ci.cam.flat_forward()))
		"early":
			t.check(ci.swap_hand(),"begin a real J swap before impact")
		"ward":
			ci.press(1-original)
		"draw":
			ci.press(original)
			ci.look(Vector2(39.0,-16.0))
			t.check(ci.drawing,"a live stroke is exposed")
	await Kit.steps(self,64)
	t.check(saved.claims==0 and not ci.held_from("draw") and palm.at==at,"no pull, lock or following during warning")
	if mode=="draw":
		t.check(ci.drawing,"stroke survives until the warning is over")
	await Kit.steps(self,12)
	print("   PALM ",mode," ",saved," arm ",origin," now ",fore.global_position," state ",victim.f.state)
	if mode in ["roof","leave","early"]:
		var expected: String = {"roof":"roof","leave":"evaded","early":"switched"}[mode]
		t.check(saved.result==expected and not palm.active and not lab.ready_at.has(1) and saved.claims==0 \
			and not ci.held_from("draw"),"counter costs no control " + mode)
		if mode=="leave":
			t.check((fore.global_position-at).slide(U).length()>Palm.REACH,"ordinary steps take the arm clear")
		ci.move_axis=Vector2.ZERO
	else:
		if not t.check(palm.stage=="pressed" and saved.claims==1 and saved.arm==fore.get_instance_id() \
				and saved.delay >= Palm.WARNING-0.00001 and saved.delay <= Palm.WARNING+0.011,
				"only the original forearm is pressed after a full warning"):
			return
		var kick: Vector3 = saved.impulse
		t.check(kick.y<0.0 and kick.slide(U).is_zero_approx() and kick.length()<=saved.budget+0.0001,
			"one purely downward bounded impulse")
		t.check(ci.held_from("draw") and not ci.held_from("turn") and not ci.held_from("step") \
			and not ci.can_begin(original) and not caster_hand.held_from("draw") and not RuneTrap.claim_control(victim.f,0.12),
			"a single draw lock with shared immunity and free caster")
		if mode=="draw":
			t.check(not ci.drawing and ci.cancel_reason=="held" and ci.caster.pool.mana >= before_mana-0.0001,
				"interrupted stroke is not billed")
			ci.unpress(original)
		elif mode=="ward":
			t.check(ci.ward_held(),"a frontal Ward cannot stop an overhead press after the marker lands")
			ci.unpress(1-original)
		elif mode=="swap":
			t.check(ci.swap_hand(),"J remains available while the press holds")
		await Kit.steps(self,42)
		if mode=="swap":
			t.check(saved.result=="switched" and ci.wand_hand()==1-original and ci.can_begin(1-original) \
				and not ci.held_from("draw"),"J frees the other hand before expiry")
		else:
			print("   bent ",mode," ",origin.y-fore.global_position.y," kneel ",victim.f.kneeling)
			t.check(ci.held_from("draw") and victim.f.kneeling and fore.global_position.y < origin.y-0.025,
				"the original wand arm physically sinks as the knees bend")
	await Kit.steps(self,185)
	t.check(not palm.active and not palm.is_physics_processing() and ci.can_begin(ci.wand_hand()) \
		and not victim.f.kneeling and victim.f.state=="stand" and victim.aim_point==null \
		and not RuneTrap.has_status(victim.f,"silenced"),"drawing, pose and footing return without manual reset")
	t.check(hits.is_empty() and contacts.size()==1 and not lab.ready_at.has(0) and lab.contact.last.is_empty(),
		"no new projectile, delayed body hit, mixed follow-up or self-control")


func _exercise(modes: Array) -> void:
	var pilot := Lane.new()
	add_child(pilot)
	pilot.t=t
	for mode: String in modes:
		var m := await pilot._room()
		await _attempt(pilot,m,mode)
		await Kit.close(pilot,m)
	pilot.free()


func test_paid_palm_interrupts_one_arm_and_allows_a_hand_swap() -> void:
	await _exercise(["draw","swap","ward"])


func test_marker_can_be_left_covered_or_answered_before_impact() -> void:
	await _exercise(["leave","roof","early"])


func test_fixed_trace_falling_hand_and_translated_advice() -> void:
	var old := Loc.code()
	for lang: Array in Loc.LANGS:
		Loc.apply(lang[0])
		var text := Picker.bolt_hint(["anchor","C"])
		t.check(text.contains("J") and text != Picker.bolt_hint(["C","anchor"]),"hand swap clue " + str(lang[0]))
		var width := HubFonts.face(true).get_string_size(Loc.t("Bolt")+"   ·   "+text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
		t.check(width <= 888,"fits active advice " + str(lang[0]))
	Loc.apply(old)
	for reduced: bool in [false,true]:
		var art := Art.new()
		add_child(art)
		art.setup(Vector3.FORWARD,Palm.REACH,Palm.HEIGHT,reduced)
		art.pose(Vector3.ZERO,Vector3.ZERO,"warning",0.1)
		var span := art.pen.get_aabb()
		t.check(span.size.y>=2.3 and span.size.x<=Palm.REACH*2.01,"hand and its real extent")
		art.pose(Vector3.ZERO,Vector3.ZERO,"warning",0.95)
		t.check(is_equal_approx(span.size.y,art.pen.get_aabb().size.y) if reduced else art.pen.get_aabb().size.y<1.60,
			"descends in normal mode, keeps a still warning in reduced motion")
		art.pose(Vector3.ZERO,U*0.83,"pressed",0.4)
		t.check(art.pen.get_surface_count()==1 and art.pen.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()<2500 \
			and art.pen.get_aabb().size.y<1.36,"low palm print on one budgeted surface")
		art.free()
