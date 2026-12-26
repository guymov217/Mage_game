extends "res://scripts/ordan/hub/lesson_panel.gd"
## The person the star is for asks in one line, and there is one answer: go. Esc walks on. (Their class is offered at the same
## table when the star is elsewhere: two buttons here read as two ways to go on with the story, Guy, 25 December.)
const Path := preload("res://scripts/ordan/hub/academy_path.gd")
const PLATE := Rect2(330, 508, 740, 232)
const GO := Rect2(356, 668, 688, 54)
const BACK := Rect2(330, 748, 200, 34)
var step := {}


func setup(s: Dictionary) -> void:
	step = s
	queue_redraw()


func handle_input(ev: InputEvent) -> bool:
	if not leaving and ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_A:
		choose(1)
		return true
	if ev is InputEventKey and ev.pressed and not ev.echo and (ev.physical_keycode == KEY_F4 or ev.keycode == KEY_F4):
		leave("journal")
		return true
	return super.handle_input(ev)


func key_press(key: Key) -> void:
	if key in [KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_F5]:
		choose(1)


func choose(id: int) -> void:
	match id:
		1: leave("story")
		2: leave()


func _draw() -> void:
	begin()
	plate(PLATE, INK, GOLD)
	line(String(step.who), Vector2(358, 552), 250, 30, PAPER, true)
	line(Loc.t(String(step.title)), Vector2(620, 550), 424, 24, GOLD, true)
	draw_line(Vector2(356, 568), Vector2(1044, 568), SURFACE, 2)
	paragraph(Loc.t(Path.ask(step)), Vector2(358, 604), 686, 62, 26, PAPER)
	button(1, GO, 'Enter    ' + Loc.t("Start"), true)
	buttons[2] = BACK
	draw_rect(BACK, INK)
	line('Esc    ' + Loc.t("Back"), Vector2(344, 772), 172, 18, PAPER if _hover == 2 else DIM, true)
