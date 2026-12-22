extends Node
## The same court, pen and records throughout. Focus is supplied at the
## door, then E, the complete mouse path, Enter and Escape go to HubInput.
const Tower := preload("res://scripts/ordan/hub/tower_lesson.gd")
const Scrolls := preload("res://scripts/ordan/book/ink_scrolls.gd")
var t


func _key(key: Key) -> void:
	for down: bool in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.pressed = down
		get_viewport().push_input(ev,true)


func _click(pen: MouseButton, down: bool, at: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = pen
	ev.pressed = down
	ev.position = at
	get_viewport().push_input(ev,true)


func _draw_glyph(id: String, pen: MouseButton) -> void:
	var path := Scrolls._unit(Scrolls.pattern(id))
	var origin := get_viewport().get_visible_rect().size * Vector2(0.58,0.41)
	_click(pen,true,origin+path[0]*155.0)
	for i in range(1,path.size()):
		var ev := InputEventMouseMotion.new()
		ev.position = origin + path[i]*155.0
		ev.relative = (path[i]-path[i-1])*155.0
		get_viewport().push_input(ev,true)
	_click(pen,false,origin+path[-1]*155.0)


func _unrelated() -> Array:
	var out := []
	for key in Scrolls.Course.BOOK+[Scrolls.SAVE,"study_seals_v1","academy_graduation_v1","ordan_bestiary"]:
		out.append(Save.get_value(key,null))
	return out.duplicate(true)


func test_five_doors_eleven_answers_and_no_story_or_scroll_credit() -> void:
	if not t.check(Save._scratch,"private save only"):
		return
	var old: Variant = Save.get_value(Tower.RECORD,{})
	var settings: Variant = Save.get_value("settings",{})
	var place: Variant = Save.get_value("hub_place","court")
	Save.set_value(Tower.RECORD,{"bad":true,"light":1,"sound":"true"})
	t.check(Tower.record().is_empty(),"malformed or foreign stamps are ignored")
	Save.set_value("settings",{"arrive":"court"})
	var before := _unrelated()
	var session := AcademySession.start(self,true)
	await get_tree().process_frame
	var h := session.scene as AcademyHub
	var visited := 0
	var wins := 0
	for spot: HubSpot in h.spots:
		if not spot.has_meta("tower"):
			continue
		visited += 1
		var swap := visited%2 == 0
		var pen := MOUSE_BUTTON_RIGHT if swap else MOUSE_BUTTON_LEFT
		Save.set_value("settings",{"swap_buttons":swap,"camera_motion":"off" if swap else "full"})
		t.check(spot.kind=="use" and spot.action.is_valid(),"working tower door")
		Tower.inscribe(spot)
		var mark := spot.get_node("Glyphs") as VoxelShape
		t.check(mark.count>0 and mark.count<=147,"bounded drawing on the door")
		session.focus = spot
		_key(KEY_E)
		var panel := session.overlay as Tower
		if not t.check(panel!=null,"opened the exercise in the hub"):
			break
		t.check(panel.pen==pen and (not swap or not panel.is_processing()),"saved input and motion")
		var first := panel.question
		var other := String(panel.schools[1] if first==panel.schools[0] else panel.schools[0])
		_key(KEY_ENTER)
		_draw_glyph(other,pen)
		t.check(panel.retry and panel.attempt==other and not panel.passed and Tower.record().size()==wins,
			"wrong glyph gives feedback without credit or skipping a clue")
		_draw_glyph(first,pen)
		wins += 1
		t.check(panel.passed and Tower.record().has(first),"award for "+first)
		_key(KEY_ESCAPE)
		t.check(session.overlay==null and session.in_hub,"return to the same courtyard")
		session.focus = spot
		_key(KEY_E)
		panel = session.overlay as Tower
		if not t.check(panel!=null and panel.question!=first,"return to unfinished glyphs"):
			break
		for i in panel.schools.size()-1:
			var next := panel.question
			_draw_glyph(next,pen)
			wins += 1
			t.check(panel.passed and Tower.record().has(next),"recognised "+next)
			_key(KEY_ENTER)
		t.check(session.overlay==null and spot.get_node("Glyphs")==mark,"finish and reuse the same door sign")
	t.check(visited==5 and wins==11 and Tower.record().size()==11,"all five doors and eleven distinct seals")
	for glyph in GlyphBank.academy_symbols():
		t.check(Tower.record().has(GlyphBank.school_of(glyph)),"covered "+str(glyph))
	t.check(before==_unrelated(),"journal, ink, basic lessons, creatures and graduation are independent")
	session.queue_free()
	await get_tree().process_frame
	Save.set_value(Tower.RECORD,old)
	Save.set_value("settings",settings)
	Save.set_value("hub_place",place)

func test_answer_at_the_mind_tower_try_the_pair_and_return_to_the_same_door() -> void:
	if not t.check(Save._scratch, "scratch academy"):
		return
	var saved: Variant = Save.get_value(Tower.RECORD,{})
	var prefs: Variant = Save.get_value("settings",{})
	var place: Variant = Save.get_value("hub_place","court")
	Save.set_value(Tower.RECORD,{})
	Save.set_value("settings",{"arrive":"court"})
	var before := _unrelated()
	var session := AcademySession.start(self,true)
	await get_tree().process_frame
	for spot: HubSpot in session.scene.spots:
		if spot.get_meta("tower","") != "mind":
			continue
		session.focus = spot
		_key(KEY_E)
		var exercise := session.overlay as Tower
		if not t.check(exercise != null and exercise.question == "illusion", "mind exercise"):
			break
		_key(KEY_F2)
		t.check(exercise.lab_options().is_empty() and not session._busy, "unsolved riddle never opens the duel")
		_draw_glyph("illusion", MOUSE_BUTTON_LEFT)
		if not t.check(exercise.passed, "illustrated decoy"):
			break
		_key(KEY_F2)
		for i in 360:
			if not session._busy:
				break
			await get_tree().process_frame
		var duel := session.scene as DuelMatch
		if not t.check(duel != null and duel.opts.school_lab and not duel.networked, "one local bot round"):
			break
		t.check(duel.opts.max_rounds == 1 and not duel.opts.has("scroll_trial"), "no scroll credit")
		t.eq(duel.casters[0].symbols, [Grammar.school("illusion").symbol, Grammar.school("light").symbol], "decoy and its counter")
		await session.back_to_academy()
		await get_tree().physics_frame
		var hub := session.scene as AcademyHub
		if t.check(hub != null and session.in_hub, "same campus"):
			var door := hub.pick_spot()
			t.check(door != null and door.get_meta("tower","") == "mind", "facing the same door within reach")
			if door != null:
				session.focus = door
				_key(KEY_E)
				t.check(session.overlay is Tower and session.overlay.question == "light", "next exercise on return")
				_key(KEY_ESCAPE)
		break
	t.check(Tower.record() == {"illusion":true} and before == _unrelated(), "only the door saves progress")
	session.queue_free()
	await get_tree().process_frame
	Save.set_value(Tower.RECORD,saved)
	Save.set_value("settings",prefs)
	Save.set_value("hub_place",place)
