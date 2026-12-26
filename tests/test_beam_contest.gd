extends "res://tests/duel_a_kit.gd"
## Two live wands. Only the human player's calibrated mouse is scripted.
const Kit := preload("res://tests/duel_c_kit.gd")
const Contest := preload("res://scripts/duel/beam_contest.gd")
const Circle := preload("res://scripts/duel/beam_circle.gd")


func _practice(rival: String) -> DuelMatch:
	var m := Kit.start(self, {"mode":"bot","foe":"bot","bot_tier":2,"arena":"courtyard",
		"rival_lesson":rival,"beam_lesson":true,"round_s":45.0,"final_test_at_s":35.0})
	var ci: CasterInput = m.inputs[0]
	ci.frame_clock = true
	ci.cam.frame_clock = true
	ci.human = false
	t.check(await Kit.fight(self,m),"teacher and pupil bowed")
	return m


func _meet(m: DuelMatch) -> Contest:
	var duel := m.court.get_node("DuelSpells/BeamContest") as Contest
	var hand: CasterInput = m.inputs[0]
	var cs: Caster = m.casters[0]
	await draw(m.court,stroke("M","beam",0.23,0.0,12,{"speed":1.2,"beam_hold_s":0.53}))
	if not t.check(cs.charge!=null and cs.charge.form=="beam","draw a real Fire Ray"):
		return duel
	for i in 360:
		BotAim.turn(hand,m.wizard(1).tip(),Vector2.ZERO,360.0,1.0/120.0)
		if m.inputs[1].fire_held or cs.charge==null:
			break
		await frames(1)
	if not t.check(m.inputs[1].fire_held and cs.charge!=null,"teacher reads orb and attacks during fuse"):
		print("  Teacher ",duel.subject," actions ",m.bot.log if "log" in m.bot else m.casters[1].events.size())
		return duel
	hand.press(R)
	for i in 110:
		if duel.joins>0:
			break
		await frames(1)
	t.check(duel.joins==1 and duel.center.is_finite(),"rays actually meet")
	return duel


func test_fire_and_water_form_one_temporary_screen() -> void:
	var m := await _practice("lightning")
	var duel := await _meet(m)
	if duel.joins:
		var art := Contest.Art.new()
		m.court.add_child(art)
		art.paint(duel)
		t.check(art.pen.get_surface_count()==1 and art.point.is_equal_approx(duel.center),"joined facets follow both beams")
		art.queue_free()
		await frames(35)
		t.check(duel.result=="steam" and not duel.steam.is_empty(),"a single screen")
		t.check(duel.obscures(m.wizard(0).tip(),m.wizard(1).tip()),"screen blocks sight")
		t.check(not m.casters[0].beam_held() and not m.casters[1].beam_held(),"both stop")
		t.check(not m.inputs[0].beam_circle.is_valid(),"normal aim restored")
		if not duel.steam.is_empty():
			var cloud := VoxelShape.new()
			Contest.Mist.draw(cloud,duel.steam,0.3,"steam_lane","fire","water")
			t.check(cloud.count>0,"visible steam on the same corridor as the sight test")
			cloud.free()
		await frames(250)
		t.check(duel.steam.is_empty(),"clears naturally")
	m.inputs[0].unpress(R)
	await Kit.close(self,m)


func test_a_winding_hand_drives_the_knot_forward() -> void:
	var m := await _practice("arcane")
	var duel := await _meet(m)
	if duel.joins:
		var yaw: float = m.cams[0].yaw
		var mana: float = m.casters[0].pool.mana
		var p := Vector2.RIGHT*get_viewport().get_visible_rect().size.y*0.06
		for i in 130:
			if not duel.center.is_finite():
				break
			var q := p.rotated(TAU/41.0)
			m.inputs[0].look(q-p)
			p = q
			await frames(1)
		print("   contest ",duel.result," winner ",duel.winner," turns ",duel.turns," drift ",duel.drift," shove ",duel.shove)
		t.check(absf(angle_difference(yaw,m.cams[0].yaw))<0.01,"the camera does not follow loops")
		t.check(m.casters[0].pool.mana<mana,"real channel drains")
		t.check(duel.winner==0 and duel.shove>0.0 and duel.result=="push","loops win a real shove")
	m.inputs[0].unpress(R)
	await Kit.close(self,m)


func test_circle_ignores_jitter_and_runs_in_either_direction() -> void:
	for height in [540.0,900.0,1440.0]:
		for sign_ in [-1.0,1.0]:
			var wheel := Circle.new()
			var p := Vector2.RIGHT*float(height)*0.065
			var counted := 0
			for i in 36:
				var q := p.rotated(float(sign_)*TAU/36)
				if wheel.feed(q-p,i/90.0,height):
					counted += 1
				p = q
			t.eq(counted,1,"turn in either direction")
			wheel.reset()
			for i in 90:
				var d := p.rotated(float(i)*TAU/12.0)*0.03
				t.check(not wheel.feed(d,i/90.0,height),"resting hand")
			wheel.reset()
			for i in 90:
				t.check(not wheel.feed(p*(-1.0 if i%2==0 else 1.0),i/90.0,height),"straight zigzags")


