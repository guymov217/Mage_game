extends Node
## Existing test_living_classes covers real strokes, wrong answers and the
## 1/2 replay path. Here exercise the dialogue itself without a spare input.
const Group := preload("res://scripts/ordan/hub/study_group.gd")
const Lesson := preload("res://scripts/ordan/hub/lesson_panel.gd")
var t


func _page(index: int) -> Group:
	var page := Group.new()
	add_child(page)
	page.setup(index)
	return page


func _key(page: Group, code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	t.check(page.handle_input(e), "consumed key")


func _pad(page: Group, code: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = code
	e.pressed = true
	t.check(page.handle_input(e), "consumed pad")


func _click(page: Group, at: Vector2) -> void:
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.pressed = down
		e.position = at
		e.button_index = MOUSE_BUTTON_LEFT
		t.check(page.handle_input(e), "consumed click")


func test_choices_are_ordered_by_position_and_never_by_the_solution() -> void:
	if not t.check(Save._scratch,"private class"):
		return
	var old := Lesson.saved_seals()
	for i in 4:
		var g := _page(i)
		var exits := []
		g.finished.connect(func(action: String, target: int): exits.append([action,target]))
		t.check(g.step==Group.Step.QUESTION and g.selected==1,"same left answer at every station")
		_key(g,KEY_F3)
		_key(g,KEY_F5)
		t.check(exits.is_empty() and g.step==Group.Step.QUESTION,"no trial or story branch in the question")
		var bolt: bool = Lesson.FORMS[i]=="bolt"
		_key(g,KEY_RIGHT if bolt else KEY_LEFT)
		_key(g,KEY_ENTER)
		t.check(g.hint and g.step==Group.Step.QUESTION and not g.slate.visible, "incorrect answer prompts a retry")
		_key(g,KEY_LEFT if bolt else KEY_RIGHT)
		_key(g,KEY_ENTER)
		t.check(g.step==Group.Step.DRAW and g.slate.visible and Lesson.saved_seals()==old, "confirming never gives the seal")
		_key(g,KEY_ENTER)
		t.check(g.step==Group.Step.DRAW and exits.is_empty(), "no skip past the drawing")
		_key(g,KEY_ESCAPE)
		t.eq(exits,[["",-1]],"one clean return")
		g.free()


func test_pad_chooses_an_answer_and_changes_focus_after_success() -> void:
	if not t.check(Save._scratch,"private class"):
		return
	var old: Variant = Save.get_value(Lesson.KEY,0)
	var g := _page(0)
	var retries := []
	var exits := []
	g.retry.connect(func(): retries.append(true))
	g.finished.connect(func(action: String, target: int): exits.append([action,target]))
	_pad(g,JOY_BUTTON_A)
	t.check(g.hint and g.step==Group.Step.QUESTION,"first button is a real answer, even if wrong")
	_pad(g,JOY_BUTTON_DPAD_RIGHT)
	_pad(g,JOY_BUTTON_A)
	t.check(g.step==Group.Step.DRAW and g.slate.visible, "second answer by pad")
	# The slate itself is exercised through the viewport in test_living_classes.
	g.slate.learned.emit("fire","burst")
	t.check(g.step==Group.Step.DONE and g.selected==3,"continue always has focus after a lesson")
	_pad(g,JOY_BUTTON_DPAD_RIGHT)
	_pad(g,JOY_BUTTON_A)
	t.check(retries==[true] and g.slate.visible and g.step==Group.Step.DRAW,"retry goes straight to the same drawing")
	_pad(g,JOY_BUTTON_B)
	t.eq(exits,[["",-1]],"B returns")
	g.free()
	Save.set_value(Lesson.KEY,old)


func test_pointer_can_answer_and_back_out_without_starting_a_stroke() -> void:
	if not t.check(Save._scratch,"private class"):
		return
	var g := _page(2)
	# Simulate the two hit rectangles, also in headless runs without _draw.
	g.set_anchors_preset(Control.PRESET_TOP_LEFT)
	g.size = Vector2(1400,790)
	g._last_size = g.size
	g.buttons = {1:Group.LEFT_ANSWER,2:Group.RIGHT_ANSWER}
	_click(g,Vector2(820,684))
	t.check(g.hint and g.step==Group.Step.QUESTION, "click wrong answer")
	_click(g,Vector2(470,684))
	t.check(g.step==Group.Step.DRAW and g.buttons.is_empty(), "click correct answer and clear stale hit boxes")
	g.buttons = {0:Group.DRAW_BACK}
	_click(g,Vector2(360,60))
	t.check(g.leaving and not g.slate._drawing, "Back takes precedence over drawing")
	g.free()
