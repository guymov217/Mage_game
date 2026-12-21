extends Node
const Tutor := preload("res://scripts/ordan/hub/sky_tutor.gd")
var t


func _key(panel: Tutor, key: Key, echo := false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.echo = echo
	ev.pressed = true
	panel.handle_input(ev)


func _click(panel: Tutor, at: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.position = panel.corner + at * panel.scale_ui
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	panel.handle_input(ev)


func test_keyboard_feedback_and_optional_observatory() -> void:
	var before := Tutor.saved_seals()
	var panel := Tutor.new()
	add_child(panel)
	var exits := []
	panel.finished.connect(func(action: String, target: int): exits.append([action,target]))
	_key(panel, KEY_ENTER)
	_key(panel, KEY_1)
	t.check(not panel.correct() and not panel.feedback().is_empty(), "lightning feeds the cloud")
	_key(panel, KEY_KP_2)
	t.check(panel.correct() and panel.question == 0, "Ice drains a charge and waits for confirmation")
	_key(panel, KEY_ENTER)
	_key(panel, KEY_2)
	t.check(panel.question == 1 and not panel.correct(), "firing more bolts is the wrong response")
	_key(panel, KEY_ENTER)
	t.check(exits.is_empty(), "an incorrect answer cannot start a trial")
	_key(panel, KEY_1)
	_key(panel, KEY_ENTER, true)
	t.check(panel.correct() and exits.is_empty(), "the hungry eye takes Steam, a held key cannot skip feedback")
	_key(panel, KEY_KP_ENTER)
	_key(panel, KEY_ENTER)
	t.eq(exits, [["sky",-1]], "one optional chapter launch")
	t.eq(Tutor.saved_seals(), before, "no seal awarded")
	panel.queue_free()
	await get_tree().process_frame


func test_scaled_hit_targets_retry_and_cancel() -> void:
	var panel := Tutor.new()
	add_child(panel)
	var exits := []
	panel.finished.connect(func(action: String, target: int): exits.append([action,target]))
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.size = Vector2(976,640)
	await get_tree().process_frame
	await get_tree().process_frame
	_click(panel, Vector2(395,467))
	t.check(panel.correct(), "the full right card accepts Ice")
	await get_tree().process_frame
	_click(panel, Vector2(536,619))
	t.eq(panel.question, 1, "confirmation advances one question")
	await get_tree().process_frame
	_click(panel, Vector2(182,394))
	t.check(panel.correct() and exits.is_empty(), "the Steam card waits for confirmation")
	_click(panel, Vector2(290,613))
	t.check(panel.question == 0 and panel.choice == 0, "replay clears feedback")
	_key(panel, KEY_ESCAPE)
	t.eq(exits, [["",-1]], "leave without entering a trial")
	panel.queue_free()
	await get_tree().process_frame