func test_contact_geometry_requires_two_opposing_streams() -> void:
	var a := Vector3(0,1,5)
	var b := Vector3(0,1,-5)
	var f := Vector3.FORWARD
	var p := Contest.crossing(a,f,b,-f,0.45)
	t.check(p.is_equal_approx((a+b)*0.5),"head on meets in the middle")
	for miss: Vector3 in [Contest.crossing(a,f,b,f,0.45),Contest.crossing(a,-f,b,f,0.45),
			Contest.crossing(a,f,b+Vector3.RIGHT,-f,0.45),Contest.crossing(a,f,a,-f,0.45),
			Contest.crossing(a,f,Vector3.INF,-f,0.45)]:
		t.check(not miss.is_finite(),"outgoing, displaced or invalid hand")


func test_release_and_inserted_cover_end_the_real_lock() -> void:
	for rival: String in ["metal","life","shadow"]:
		var m := await _practice(rival)
		var duel := await _meet(m)
		if duel.joins:
			var before := duel.center
			var signals := []
			var spells := m.court.get_node("DuelSpells") as DuelSpells
			spells.contacted.connect(func(ev: CastEvent,_surface: String): signals.append(ev.slot))
			await frames(16)
			t.check(signals.is_empty(),"no beam can damage through the knot")
			var ci: CasterInput = m.inputs[0]
			if rival=="life":
				var block := StaticBody3D.new()
				var col := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(2.0,3.0,0.32)
				col.shape = box
				block.collision_layer = VoxelPart.LAYER_WORLD
				block.add_child(col)
				m.court.add_child(block)
				block.global_position = before.lerp(m.wizard(0).tip(),0.43)
				await frames(5)
				t.eq(duel.result,"cover","a real wall between wand and meeting breaks lock")
			else:
				ci.unpress(R)
				await frames(3)
				t.check(duel.result=="apart" and not m.casters[0].beam_held(),"the player can surrender immediately")
			t.check(not duel.center.is_finite() and duel.shove==0.0 and duel.steam.is_empty(),"no bonus on break")
			t.check(not ci.beam_circle.is_valid() and not m.inputs[1].beam_circle.is_valid(),"both hands freed")
			var yaw: float = ci.cam.yaw
			ci.look(turn_px(12.0))
			await frames(3)
			t.check(absf(angle_difference(yaw,ci.cam.yaw))>0.1,"normal aiming restored")
		m.inputs[0].unpress(R)
		await Kit.close(self,m)


func test_invitation_requires_a_real_stamp_and_stays_local() -> void:
	const Tower := preload("res://scripts/ordan/hub/tower_lesson.gd")
	var old: Variant = Save.get_value(Tower.RECORD,{})
	var door := HubSpot.new()
	door.set_meta("tower","elements")
	for earned in [false,true]:
		var id: String = Tower.WINGS.elements[0]
		var stamps := {}
		if earned:
			stamps[id] = true
		Save.set_value(Tower.RECORD,stamps)
		var panel := Tower.new()
		panel.setup(door,true)
		panel.key_press(KEY_R)
		t.check(panel.leaving==earned and panel.rival_options().get("beam_lesson",false)==earned,"R needs a stamp")
		panel.free()
	door.free()
	Save.set_value(Tower.RECORD,old)
	var m := Kit.start(self,{"mode":"bot","foe":"bot","arena":"courtyard","beam_lesson":true})
	t.check(not m.court.has_node("DuelSpells/BeamContest"),"ordinary matches keep the usual controller")
	await Kit.close(self,m)


func test_a_still_hand_loses_one_push_and_can_try_again() -> void:
	var m := await _practice("arcane")
	var duel := await _meet(m)
	if duel.joins:
		var card := Contest.Art.new()
		card.duel = m
		card.contest = duel
		t.eq(card._instruction(true),Loc.t("Circle the right stick. Release to break away."),"stick hint")
		t.eq(card._instruction(false),Loc.t("Keep holding and circle the mouse. Let go to break away."),"mouse hint")
		card.free()
		for i in 340:
			if not duel.center.is_finite():
				break
			await frames(1)
		t.check(duel.result=="push" and duel.winner==1 and duel.shove>0.0,
			"an idle pupil loses before the lesson ends, got %s with %s turns at %s" % [duel.result,duel.strokes,duel.age])
		t.check(duel.joins==1 and not m.decided and not m.inputs[0].beam_circle.is_valid(),"one shove, free to retry")
	m.inputs[0].unpress(R)
	await Kit.close(self,m)


func test_an_ordinary_bolt_has_no_invitation_to_hold_a_ray() -> void:
	var m := await _practice("lightning")
	var card := Contest.Art.new()
	card.contest = m.court.get_node("DuelSpells/BeamContest")
	card.duel = m
	t.check(card._instruction(false).contains(Loc.t("Fire meets Water. Let the steam hide you.")),"teach steam on this door")
	await charge_bolt(m.court)
	t.eq(card._instruction(false),Loc.t("Draw a Ray instead. Finish up and right, then hold still."),"a Bolt is not a Ray")
	t.check(m.ray_lesson() and m.replay==null,"this practice has no replay")
	card.free()
	await Kit.close(self,m)
