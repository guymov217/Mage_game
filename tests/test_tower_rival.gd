extends Node
## This suite covers the invitation and exit. The opponent's teaching
## and the player's paid reply are checked in the duel and ink suites.
const Tower := preload("res://scripts/ordan/hub/tower_lesson.gd")
const Ink := preload("res://scripts/ordan/book/ink_scrolls.gd")
const Pen := preload("res://tests/test_tower_lesson.gd")
var t


func test_a_real_stamp_in_the_same_wing_unlocks_one_local_invitation() -> void:
	if not t.check(Save._scratch,"scratch academy"):
		return
	var old: Variant = Save.get_value(Tower.RECORD,{})
	var pairs := {"elements":"lightning", "forces":"metal", "mind":"shadow",
		"lifedeath":"life", "meta":"arcane"}
	var x := InputEventJoypadButton.new()
	x.button_index = JOY_BUTTON_X
	x.pressed = true
	for wing: String in pairs:
		var door := HubSpot.new()
		door.set_meta("tower",wing)
		var id: String = Tower.WINGS[wing][0]
		var stamps := {}
		stamps["sound" if wing!="elements" else "gravity"] = true
		stamps[id] = "true"
		Save.set_value(Tower.RECORD,stamps.duplicate())
		var locked := Tower.new()
		locked.setup(door,true)
		locked.handle_input(x)
		t.check(locked.rival_options().is_empty() and not locked.leaving,wing+" needs its own valid stamp")
		locked.free()

		stamps[id] = true
		Save.set_value(Tower.RECORD,stamps.duplicate())
		var demo := Tower.new()
		demo.setup(door,false)
		demo.key_press(KEY_T)
		t.check(demo.rival_options().is_empty() and not demo.leaving,"no invitation in the demo")
		demo.free()

		var panel := Tower.new()
		panel.setup(door,true)
		var events := []
		panel.finished.connect(func(action: String, _target: int): events.append(action))
		t.check(not panel.passed and panel.lab_options().is_empty(),"F2 still follows the current exercise")
		panel.drawing = true
		panel.handle_input(x)
		t.check(events.is_empty() and panel.rival_options().is_empty(),"no invitation mid-stroke")
		panel.drawing = false
		var opts := panel.rival_options()
		if t.check(not opts.is_empty(),"repeatable invitation at "+wing):
			t.check(opts.rival_lesson is String and opts.rival_lesson==pairs[wing] and
				opts.tower_return=="tower_"+wing and opts.arena=="courtyard","school and return point")
			t.check(opts.mode=="bot" and opts.foe=="bot" and opts.bot_tier==2 and
				not opts.school_lab and not opts.party and not opts.full_replay and
				opts.rounds_to_win==1 and opts.max_rounds==1,"one ordinary bot round")
		panel.handle_input(x)
		panel.handle_input(x)
		t.eq(events,["tower_rival"],"X requests the duel once")
		panel.free()
		door.free()
	Save.set_value(Tower.RECORD,old)


func _arrived(session: AcademySession, where: String) -> bool:
	for i in 7*Engine.physics_ticks_per_second:
		if not session._busy and session.state==where:
			return true
		await get_tree().physics_frame
	return false


func test_solve_invite_forfeit_and_keep_both_the_door_and_the_next_clue() -> void:
	if not t.check(Save._scratch,"scratch academy"):
		return
	var old: Variant = Save.get_value(Tower.RECORD,{})
	var settings: Variant = Save.get_value("settings",{})
	var place: Variant = Save.get_value("hub_place","court")
	var study: Variant = Save.get_value(Ink.STUDY,{})
	Save.set_value(Tower.RECORD,{})
	Save.set_value(Ink.STUDY,{})
	Save.set_value("settings",{"arrive":"court","camera_motion":"off"})
	var hand := Pen.new()
	add_child(hand)
	var session := AcademySession.start(self,true)
	await get_tree().process_frame
	var door: HubSpot
	for spot: HubSpot in session.scene.spots:
		if spot.get_meta("tower","")=="elements":
			door = spot
			break
	if t.check(door!=null,"tower of the elements"):
		session.focus = door
		hand._key(KEY_E)
		hand._key(KEY_T)
		var panel := session.overlay as Tower
		if t.check(panel!=null and not session._busy,"T cannot skip the first clue"):
			hand._draw_glyph("alchemy",MOUSE_BUTTON_LEFT)
			var lab := panel.lab_options()
			t.check(panel.passed and lab.get("school_lab",false) and not lab.has("rival_lesson"),
				"the paid laboratory remains a separate F2 destination")
			hand._key(KEY_T)
			if t.check(await _arrived(session,"duel"),"T opened the practice bout"):
				var duel := session.scene as DuelMatch
				t.check(duel.opts.get("rival_lesson","")=="lightning" and not duel.networked and
					not duel.opts.school_lab and duel.rounds_to_win()==1 and duel.max_rounds()==1,
					"local lightning tutor has a single round")
				duel.forfeit(0)
				if t.check(await _arrived(session,"hub"),"automatic return after a match ends"):
					await get_tree().physics_frame
					var back := (session.scene as AcademyHub).pick_spot()
					if t.check(back!=null and back.get_meta("tower","")=="elements","same door in reach"):
						session.focus = back
						hand._key(KEY_E)
						var again := session.overlay as Tower
						t.check(again!=null and again.question=="sound" and not again.passed and
							not again.rival_options().is_empty(),"retry or solve the next clue")
						hand._key(KEY_ESCAPE)
	t.check(Tower.record()=={"alchemy":true} and not Ink.copied("lightning"),
		"the invitation itself awards no rival ink")
	session.queue_free()
	hand.queue_free()
	await get_tree().process_frame
	Save.set_value(Tower.RECORD,old)
	Save.set_value(Ink.STUDY,study)
	Save.set_value("settings",settings)
	Save.set_value("hub_place",place)


