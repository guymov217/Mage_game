extends "res://scripts/ordan/hub/lesson_panel.gd"
## The academy map, opened with M (docs/tech/academy_guidance.md): one parchment sheet with the plan, a drawing for every
## landmark, the people who ask or teach, the gold star of the goal and the wizard's own arrow. Pointing at a place says
## what is done there; choosing it sends the star there. It never moves the player.
const Ink := preload("res://scripts/ordan/hub/academy_map_ink.gd")
const Places := preload("res://scripts/ordan/hub/academy_places.gd")
const Walk := preload("res://scripts/ordan/hub/hub_walk.gd")
const SHEET := Rect2(170, 18, 1060, 754)
const PX := 6.0                     # sheet pixels a metre
const ZERO := Vector2(322, 548)     # where the plan's (0, 0) lies on the sheet
const SIDE := Rect2(656, 58, 362, 640)
const GO := 900
const SHUT := 901
const FACE_PX := 15
const BREAKS := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
## Where each drawing stands (plan) and where its name is written: middle (plan) and width (sheet pixels).
const ART := {
	"court": [Vector2(0, 8.5), Vector2(0, -5.6), 150], "hall": [Vector2(0, 25.4), Vector2(-25.4, 29.5), 118],
	"duel": [Vector2(0, 46.6), Vector2(0, 43.7), 88], "library": [Vector2(-31.5, 5.5), Vector2(-31.5, 1.6), 168],
	"lab": [Vector2(20.6, 4.4), Vector2(36.8, 9.5), 108], "robing": [Vector2(16.0, -2.2), Vector2(31, 0.6), 134],
	"wand": [Vector2(22.6, -15.6), Vector2(22.6, -20.6), 170], "yard": [Vector2(-27, -20.4), Vector2(-27, -23.8), 134],
	"stage": [Vector2(0, 66.2), Vector2(0, 63), 124],
	"tower_elements": [Vector2(-32, 42.6), Vector2(-32, 39), 160], "tower_forces": [Vector2(-24, 66.4), Vector2(-25, 62.6), 140],
	"tower_mind": [Vector2(0, 74.6), Vector2(19, 82.4), 134], "tower_lifedeath": [Vector2(24, 66.4), Vector2(27, 62.6), 164],
	"tower_meta": [Vector2(32, 42.6), Vector2(32, 39), 160],
}
## The legend: the marks, then the kinds.
const MARKS := [["goal", "Your goal"], ["open", "Available now"], ["done", "Done"], ["later", "Not open yet."], ["me", "You are here"]]
const KINDS := [["class", "Classes"], ["story", "Story"], ["duel", "Duel"], ["practice", "Practice"], ["book", "The Library"], ["gear", "Look and wand"]]

var guide: Node                     # academy_guide.gd; null for a sheet on its own (then the four below are given)
var me := Vector2.ZERO
var facing := Vector2.UP
var step := {}
var way := PackedVector2Array()
var items: Array[Dictionary] = []
var sel := -1
var age := 0.0
var _going := []                    # what to leave with once the sheet is folded
var _sheet: Control
var _still_ink: Control             # drawn once
var _live: Control                  # the marks that move
var _pen: Ink
var _stick := false
var _calm := false


func _ready() -> void:
	super()
	if is_instance_valid(guide):
		var hub: AcademyHub = guide.hub
		me = hub.player_plan()
		facing = Vector2(sin(hub.wizard.face_yaw), -cos(hub.wizard.face_yaw))
		step = guide.step
		way = guide.way
		Save.set_value(guide.Porter.MAP_KNOWN, true)
	var prefs: Variant = Save.get_value("settings", {})
	_calm = prefs is Dictionary and str(prefs.get("camera_motion", "normal")) != "normal"
	items = Places.all(step)
	sel = _first()
	_pen = Ink.new()
	_sheet = Control.new()
	_sheet.size = SHEET.size
	_sheet.pivot_offset = SHEET.size * 0.5
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sheet)
	var paper := Ink.sheet(Ink.PAPER, Rect2(Vector2.ZERO, SHEET.size))
	(paper.material as ShaderMaterial).set_shader_parameter("size", SHEET.size)
	_sheet.add_child(paper)
	var walk: RefCounted = guide.walk if is_instance_valid(guide) else Walk.open()
	var cells := Vector2(walk.size) + Vector2(Ink.PAD, 0)
	var corner_at: Vector2 = walk.origin + Vector2(-0.5, cells.y - 0.5) * Walk.CELL
	var plan := Ink.sheet(Ink.PLAN, Rect2(on_sheet(corner_at), cells * Walk.CELL * PX))
	(plan.material as ShaderMaterial).set_shader_parameter("plan", Ink.plan(walk.rows, walk.origin, Walk.CELL))
	(plan.material as ShaderMaterial).set_shader_parameter("cells", cells)
	_sheet.add_child(plan)
	_still_ink = _layer(_paint_still)
	_live = _layer(_paint_live)
	resized.connect(_place)
	_place()
	Sfx.ui("page", 0.4)


