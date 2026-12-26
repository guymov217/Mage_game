extends Control
## A read-only cue while the real pen, camera and combat clock keep running.
## Experimental. Installed only by the off-hand book trial.
const Volume := preload("res://scripts/ordan/book/held_volume.gd")
const Pages := preload("res://scripts/ordan/book/glance_pages.gd")
const Display := preload("res://art/fonts/Cinzel.ttf")
const Body := preload("res://art/fonts/AlegreyaSans-Bold.ttf")
const GOLD := Color("efc87a")
const PAPER := Color("f3deac")
const INK := Color("3c2031")
const DARK := Color("1c172ae8")
const COLOURS := {"fire":"f38541", "water":"64d1f2", "ice":"b0efff", "earth":"d79e60",
	"air":"85e4c3", "blades":"e2e1d4", "light":"fff396","telekinesis":"daa7f6",
	"lightning":"d4b2ff", "necromancy":"77e4ad","blood":"ff7684"}
const GUIDE := {"bolt":"Flick & let go", "beam":"Flick & hold", "wall":"Sweep across",
	"burst":"Let go", "nova":"Draw a ring", "rune":"Finish downward",
	"raise":"Finish upward", "imbue":"Pull inward"}
var showing := false
var pinned := false
var page := 0
var cards: Array = []
var volume: Node3D
var _trial: DuelMatch
var _input_hand: CasterInput
var _preset: Array
var _left := PackedVector2Array()
var _right := PackedVector2Array()
var _a := GOLD
var _b := GOLD
var _phase := 0.0
var _flip := 0.0
var _clock := 0.0
var _pad := false


func bind(m: DuelMatch, recipes: Array = []) -> void:
	name = "QuickBook"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_trial = m
	_input_hand = m.inputs[0]
	_preset = recipes.slice(0, Pages.LIMIT)
	volume = Volume.new()
	m.court.add_child(volume)
	volume.bind(m.wizard(0))
	_input_hand.stroke_started.connect(_started)
	_input_hand.ward_button.connect(_ward)
	m.casters[0].cast.connect(_fired)
	m.casters[0].hands_lost.connect(func(_w: Wizard): cancel())
	m.phase_changed.connect(func(p: String, _i: int):
		if p != "fight": cancel())
	_refresh()
	hide()


func _refresh() -> void:
	var old: Dictionary = cards[page] if page < cards.size() else {}
	cards = Pages.pages(_trial.casters[0]) if _preset.is_empty() else _preset
	page = 0
	for i in cards.size():
		if cards[i].a == old.get("a") and cards[i].b == old.get("b") and cards[i].form == old.get("form"):
			page = i
			break


func _ready_for_book() -> bool:
	return is_instance_valid(_trial) and _trial.phase == "fight" and not get_tree().paused and is_instance_valid(_input_hand) and _input_hand.wizard.f.alive


func show_book() -> void:
	if showing or not _ready_for_book() or _input_hand.drawing or _input_hand.ward_held() or _input_hand.charged():
		return
	_refresh()
	showing = true
	pinned = false
	_phase = 0.0
	_clock = 0.0
	show()
	_set_ink()
	volume.set_open(true)


func _set_ink() -> void:
	if cards.is_empty():
		return
	var card: Dictionary = cards[page]
	_left = GlyphBank.canonical_path(card.a)
	_right = GlyphBank.canonical_path(card.b) if card.b != "" else PackedVector2Array()
	_a = Color(COLOURS.get(card.school_a, "efa365"))
	_b = Color(COLOURS.get(card.school_b, "b3d5fa"))
	volume.set_recipe(_left, _right, _a, _b)
	queue_redraw()


func step_page(direction: int) -> void:
	if not showing or cards.size() < 2:
		return
	page = posmod(page + direction, cards.size())
	_flip = 1.0
	_clock = 0.0
	_set_ink()
	volume.turn_page()


func release_book() -> void:
	if not showing:
		return
	showing = false
	pinned = not cards.is_empty()
	_flip = 0.0
	volume.set_open(false)
	visible = pinned
	queue_redraw()


func _started(_hand: int, _point: Vector3) -> void:
	release_book()


func _ward(down: bool) -> void:
	if down:
		release_book()


func cancel() -> void:
	pinned = false
	showing = false
	hide()
	if is_instance_valid(volume):
		volume.set_open(false)


func _exit_tree() -> void:
	if is_instance_valid(volume) and not volume.is_queued_for_deletion():
		volume.queue_free()


func cast_result(success: bool) -> void:
	if success:
		cancel()


func _fired(ev: CastEvent) -> void:
	if pinned and ev.spec != null:
		var card: Dictionary = cards[page]
		cast_result(ev.spec.subject == card.school_a and ev.spec.payload == card.school_b and ev.spec.form == card.form)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel()


