extends "res://scripts/ordan/hub/lesson_panel.gd"
## Lio's pocket storm. The display reacts to the answer, without granting
## a seal, changing the save or skipping the observatory's current page.
const ICE := Color("79e9ff")
const WARN := Color("ff9972")
const LILAC := Color("baa6ff")
const ASK := [
	"The cloud swallowed my spell! What drains one charge?",
	"The cloud is hungry. Its eye just opened! What do I cast?"
]
const HINT := [
	"Lightning feeds the storm. Try cooling it.",
	"More Bolts feed the cloud. Combine two schools instead."
]
const GOOD := [
	"Hold fire. Ice drains a charge.",
	"Aim a Fire and Water Bolt at the open eye."
]
const ANSWER := [2,1]
var pupil_name := 'Lio'
var question := 0
var choice := 0
var _time := 0.0
var _frame := -1


func _process(dt: float) -> void:
	_time += dt
	var frame := floori(_time * 18.0)
	if frame != _frame:
		_frame = frame
		queue_redraw()


func key_press(key: Key) -> void:
	match key:
		KEY_1, KEY_KP_1: choose(1)
		KEY_2, KEY_KP_2: choose(2)
		KEY_ENTER, KEY_KP_ENTER: choose(3)
		KEY_R: choose(4)


func correct() -> bool:
	return choice == ANSWER[question]


func choose(id: int) -> void:
	if leaving:
		return
	if id == 5:
		leave()
		return
	if id in [1,2] and not correct():
		choice = id
	elif id == 3 and correct():
		if question == 1:
			leave("sky")
			return
		question = 1
		choice = 0
	elif id == 4:
		question = 0
		choice = 0
	else:
		return
	Sfx.ui("tick", 0.25)
	queue_redraw()


func feedback() -> String:
	if choice == 0:
		return ""
	return Loc.t(GOOD[question] if correct() else HINT[question])


func _draw() -> void:
	begin()
	plate(Rect2(44, 96, 650, 582), INK, LILAC)
	_cloud(Vector2(119,166))
	line(pupil_name, Vector2(191,155), 330, 36, PAPER, true)
	line(Loc.t("The observatory"), Vector2(191,186), 320, 23, LILAC, true)
	line("%d  /  2" % (question + 1), Vector2(546,167), 105, 26, GOLD, true, true)
	for i in 2:
		var done := question > i or (question == i and correct())
		draw_rect(Rect2(551 + i * 50, 181, 42, 4), MINT if done else SURFACE.lightened(0.21))
	draw_line(Vector2(71,223), Vector2(665,223), SURFACE, 2)
	paragraph(Loc.t(ASK[question]), Vector2(74,265), 589, 83, 27, PAPER)
	_card(1, Vector2(73,335))
	_card(2, Vector2(377,335))
	if choice:
		paragraph(feedback(), Vector2(75,533), 590, 68, 23, MINT if correct() else WARN)
	button(5, Rect2(74,597,142,52), 'Esc   ' + Loc.t("Back"))
	button(4, Rect2(229,597,157,52), 'R   ' + Loc.t("Try again"))
	if correct():
		button(3, Rect2(399,597,265,52), 'Enter   ' + Loc.t("Next" if question == 0 else "The observatory"), true)


func _card(id: int, at: Vector2) -> void:
	var rect := Rect2(at, Vector2(287,150))
	if not correct():
		buttons[id] = rect
	var color := MINT if correct() else WARN
	var selected := choice == id
	var rim := color if selected else GOLD if _hover == id and not correct() else Color("536382")
	draw_rect(rect, SURFACE.lerp(color, 0.14) if selected else SURFACE)
	draw_rect(rect, rim, false, 2.0)
	draw_rect(Rect2(at + Vector2(12,12), Vector2(32,32)), INK)
	line(str(id), at + Vector2(12,37), 32, 23, GOLD, true, true)
	var center := at + Vector2(143,61)
	var label: String
	if question == 0:
		_glyph("lightning" if id == 1 else "ice", center, LILAC if id == 1 else ICE, 65)
		label = Loc.t("Lightning" if id == 1 else "Ice")
	elif id == 1:
		_glyph("fire", center - Vector2(60,0), TINT[0], 53)
		line("+", center + Vector2(-15,9), 30, 29, GOLD, true, true)
		_glyph("water", center + Vector2(60,0), ICE, 53)
		label = Loc.t("Fire") + " + " + Loc.t("Water")
	else:
		for i in range(-1,2):
			var p := center + Vector2(i * 50, 0)
			draw_line(p + Vector2(-16,18), p + Vector2(16,-18),  GOLD, 3, true)
			draw_polyline([p+Vector2(-2,-18),p+Vector2(16,-18),p+Vector2(16,0)], GOLD,3,true)
		label = Loc.t("Keep firing Bolts")
	line(label, at + Vector2(13,129), 261, 24, PAPER, true, true)
	if selected:
		var mark := at + Vector2(258,28)
		if correct():
			draw_polyline([mark+Vector2(-9,0),mark+Vector2(-3,6),mark+Vector2(9,-8)], MINT,3,true)
		else:
			for s in [-1,1]:
				draw_line(mark+Vector2(-7,s*7), mark+Vector2(7,-s*7), WARN,3,true)


func _glyph(school: String, center: Vector2, tint: Color, width: float) -> void:
	var glyph := GlyphShapes.build(Grammar.school(school).symbol)
	var box := Rect2(glyph[0],Vector2.ZERO)
	for p: Vector2 in glyph:
		box = box.expand(p)
	var k := width / maxf(box.size.x,box.size.y)
	var path := PackedVector2Array()
	for p: Vector2 in glyph:
		path.append(center + (p - box.get_center()) * k)
	draw_polyline(path,tint.darkened(0.50),8,true)
	draw_polyline(path,tint,3.5,true)
	draw_circle(path[0],4.0,GOLD)


func _cloud(at: Vector2) -> void:
	var active := not correct()
	var tint := MINT if correct() else WARN if choice else LILAC
	draw_circle(at,49,SURFACE)
	draw_arc(at,49,0,TAU,48,tint,1.8,true)
	var p := at + Vector2(0, -3 + 3.0 * sin(_time * 3.0))
	for i in 5:
		var h := sin(i * 0.8)
		var origin := p + Vector2((i-2)*13,-11*h)
		draw_rect(Rect2(origin-Vector2(12,10),Vector2(24,23)),tint.darkened(0.25))
	draw_rect(Rect2(p-Vector2(29,-5),Vector2(58,10)),tint)
	if question == 1:
		draw_rect(Rect2(p-Vector2(16,11),Vector2(32,17)),PAPER)
		draw_rect(Rect2(p-Vector2(6,10),Vector2(12,15)),INK)
		draw_rect(Rect2(p-Vector2(5,9),Vector2(5,4)),ICE)
	for i in range(-1,2):
		var q := p + Vector2(i*18,20)
		if active:
			draw_polyline([q+Vector2(2,0),q+Vector2(-4,6),q+Vector2(2,6),q+Vector2(-3,14)],GOLD,2.5,true)
		else:
			var rise := fposmod(_time*17.0+i*4,13.0)
			draw_rect(Rect2(q+Vector2(-2,12-rise),Vector2(5,5)),ICE)