func _layer(paint: Callable) -> Control:
	var c := Control.new()
	c.size = SHEET.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(paint)
	_sheet.add_child(c)
	return c


func _place() -> void:
	_fit_window()
	_sheet.position = corner + SHEET.position * scale_ui + SHEET.size * 0.5 * (scale_ui - 1.0)
	_fold()


func _fit_window() -> void:
	scale_ui = minf(size.x / 1400.0, size.y / 790.0)
	corner = (size - Vector2(1400, 790) * scale_ui) * 0.5
	_last_size = size


func _fold() -> void:
	var k := clampf(age / Tuning.f("guide.map_open_s"), 0.0, 1.0)
	k = 1.0 - (1.0 - k) * (1.0 - k)
	_sheet.scale = Vector2.ONE * scale_ui * (1.0 if _calm else lerpf(0.94, 1.0, k))
	modulate.a = k


func _process(dt: float) -> void:
	var span := Tuning.f("guide.map_open_s")
	age = clampf(age + (-dt if leaving else dt), 0.0, INF if not leaving else span)
	_fold()
	if leaving and age <= 0.0 and not _going.is_empty():
		var out := _going
		_going = []
		finished.emit(out[0], out[1])
		return
	_live.queue_redraw()
	if is_instance_valid(guide) and guide.hub.found and not leaving:
		leave()                       # an opponent is here: the sheet is out of the way before the duel begins


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("0906047a"))


static func on_sheet(plan: Vector2) -> Vector2:
	return ZERO + Vector2(plan.x, -plan.y) * PX


## Where an item is marked: a person where they stand, a place at the middle of its drawing.
func spot(i: int) -> Vector2:
	var p := items[i]
	return on_sheet(p.goal) if p.person else reach(i).get_center()


func reach(i: int) -> Rect2:
	var p := items[i]
	if p.person:
		return Rect2(on_sheet(p.goal) - Vector2(11, 12), Vector2(22, 24))
	var r: Rect2 = Ink.REACH["tower" if String(p.id).begins_with("tower_") else String(p.id)]
	return Rect2(on_sheet(ART[p.id][0]) + r.position, r.size)


func label_box(i: int) -> Rect2:
	var row: Array = ART[items[i].id]
	return Rect2(on_sheet(row[1]) - Vector2(float(row[2]) * 0.5, 18), Vector2(float(row[2]), 36))


func _first() -> int:
	var best := 0
	for i in items.size():
		if items[i].state == Places.State.GOAL:
			return i
		if not items[i].person and me.distance_to(items[i].goal) < me.distance_to(items[best].goal):
			best = i
	return best


func picked() -> Dictionary:
	return items[sel] if sel >= 0 and sel < items.size() else {}


# ------------------------------------------------------------------------------------------------ input

func hit(p: Vector2) -> int:
	var q := (p - corner) / scale_ui - SHEET.position
	for id: int in buttons:
		if (buttons[id] as Rect2).has_point(q):
			return id
	var best := -1
	for i in items.size():
		if not (reach(i).has_point(q) or (not items[i].person and label_box(i).has_point(q))):
			continue
		if best < 0 or (items[i].person and not items[best].person) or \
				(items[i].person == items[best].person and spot(i).distance_to(q) < spot(best).distance_to(q)):
			best = i
	return best


func handle_input(ev: InputEvent) -> bool:
	if leaving:
		return true
	if ev is InputEventMouseMotion:
		_hover = hit(ev.position)
		if _hover >= 0 and _hover < GO:
			_select(_hover)
		return true
	if ev is InputEventJoypadButton and ev.pressed:
		match ev.button_index:
			JOY_BUTTON_BACK: leave()
			JOY_BUTTON_A: choose(sel)
			JOY_BUTTON_DPAD_LEFT: _move(Vector2.LEFT)
			JOY_BUTTON_DPAD_RIGHT: _move(Vector2.RIGHT)
			JOY_BUTTON_DPAD_UP: _move(Vector2.UP)
			JOY_BUTTON_DPAD_DOWN: _move(Vector2.DOWN)
			_: return super(ev)
		return true
	if ev is InputEventJoypadMotion and ev.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var push := Vector2(Input.get_joy_axis(ev.device, JOY_AXIS_LEFT_X), Input.get_joy_axis(ev.device, JOY_AXIS_LEFT_Y))
		if push.length() < 0.35:
			_stick = false
		elif push.length() > 0.6 and not _stick:
			_stick = true
			_move(push.normalized())
		return true
	return super(ev)


