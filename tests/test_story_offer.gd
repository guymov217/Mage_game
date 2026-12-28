extends Node
## The giver can point to a lesson, but cannot grant credit or start it alone.
const Offer := preload("res://scripts/ordan/hub/quest_offer.gd")
const Route := preload("res://scripts/ordan/hub/academy_path.gd")
const Glyphs := preload("res://scripts/ordan/hub/story_glyphs.gd")
const SAVES := [Glyphs.KEY, "trial_read_v1", "academy_rival_glyphs_v1", "grimoire", "study_seals_v1"]
var t


func _blank() -> Dictionary:
	var kept := {}
	for key: String in SAVES + Route.Course.BOOK:
		kept[key] = Save.get_value(key, null)
		Save.set_value(key, 0 if key in Route.Course.BOOK or key == "study_seals_v1" else {})
	return kept


func _restore(kept: Dictionary) -> void:
	for key: String in kept:
		if kept[key] == null:
			Save.erase(key)
		else:
			Save.set_value(key, kept[key])


func _offer(step: Dictionary, calls: Array) -> Offer:
	var panel := Offer.new()
	add_child(panel)
	panel.finished.connect(func(action: String, target: int): calls.append([action, target]))
	panel.setup(step)
	return panel


func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	return ev


func test_all_chapter_givers_have_one_action_and_one_exit() -> void:
	var kept := _blank()
	for chapter in Route.GIVERS.size():
		var calls := []
		var panel := _offer(Route.find("chapter_%d" % chapter), calls)
		await get_tree().process_frame
		await get_tree().process_frame
		t.check(calls.is_empty() and not panel.leaving, "conversation waits")
		t.eq(panel.buttons.keys(),[1,3],"start and back at chapter "+str(chapter+1))
		t.check(not Offer.BACK.intersects(Offer.GO) and Offer.PLATE.encloses(Offer.GO),"clear actions")
		for code: Key in [KEY_1,KEY_G,KEY_E,KEY_F5,KEY_2]:
			panel.handle_input(_key(code))
		var held := _key(KEY_ENTER)
		held.echo = true
		panel.handle_input(held)
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_X
		pad.pressed = true
		panel.handle_input(pad)
		t.check(calls.is_empty(), "no hidden class, accidental second use, or competing shortcuts")
		if chapter%3==0:
			panel.handle_input(_key(KEY_ENTER))
		elif chapter%3==1:
			var click := InputEventMouseButton.new()
			click.position = panel.corner + Offer.GO.get_center()*panel.scale_ui
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			t.eq(panel.hit(click.position),1,"story button")
			panel.handle_input(click)
		else:
			pad.button_index = JOY_BUTTON_A
			panel.handle_input(pad)
		panel.handle_input(_key(KEY_ENTER))
		t.eq(calls,[["story",-1]],"one chapter transition")
		panel.free()
	t.eq(Save.get_value(Glyphs.KEY),{},"no drawing credit")
	_restore(kept)


func test_invalid_step_cannot_start_from_a_key_or_old_button() -> void:
	var calls := []
	var panel := _offer(Route.find("chapter_0"),calls)
	for bad: Dictionary in [{}, Route.class_step(0), {"kind":"chapter", "chapter":-1}, {"kind":"chapter", "chapter":8},
			{"kind":"chapter", "chapter":"0"}, {"kind":"chapter", "chapter":0, "station":-2}]:
		panel.setup(bad)
		panel.handle_input(_key(KEY_ENTER))
		panel.choose(1)
		t.check(calls.is_empty(), "invalid step ignored")
	panel.handle_input(_key(KEY_ESCAPE))
	t.eq(calls, [["", -1]], "can always close the panel")
	panel.free()


func test_mouse_and_controller_can_walk_away_from_every_giver() -> void:
	for ch in Route.GIVERS.size():
		var calls := []
		var panel := _offer(Route.find("chapter_%d" % ch),calls)
		await get_tree().process_frame
		await get_tree().process_frame
		if ch % 2 == 0:
			var click := InputEventMouseButton.new()
			click.position = panel.corner + Offer.BACK.get_center()*panel.scale_ui
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			panel.handle_input(click)
		else:
			var b := InputEventJoypadButton.new()
			b.button_index = JOY_BUTTON_B
			b.pressed = true
			panel.handle_input(b)
		t.eq(calls,[["",-1]],"no story action")
		panel.free()