func _input(e: InputEvent) -> void:
	if not _ready_for_book() or e.is_echo():
		return
	if e is InputEventKey and (e.physical_keycode == KEY_F or e.keycode == KEY_F):
		_pad = false
		if e.pressed:
			show_book()
		else:
			release_book()
	elif e is InputEventJoypadButton and e.button_index == JOY_BUTTON_LEFT_SHOULDER:
		_pad = true
		if e.pressed:
			show_book()
		else:
			release_book()
	elif (showing or pinned) and e is InputEventKey and e.keycode == KEY_ESCAPE and e.pressed:
		cancel()
	elif showing and e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
		step_page(1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	elif showing and e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_LEFT]:
		step_page(1 if e.button_index == JOY_BUTTON_DPAD_RIGHT else -1)
	else:
		return
	get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	if not visible:
		return
	if not _ready_for_book() or (showing and not volume.visible):
		cancel()
		return
	_phase = minf(1.0, _phase + dt * 8.0)
	_flip = maxf(0.0, _flip - dt * 6.0)
	_clock += dt
	queue_redraw()


func _diamond(p: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2.UP*r, p + Vector2.RIGHT*r, p + Vector2.DOWN*r, p + Vector2.LEFT*r]), col)


func _word(pos: Vector2, label: String, font: Font, px: int, ink: Color, room: float) -> void:
	while px > 12 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, room, px, ink)


func _trace(pts: PackedVector2Array, at: Vector2, span: float, color: Color, offset: float) -> void:
	if pts.size() < 2:
		return
	var bounds := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		bounds = bounds.expand(p)
	var path := PackedVector2Array()
	for p in pts:
		path.append(at + (p - bounds.get_center()) * span / maxf(0.01, maxf(bounds.size.x, bounds.size.y)))
	var width := 4.2 if showing else 3.1
	draw_polyline(path, Color(color, 0.53), width, true)
	var t := clampf((fmod(_clock, 2.05) - offset) / 0.68, 0, 1)
	var k := t * (path.size()-1)
	var cut := mini(floori(k),path.size()-2)
	var head := path[cut].lerp(path[cut+1], k-cut)
	var part := path.slice(0,cut+1)
	part.append(head)
	draw_polyline(part, color, width, true)
	draw_circle(path[0], width+1, GOLD if pinned else INK)
	if t>0 and t<1:
		draw_circle(head, width+3, Color(color,0.35))
		draw_circle(head, width, Color.WHITE)


func _draw() -> void:
	if not visible or not (pinned or showing):
		return
	var s := clampf(minf(size.x / 1450.0, size.y / 820.0),0.54,1.65)
	var w := 322.0 if showing else 222.0
	var h := 206.0 if showing else 108.0
	var pos := Vector2(size.x * 0.027 - (1.0-_phase)*40*s, size.y * 0.47 - h*s*0.5)
	draw_set_transform(pos,0, Vector2(s,s))
	var box:=Rect2(0,0,w,h)
	draw_rect(box.grow(4), Color("191320ba"))
	draw_rect(box, DARK)
	draw_rect(box,GOLD,false,1.5)
	_diamond(Vector2(w,0),4,GOLD)
	_diamond(Vector2(0,h),4,GOLD)
	if cards.is_empty():
		_word(Vector2(18,59),"Nothing bookmarked",Display,21,GOLD,w-34)
		_word(Vector2(18,99),"Land a spell to learn it.",Body,20,PAPER,w-34)
		return
	var c:Dictionary=cards[page]
	var form:String="Ray" if c.form=="beam" else String(c.form).capitalize()
	if showing:
		_word(Vector2(16,31),String(c.name),Display,21,PAPER,w-98)
		for i in cards.size():
			_diamond(Vector2(w-21-(cards.size()-1-i)*17,22),6 if i==page else 4,GOLD if i==page else Color("756050"))
		var paper:=Rect2(7,45,w-14,119)
		draw_rect(paper,PAPER)
		draw_rect(Rect2(7,45,6,119), Color("8e3936"))
		draw_rect(paper.grow(-5), Color("bd955e"),false,1.0)
		var ox := 12.0*_flip
		_trace(_left, Vector2(58+ox,100),60,_a.darkened(0.41),0)
		if not _right.is_empty():
			draw_line(Vector2(97,97),Vector2(124,97), INK,2.0,true)
			draw_polyline(PackedVector2Array([Vector2(118,92),Vector2(124,97),Vector2(118,102)]),INK,2.0,true)
			_word(Vector2(95,123),"pause",Body,14,INK,46)
			_trace(_right,Vector2(165+ox,100),60,_b.darkened(0.43),0.91)
		draw_line(Vector2(213,63),Vector2(213,147), Color("b38a5b"),1.0)
		_word(Vector2(220,98),form,Body,25,INK,85)
		_word(Vector2(220,123),String(GUIDE.get(c.form,"")).replace("Finish ",""),Body,16,INK,88)
		_word(Vector2(16,191),"D-pad   Turn page       Release   Keep" if _pad else "Scroll to turn      Let go of F to pin",Body,17,GOLD,w-28)
	else:
		_word(Vector2(13,23),String(c.name),Body,18,PAPER,w-22)
		_trace(_left,Vector2(39,65),44,_a,0)
		if not _right.is_empty():
			_word(Vector2(69,72),"+",Body,18,GOLD,15)
			_trace(_right,Vector2(109,65),44,_b,0.91)
		_word(Vector2(149,59),form,Body,20,GOLD,69)
		_word(Vector2(149,78),"Hold" if form=="Ray" else ("Let go" if form=="Bolt" else "Across" if form=="Wall" else ""),Body,15,PAPER,69)
