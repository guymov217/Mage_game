extends Control
## The journal and conversations share the academy's type and brass fittings.
## Mouse events arrive through HubInput before the caster sees them.
signal finished(action: String, target: int)

const PAPER := Color("f8ebd4")
const GOLD := Color("ffc462")
const MINT := Color("94e9da")
const DIM := Color("b5bed4")
const INK := Color("111728f7")
const SURFACE := Color("202b41")
const Life = preload("res://scripts/ordan/hub/academy_life.gd")
const Course = preload("res://scripts/ordan/hub/academy_course.gd")
const KEY := "study_seals_v1"
const SUBJECTS := ["fire", "earth", "water", "air"]
const FORMS := ["burst", "bolt", "bolt", "burst"]
const PUPILS := ["nera", "tavi", "liri", "orin", "arden", "tess", "wynn", "kite",
	"mika", "suri", "pax", "elva", "rill", "fenn", "teo", "iva"]
const TINT := [Color("ff915e"), Color("e3b47a"), Color("72b8ff"), Color("8bf0d3")]
var seals := 0
var scale_ui := 1.0
var corner := Vector2.ZERO
var buttons := {}
var leaving := false
var _hover := -1
var _last_size := Vector2.ZERO


static func saved_seals() -> int:
	var n: Variant = Save.get_value(KEY, 0)
	if (n is int or n is float) and n >= 0 and n <= 15 and n == int(n):
		return int(n)
	return 0


static func missing(mask: int) -> int:
	for i in SUBJECTS.size():
		if (mask & (1 << i)) == 0:
			return i
	return -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	seals = saved_seals()


func begin() -> void:
	buttons.clear()
	scale_ui = minf(size.x / 1400.0, size.y / 790.0)
	corner = (size - Vector2(1400,790) * scale_ui) * 0.5
	draw_set_transform(corner, 0, Vector2.ONE * scale_ui)
	_last_size = size


func plate(r: Rect2, fill: Color = INK, rim: Color = Color("a08053")) -> void:
	draw_rect(Rect2(r.position + Vector2(0,5), r.size), Color("04051277"))
	draw_rect(r, fill)
	draw_rect(r, rim, false, 1.3, true)
	for x in [r.position.x + 12, r.end.x - 12]:
		var p := Vector2(x, r.position.y)
		draw_colored_polygon(PackedVector2Array([p+Vector2(-5,0),p+Vector2(0,-5),p+Vector2(5,0),p+Vector2(0,5)]),rim)


## Hinting changes the width of the final glyph at small sizes. Measure
## the chosen size as well as the reference size before drawing a label.
static func fitted_size(face: Font, s: String, w: float, px: int) -> int:
	var extent := face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var actual := mini(px,maxi(12,floori(px*w/maxf(1.0,extent))))
	while actual>12 and face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,actual).x>w:
		actual -= 1
	return actual


func line(s: String, p: Vector2, w: float, px: int, col: Color, bold := false, centre := false) -> void:
	if s.is_empty() or w<=0.0:
		return
	var face := HubFonts.face(bold)
	var actual := fitted_size(face,s,w-2.0,px)
	var width := face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,actual).x
	if width>w:
		# At the minimum readable height, keep long translated names whole.
		draw_set_transform(corner+p*scale_ui,0,Vector2(w/width,1.0)*scale_ui)
		draw_string(face,Vector2.ZERO,s,HORIZONTAL_ALIGNMENT_LEFT,-1,actual,col)
		draw_set_transform(corner,0,Vector2.ONE*scale_ui)
		return
	var at := p + Vector2(0.5*(w-width) if centre else 0.0,0.0)
	draw_string(face,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,actual,col)


func paragraph(s: String, p: Vector2, w: int, max_h: int, px: int, col: Color) -> void:
	var face := HubFonts.face()
	while px > 13 and face.get_multiline_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,w,px).y > max_h:
		px -= 1
	draw_multiline_string(face, p, s, HORIZONTAL_ALIGNMENT_LEFT, w, px, -1, col)


func button(id: int, r: Rect2, label: String, hot := false) -> void:
	buttons[id] = r
	var tint := MINT if _hover == id else GOLD
	draw_rect(r, tint if hot else SURFACE)
	draw_rect(r, tint if hot or id == _hover else Color("53637b"), false, 1.5)
	line(label, r.position+Vector2(10, r.size.y*0.5+7), r.size.x-20, 22, INK if hot else PAPER, true, true)


func seal(i: int, at: Vector2, radius: float) -> void:
	var done := bool(seals & (1<<i))
	var c: Color = TINT[i]
	draw_circle(at, radius, c.darkened(0.63) if done else Color("0a1020"))
	draw_arc(at, radius, 0, TAU, 36, c if done else Color("475470"), 1.8, true)
	var glyph := GlyphShapes.build(Grammar.school(SUBJECTS[i]).symbol)
	var bounds := Rect2(glyph[0],Vector2.ZERO)
	for point: Vector2 in glyph:
		bounds = bounds.expand(point)
	var k := radius * 1.21 / maxf(bounds.size.x, bounds.size.y)
	var pts := PackedVector2Array()
	for point: Vector2 in glyph:
		pts.append(at + (point - bounds.get_center()) * k)
	draw_polyline(pts, c if done else DIM, 2.8, true)
	if done:
		var badge := at + Vector2(radius*0.76, radius*0.64)
		draw_circle(badge, 9, MINT)
		draw_polyline(PackedVector2Array([badge+Vector2(-5,0),badge+Vector2(-1,4),badge+Vector2(5,-4)]), INK,2.5,true)


func leave(action := "", target := -1) -> void:
	if leaving:
		return
	leaving = true
	Sfx.ui("tick",0.26)
	finished.emit(action, target)


func hit(p: Vector2) -> int:
	if size != _last_size or scale_ui <= 0:
		return -1
	var local := (p - corner) / scale_ui
	for id: int in buttons:
		if (buttons[id] as Rect2).has_point(local):
			return id
	return -1


func confirm_key() -> String:
	return "A" if get_parent() is HubUI and (get_parent() as HubUI).pad else OS.get_keycode_string(KEY_ENTER)


func handle_input(ev: InputEvent) -> bool:
	if leaving:
		return true
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var key: Key = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
		if key in [KEY_ESCAPE,KEY_F4]:
			leave()
		else:
			key_press(key)
	elif ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_B:
		leave()
	elif ev is InputEventMouseMotion:
		var now := hit(ev.position)
		if now != _hover:
			_hover = now
			queue_redraw()
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var id := hit(ev.position)
		if id != -1:
			choose(id)
	return true


func key_press(_key: Key) -> void:
	pass


func choose(_id: int) -> void:
	pass