func test_r_from_a_stamped_door_can_leave_a_ray_without_a_loss_or_ink() -> void:
	if not t.check(Save._scratch, "scratch academy"):
		return
	var before := {"hub_place": Save.get_value("hub_place", "court")}
	for key in [Tower.RECORD, Ink.SAVE, Ink.STUDY, Ink.RETURNS, "settings"]:
		before[key] = Save.get_value(key, {})
	for key in [Ink.SAVE, Ink.STUDY, Ink.RETURNS]:
		Save.set_value(key, {})
	Save.set_value(Tower.RECORD, {"alchemy":true})
	Save.set_value("settings", {"arrive":"court","camera_motion":"off"})
	var hand := Pen.new()
	add_child(hand)
	var session := AcademySession.start(self, true)
	await get_tree().process_frame
	for spot: HubSpot in session.scene.spots:
		if spot.get_meta("tower", "") == "elements":
			session.focus = spot
			break
	hand._key(KEY_E)
	t.check(session.overlay is Tower, "the stamped tower door opens")
	hand._key(KEY_R)
	if t.check(await _arrived(session, "duel"), "R opens the Ray lesson"):
		var duel := session.scene as DuelMatch
		var outcomes := []
		duel.match_ended.connect(func(winner: int, _score: Array): outcomes.append(winner))
		duel.round_ended.connect(func(info: Dictionary): outcomes.append(info))
		t.check(duel.ray_lesson() and not duel.networked and duel.court.has_node("DuelSpells/BeamContest"),
			"the teacher is running the real local Ray exercise")
		if duel.phase != "fight":
			t.check(await preload("res://tests/duel_c_kit.gd").fight(self, duel), "start the lesson")
		var held: CasterInput = duel.inputs[0]
		held.press(held.wand_hand())
		t.check(held.drawing, "pause during a live stroke")
		hand._key(KEY_ESCAPE)
		var leave: Button
		if t.check(session.ui.paused and not held.drawing and not duel.decided, "pause releases the pen"):
			for button: Button in session.ui.pause.find_children("*", "Button", true, false):
				var id: String = button.get_meta("id", "")
				t.check(id != "forfeit", "the exercise has no forfeit action")
				if id == "leave_ray":
					leave = button
		if t.check(leave != null and leave.text == Loc.t("Leave"), "localized Leave button"):
			leave.grab_focus()
			hand._key(KEY_E)
			if t.check(await _arrived(session, "hub"), "Leave returns directly to the academy"):
				await get_tree().physics_frame
				var hub := session.scene as AcademyHub
				var back := hub.pick_spot()
				t.check(back != null and back.get_meta("tower", "") == "elements", "same door in reach")
				t.check(not is_instance_valid(held) and not is_instance_valid(DuelMatch.current)
					and session.input._caster() == hub.caster and not hub.caster.drawing
					and session.input.can_process() and not get_tree().paused and not session.ui.paused,
					"only the hub controller remains active")
		t.check(outcomes.is_empty(), "no loss or match result for leaving practice")
	t.check(Tower.record() == {"alchemy":true} and Ink.record().is_empty()
		and Save.get_value(Ink.STUDY, {}) == {} and Save.get_value(Ink.RETURNS, {}) == {},
		"practice preserves the stamp without granting ink or a return")
	if session.ui.paused:
		session.close_pause()
	session.queue_free()
	hand.queue_free()
	await get_tree().process_frame
	for key in before:
		Save.set_value(key, before[key])