func key_press(key: Key) -> void:
	match key:
		KEY_M: leave()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E: choose(sel)
		KEY_LEFT, KEY_A: _move(Vector2.LEFT)
		KEY_RIGHT, KEY_D: _move(Vector2.RIGHT)
		KEY_UP, KEY_W: _move(Vector2.UP)
		KEY_DOWN, KEY_S: _move(Vector2.DOWN)


## To the nearest mark that way.
func _move(dir: Vector2) -> void:
	var from := spot(sel)
	var best := -1
	var least := INF
	for i in items.size():
		var d := spot(i) - from
		var ahead := d.dot(dir)
		if i == sel or ahead < 3.0 or ahead < d.length() * 0.4:
			continue
		var cost := ahead + 2.2 * absf(d.dot(dir.orthogonal()))
		if cost < least:
			least = cost
			best = i
	if best >= 0:
		_select(best)


func _select(i: int) -> void:
	if i == sel:
		return
	sel = i
	Sfx.ui("tick", 0.16)


func choose(id: int) -> void:
	if id == SHUT:
		leave()
		return
	if id != GO:
		if id < 0:
			return
		sel = id
	var p := picked()
	leave("lead" if p.state == Places.State.GOAL and step.get("kind", "") != "place" and not step.get("picked", false) else "place", sel)


## Folded first; the academy goes on once it is away. No key or click counts meanwhile.
func leave(action := "", target := -1) -> void:
	if leaving:
		return
	leaving = true
	age = minf(age, Tuning.f("guide.map_open_s"))
	_going = [action, target]
	Sfx.ui("page" if action == "" else "tick", 0.3)


# ------------------------------------------------------------------------------------------------ the sheet

## Text that fits its box in every language: at most `lines` lines, smaller only when it must.
func fit(s: String, r: Rect2, px: int, bold := false, lines := 1) -> Dictionary:
	var face := HubFonts.face(bold)
	var extent := face.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, px, -1, BREAKS)
	while px > 11 and (extent.x > r.size.x or extent.y > minf(r.size.y, face.get_height(px) * lines) + 1.0):
		px -= 1
		extent = face.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, px, -1, BREAKS)
	return {"px": px, "size": extent, "rows": maxi(1, roundi(extent.y / face.get_height(px)))}


func write(on: Control, s: String, r: Rect2, px: int, c: Color, bold := false, centre := false, lines := 1, halo := false) -> void:
	if s == "":
		return
	var face := HubFonts.face(bold)
	var align := HORIZONTAL_ALIGNMENT_CENTER if centre else HORIZONTAL_ALIGNMENT_LEFT
	var got := fit(s, r, px, bold, lines)
	px = got.px
	# Set by the letters, not by the face's ascent (that one leaves room for every script of its fallbacks).
	var y: float = r.position.y + px if lines > 2 else r.get_center().y + px * 0.33 - (got.rows - 1) * got.size.y / got.rows * 0.5
	if halo:
		on.draw_multiline_string_outline(face, Vector2(r.position.x, y), s, align, r.size.x, px, lines, 7, Color(Ink.PAGE, 0.9), BREAKS)
	on.draw_multiline_string(face, Vector2(r.position.x, y), s, align, r.size.x, px, lines, c, BREAKS)


