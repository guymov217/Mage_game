extends "res://scripts/ordan/hub/lesson_panel.gd"
## Every chapter giver has the same conversation. Extra practice lives in the journal.
const Path := preload("res://scripts/ordan/hub/academy_path.gd")
const PLATE := Rect2(330, 508, 740, 232)
const GO := Rect2(356, 660, 478, 54)
const BACK := Rect2(850, 660, 194, 54)
var step := {}


func setup(s: Dictionary) -> void:
	step = s.duplicate()
	buttons.clear()
	queue_redraw()


func _valid_offer() -> bool:
	var chapter: Variant = step.get("chapter")
	return step.get("kind") == "chapter" and chapter is int and chapter >= 0 and chapter < Path.GIVERS.size() \
		and step.get("station") == Path.GIVERS[chapter] and step.get("who") is String and step.get("title") is String


func handle_input(ev: InputEvent) -> bool:
	if ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_A:
		choose(1)
		return true
	return super.handle_input(ev)


func key_press(key: Key) -> void:
	if key in [KEY_ENTER, KEY_KP_ENTER]:
		choose(1)


func choose(id: int) -> void:
	if leaving:
		return
	if id == 1 and _valid_offer():
		leave("story")
	elif id == 3:
		leave()


func _draw() -> void:
	begin()
	plate(PLATE, INK, GOLD)
	if _valid_offer():
		line(String(step.who), Vector2(358, 552), 238, 32, PAPER, true)
		line(Loc.t(String(step.title)), Vector2(616, 550), 428, 24, GOLD, true)
		draw_line(Vector2(356, 568), Vector2(1044, 568), SURFACE, 2)
		paragraph(Loc.t(Path.ask(step)), Vector2(358, 607), 686, 54, 26, PAPER)
		var action := Loc.t("Continue") if Course.bookmark(step.chapter)>0 else Loc.t("Start")
		button(1, GO, confirm_key() + "   " + action, true)
	buttons[3] = BACK
	line(Loc.t("Back"), Vector2(BACK.position.x,695), BACK.size.x,22,PAPER if _hover == 3 else DIM,true,true)
