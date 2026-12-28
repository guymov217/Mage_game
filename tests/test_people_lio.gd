extends Node
## Exercise the same panel events consumed by HubInput. All earlier quick
## shortcuts remain available, but none are needed for these conversations.
const Tutor := preload("res://scripts/ordan/hub/sky_tutor.gd")
const Board := preload("res://scripts/ordan/hub/exam_board.gd")
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
var t


func _key(panel: Control, k: Key, repeat := false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	ev.echo = repeat
	panel.call("handle_input", ev)


func _pad(panel: Control, k: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = k
	ev.pressed = true
	panel.call("handle_input", ev)


func _point(panel: Control, at: Vector2, click: bool) -> void:
	var ev: InputEventMouse
	if click:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		ev = press
	else:
		ev = InputEventMouseMotion.new()
	ev.position = at
	panel.call("handle_input", ev)


func test_lio_card_accepts_the_selected_answer_and_respects_the_pause() -> void:
	var panel := Tutor.new()
	add_child(panel)
	var exits := []
	panel.finished.connect(func(action: String, target: int): exits.append([action,target]))
	var old := Tutor.saved_seals()
	_key(panel, KEY_ENTER)
	t.check(not panel.correct() and panel.choice == 1 and not panel.feedback().is_empty(), "wrong choice earns a hint")
	_key(panel, KEY_RIGHT)
	t.eq(panel.picked, 2, "choose ice without a number key")
	_key(panel, KEY_ENTER)
	_key(panel, KEY_ENTER, true)
	t.check(panel.correct() and panel.question == 0 and exits.is_empty(), "no held key skips feedback")
	_key(panel, KEY_E)
	t.check(panel.question == 1 and panel.choice == 0 and panel.picked == 1, "new question starts afresh")
	_pad(panel, JOY_BUTTON_DPAD_RIGHT)
	_pad(panel, JOY_BUTTON_A)
	t.check(not panel.correct() and panel.choice == 2 and exits.is_empty(), "second choice still matters")
	_pad(panel, JOY_BUTTON_DPAD_LEFT)
	_pad(panel, JOY_BUTTON_A)
	t.check(panel.correct() and exits.is_empty(), "opportunity to read feedback")
	_pad(panel, JOY_BUTTON_A)
	_key(panel, KEY_ENTER)
	t.eq(exits, [["sky",-1]], "launch once")
	t.eq(Tutor.saved_seals(), old, "the dialogue never earns a seal")
	panel.queue_free()
	await get_tree().process_frame


func test_lio_pointer_and_back_without_a_quiz_requirement() -> void:
	var panel := Tutor.new()
	add_child(panel)
	var exits := []
	panel.finished.connect(func(action: String, target: int): exits.append([action,target]))
	await get_tree().process_frame
	await get_tree().process_frame
	t.check(panel.buttons.has(1) and panel.buttons.has(2) and not panel.buttons.has(3) and not panel.buttons.has(4), "two answers, no premature continue or reset")
	_point(panel, panel.corner + panel.scale_ui * Vector2(472,410), false)
	t.check(panel.picked == 2 and panel.choice == 0, "hover previews, never submits")
	_key(panel, KEY_ENTER)
	t.check(panel.correct(), "Enter matches the highlighted card")
	_point(panel, panel.corner + panel.scale_ui * Vector2(112,622), true)
	t.eq(exits, [["",-1]], "click Back during feedback")
	panel.queue_free()
	await get_tree().process_frame


func _course(profile: Dictionary, graduated: bool) -> void:
	Save.data = profile.duplicate(true)
	for i in Course.BOOK.size():
		Save.data[Course.BOOK[i]] = Course.pages(i)
	Save.data[Board.STAMP] = "seal" if graduated else ""


func test_rector_primary_then_rematch_without_numbers() -> void:
	if not t.check(Save._scratch and not Save.boxed, "private profile only"):
		return
	var original := Save.data
	var exits := []
	for target in [0,1,2,3]:
		_course(original,target != 0)
		var panel := Board.new()
		add_child(panel)
		panel.finished.connect(func(action: String, tier: int): exits.append([action,tier]))
		t.eq(panel.picked, 0 if target == 0 else 2, "exam or normal by default")
		if target == 0:
			_key(panel, KEY_RIGHT)
		elif target == 1:
			_pad(panel, JOY_BUTTON_DPAD_LEFT)
		elif target == 3:
			_key(panel, KEY_RIGHT)
		_key(panel, KEY_ENTER, true)
		t.eq(exits.size(), target, "no accidental start on key repeat")
		if target == 1:
			_pad(panel, JOY_BUTTON_A)
		else:
			_key(panel, KEY_ENTER)
		_pad(panel, JOY_BUTTON_A)
		t.eq(exits.back(), ["rector",target], "selected challenge starts immediately")
		t.eq(exits.size(), target + 1, "only one challenge")
		panel.queue_free()
		await get_tree().process_frame
	Save.data = original


func test_rector_click_starts_any_tier_and_back_never_starts_a_duel() -> void:
	if not t.check(Save._scratch and not Save.boxed, "private profile only"):
		return
	var original := Save.data
	_course(original,true)
	for id in [1,2,3,9,-1,-2]:
		var panel := Board.new()
		add_child(panel)
		var exits := []
		panel.finished.connect(func(action: String, tier: int): exits.append([action,tier]))
		await get_tree().process_frame
		await get_tree().process_frame
		if id == -1:
			_key(panel, KEY_ESCAPE)
		elif id == -2:
			_pad(panel, JOY_BUTTON_B)
		elif t.check(panel.buttons.has(id), "visible choice"):
			var rect: Rect2 = panel.buttons[id]
			var pt := panel.corner + rect.get_center() * panel.scale_ui
			_point(panel, pt, false)
			t.check(exits.is_empty() and (id == 9 or panel.picked == id), "hover highlights only")
			_point(panel, pt, true)
		t.eq(exits, [["rector",id]] if id in [1,2,3] else [["",-1]], "one click or Back")
		panel.queue_free()
		await get_tree().process_frame
	Save.data = original


func test_confirm_follows_the_active_device_even_in_an_open_panel() -> void:
	var ui := HubUI.new()
	for panel: Control in [Tutor.new(),Board.new(),preload("res://scripts/ordan/hub/quest_offer.gd").new()]:
		ui.add_child(panel)
		t.eq(panel.call("confirm_key"),"Enter","keyboard action")
		ui.pad=true
		t.eq(panel.call("confirm_key"),"A","controller action")
		ui.pad=false
		t.eq(panel.call("confirm_key"),"Enter","keyboard after switching back")
	ui.free()
