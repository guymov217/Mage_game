extends "res://scripts/ordan/hub/lesson_panel.gd"
## A chapter lesson is an optional side choice. Start, class and Back stay where they were.
const Path := preload("res://scripts/ordan/hub/academy_path.gd")
const Glyphs := preload("res://scripts/ordan/hub/story_glyphs.gd")
const PLATE := Rect2(330, 508, 740, 232)
const GO := Rect2(356, 672, 330, 50)
const CLASS := Rect2(698, 672, 214, 50)
const BACK := Rect2(924, 672, 120, 50)
const LEARN := Rect2(790, 592, 254, 48)
var step := {}


func setup(s: Dictionary) -> void:
	step = s.duplicate()
	buttons.clear()
	queue_redraw()


func _valid_offer() -> bool:
	var chapter: Variant = step.get("chapter")
	return step.get("kind") == "chapter" and chapter is int and chapter >= 0 and chapter < Path.GIVERS.size() \
		and step.get("station") == Path.GIVERS[chapter] and step.get("who") is String and step.get("title") is String


func offered_school() -> String:
	return Glyphs.next_school(int(step.chapter)) if _valid_offer() else ""


## The other thing this person offers.
func class_line() -> String:
	return "Ask about the storm" if int(step.station) == Path.LIO else String(Path.CLASS_NAMES[int(step.station) % SUBJECTS.size()])


func handle_input(ev: InputEvent) -> bool:
	if not leaving and ev is InputEventJoypadButton and ev.pressed:
		match ev.button_index:
			JOY_BUTTON_A:
				choose(1)
				return true
			JOY_BUTTON_X:
				choose(2)
				return true
	if ev is InputEventKey and ev.pressed and not ev.echo and (ev.physical_keycode == KEY_F4 or ev.keycode == KEY_F4):
		leave("journal")
		return true
	return super.handle_input(ev)


func key_press(key: Key) -> void:
	match key:
		KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_F5: choose(1)
		KEY_1, KEY_KP_1: choose(2)
		KEY_G: choose(4)


func choose(id: int) -> void:
	if leaving or (id != 3 and not _valid_offer()):
		return
	match id:
		1: leave("story")
		2: leave("talk", int(step.station))
		3: leave()
		4:
			if not offered_school().is_empty():
				leave("story_glyph", int(step.chapter))


func _draw() -> void:
	begin()
	plate(PLATE, INK, GOLD)
	if not _valid_offer():
		button(3, BACK, 'Esc    ' + Loc.t("Back"))
		return
	line(String(step.who), Vector2(358, 552), 250, 30, PAPER, true)
	line(Loc.t(String(step.title)), Vector2(620, 550), 424, 24, GOLD, true)
	draw_line(Vector2(356, 568), Vector2(1044, 568), SURFACE, 2)
	var school := offered_school()
	paragraph(Loc.t(Path.ask(step)), Vector2(358, 604), 686 if school.is_empty() else 410, 62, 26, PAPER)
	if not school.is_empty():
		button(4, LEARN, 'G    ' + (Loc.t("Learn %s") % Loc.t(school.capitalize())))
	button(1, GO, 'Enter    ' + Loc.t("Start"), true)
	button(2, CLASS, '1    ' + Loc.t(class_line()))
	button(3, BACK, 'Esc    ' + Loc.t("Back"))