func _paint_still() -> void:
	_pen.on = _still_ink
	var c := Color(Ink.FADED, 0.75)
	var r := Rect2(Vector2.ZERO, SHEET.size).grow(-22)
	_still_ink.draw_rect(r, c, false, 1.3)
	_still_ink.draw_rect(r.grow(-6), Color(c, 0.45), false, 0.9)
	_pen.at = Vector2.ZERO
	for sx: float in [0.0, 1.0]:
		for sy: float in [0.0, 1.0]:
			var p := r.position + r.size * Vector2(sx, sy)
			var inward := Vector2(1.0 - 2.0 * sx, 1.0 - 2.0 * sy)
			_still_ink.draw_colored_polygon([p + inward * 3.0, p + inward * Vector2(26, 3), p + inward * Vector2(3, 26)], Color(c, 0.5))
			_pen.spark(p + inward * 17.0, 6.0, Ink.RUST)
	# From the top of the sheet down, so a nearer drawing stands before a farther one.
	var order: Array[int] = []
	for i in items.size():
		if not items[i].person:
			order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return on_sheet(ART[items[a].id][0]).y < on_sheet(ART[items[b].id][0]).y)
	for i in order:
		_pen.landmark(items[i].id, on_sheet(ART[items[i].id][0]))
	for i in order:
		var p := items[i]
		write(_still_ink, Loc.t(p.name), label_box(i), FACE_PX, Ink.INK, true, true, 2, true)
		var badge := badge_at(i)
		_pen.icon(p.kind, badge, 10.0)
		if p.state == Places.State.DONE:
			_pen.tick(badge + Vector2(9, 8))
	_rose(on_sheet(Vector2(38, -11.5)))
	_legend()


## The kind's badge sits on the drawing's upper left shoulder.
func badge_at(i: int) -> Vector2:
	if items[i].id == "court":           # people stand all round the compass
		var wide := HubFonts.face(true).get_string_size(Loc.t(items[i].name), HORIZONTAL_ALIGNMENT_LEFT, -1, FACE_PX).x
		return label_box(i).get_center() - Vector2(minf(wide, label_box(i).size.x) * 0.5 + 16.0, 0)
	var r := reach(i)
	return Vector2(r.position.x - 3, r.position.y + minf(14.0, r.size.y * 0.3))


func _rose(p: Vector2) -> void:
	_pen.at = p
	_still_ink.draw_arc(p, 15, 0, TAU, 32, Color(Ink.FADED, 0.8), 1.2, true)
	for i in [1, 2, 3, 0]:
		var d := Vector2.UP.rotated(float(i) * PI * 0.5)
		var far := 34.0 if i == 0 else 19.0
		_pen.shape([d * far, d.orthogonal() * 4.4, Vector2.ZERO], Ink.RUST if i == 0 else Ink.FADED, 1.0)
		_pen.shape([d * far, -d.orthogonal() * 4.4, Vector2.ZERO], Ink.PAGE, 1.0)


func _rule(y: float) -> void:
	_still_ink.draw_line(Vector2(SIDE.position.x, y), Vector2(SIDE.end.x, y), Color(Ink.FADED, 0.6), 1.1, true)
	_pen.at = Vector2.ZERO
	_pen.spark(Vector2(SIDE.get_center().x, y), 6.0, Ink.RUST)


func _legend() -> void:
	var x := SIDE.position.x
	write(_still_ink, Loc.t("Academy map"), Rect2(x, 52, SIDE.size.x, 46), 34, Ink.INK, true, true)
	_rule(110)
	_rule(432)
	var half := SIDE.size.x * 0.5
	for i in MARKS.size():
		var p := Vector2(x + 14, 462 + i * 34)
		_mark(MARKS[i][0], p)
		write(_still_ink, Loc.t(MARKS[i][1]).trim_suffix("."), Rect2(p.x + 20, p.y - 14, half - 40, 28), 16, Ink.INK, false, false)
	for i in KINDS.size():
		var p := Vector2(x + half + 12, 462 + i * 34)
		_pen.icon(KINDS[i][0], p, 11.0)
		write(_still_ink, Loc.t(KINDS[i][1]), Rect2(p.x + 20, p.y - 14, half - 32, 28), 16, Ink.INK, false, false)


func _mark(kind: String, p: Vector2) -> void:
	match kind:
		"goal":
			_pen.at = p
			_pen.star(Vector2.ZERO, 12.0, Ink.GOLD, true)
		"open": _pen.person(p, true)
		"later": _pen.person(p, false)
		"done": _pen.tick(p, 1.2)
		"me": _pen.arrow(p, Vector2.UP, 0.8)


func _paint_live() -> void:
	_pen.on = _live
	_pen.at = Vector2.ZERO
	buttons.clear()
	var beat := 0.0 if _calm else sin(age * 3.4)
	_trail()
	for i in items.size():
		var p := items[i]
		if not p.person:
			continue
		var live: bool = p.state in [Places.State.OPEN, Places.State.GOAL]
		_pen.person(spot(i), live, 1.0 if live else 0.8)
		if p.state == Places.State.DONE:
			_pen.tick(spot(i) + Vector2(7, 5), 0.75)
	if sel >= 0:
		_ring_of(sel)
	for i in items.size():
		if items[i].state == Places.State.GOAL:
			var p := star_of(i)
			_live.draw_circle(p, 21.0 + 2.0 * beat, Color(Ink.GOLD, 0.28), true, -1.0, true)
			_pen.at = p
			_pen.star(Vector2.ZERO, 16.0 + beat, Ink.GOLD, true)
	var here := on_sheet(me)
	_live.draw_arc(here, 20.0 + 3.0 * beat, 0, TAU, 40, Color("c4281c", 0.55), 2.0, true)
	_pen.arrow(here, Vector2(facing.x, -facing.y), 1.12)
	_card()


## The goal's star stands over a person, and on the shoulder of a building.
func star_of(i: int) -> Vector2:
	var r := reach(i)
	return Vector2(r.get_center().x, r.position.y - 13) if items[i].person else Vector2(r.end.x - 1, r.position.y + minf(12.0, r.size.y * 0.3))


## The way the star leads, in dashes.
func _trail() -> void:
	if way.size() < 2:
		return
	var gone := 0.0
	for i in way.size() - 1:
		var a := on_sheet(way[i])
		var b := on_sheet(way[i + 1])
		var n := a.distance_to(b)
		var s := fposmod(-gone, 12.0)
		while s < n:
			_live.draw_line(a.move_toward(b, s), a.move_toward(b, minf(n, s + 6.5)), Color("c07708"), 3.0, true)
			s += 12.0
		gone += n


func _ring_of(i: int) -> void:
	var p := items[i]
	if p.person:
		_live.draw_arc(spot(i), 16.0, 0, TAU, 36, Ink.RUST, 2.4, true)
		var tag := Rect2(spot(i) + Vector2(-45, 13), Vector2(90, 20))
		write(_live, p.name, tag, 15, Ink.RUST, true, true, 1, true)
		return
	var r := reach(i).grow(7)
	for sx: float in [0.0, 1.0]:
		for sy: float in [0.0, 1.0]:
			var q := r.position + r.size * Vector2(sx, sy)
			var inward := Vector2(1.0 - 2.0 * sx, 1.0 - 2.0 * sy)
			_live.draw_polyline(PackedVector2Array([q + Vector2(inward.x * 13, 0), q, q + Vector2(0, inward.y * 13)]), Ink.RUST, 3.0, true)


## What is pointed at: its name, how it stands, one line, and the star.
func _card() -> void:
	var p := picked()
	if p.is_empty():
		return
	var x := SIDE.position.x
	_pen.icon(p.kind, Vector2(x + 24, 150), 22.0)
	write(_live, p.name if p.person else Loc.t(p.name), Rect2(x + 58, 126, SIDE.size.x - 58, 50), 25, Ink.INK, true, false, 2)
	var state: String = ["later", "done", "open", "goal"][p.state]
	for row: Array in MARKS:
		if row[0] == state:
			var c: Color = {"goal": Color("a86400"), "open": Color("355f73"), "done": Ink.LEAF, "later": Ink.FADED}[state]
			write(_live, Loc.t(row[1]).trim_suffix(".") + ("   ·   " + Loc.t(Places.Path.place_of(p.station)) if p.person else ""), Rect2(x + 4, 188, SIDE.size.x - 8, 26), 18, c, true)
	write(_live, Loc.t(p.line), Rect2(x + 4, 218, SIDE.size.x - 8, 120), 20, Ink.INK, false, false, 5)
	var pad: bool = is_instance_valid(guide) and guide.session.ui != null and guide.session.ui.pad
	_button(GO, Rect2(x + 4, 358, SIDE.size.x - 8, 46), ('A' if pad else 'Enter') + "    " + Loc.t("Follow the star"), true)
	_button(SHUT, Rect2(x + SIDE.size.x - 190, 676, 186, 36), ('B' if pad else 'M') + "    " + Loc.t("Leave"), false)


func _button(id: int, r: Rect2, label: String, main: bool) -> void:
	buttons[id] = r
	var hot := _hover == id
	_live.draw_rect(r, Color(Ink.RUST, 1.0 if hot else 0.88) if main else Color(Ink.BRASS, 0.45 if hot else 0.16))
	_live.draw_rect(r, Ink.INK if main else Ink.FADED, false, 1.5)
	write(_live, label, r.grow_individual(-8, -4, -8, -4), 20 if main else 16, Color("fff3d6") if main else Ink.INK, true, true)
