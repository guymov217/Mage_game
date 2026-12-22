class_name TitleScreen
extends Node
## The title (docs/style/title_and_maker.md 1, 2): the real academy (AcademyHub, no player wizard) seen by a slow title
## camera in three shots (a 42 s loop), the carved ORDAN logo over it (TitleLogo), and three words: Continue (Start on
## the first run), Settings, Quit. Nothing else on the screen: no panel, no version, no "press any key".
## On the first run the language pick comes first: the 16 languages, each in its own script, over the dimmed academy.
## Keyboard (arrows / W S, Enter / Space), gamepad (d-pad / stick, A) and mouse (hover, click) all work; the focus is the
## game's one focus language, a brass underline that grows from the word's centre and a small brass diamond.
## AcademySession owns it (its `overlay`): HubInput hands it every key and button (handle_input); the mouse goes to the
## Controls themselves.

signal chosen(id: String)                 # "start", "continue", "settings", "quit"
signal language_chosen(code: String)

const PARCH := Color(0.91, 0.86, 0.75)    # #e8dcc0
const BRASS := Color(0.79, 0.64, 0.29)    # #c9a24a
const NIGHT := Color(0.078, 0.102, 0.18)  # #141a2e
const LATIN := ["en", "es", "es_419", "pt_BR", "de", "fr", "pl", "tr", "it"]
const CINZEL := "res://art/fonts/Cinzel.ttf"

## The three shots (plan metres, height above the court): [from_a, from_b, aim_a, aim_b]; aims are [plan x, y, h].
const SHOTS := [
	[Vector3(0, -6.0, 4.5), Vector3(0, 0.0, 3.0), Vector3(0, 25.0, 4.2), Vector3(0, 25.0, 3.4)],
	[Vector3(-9.0, 4.0, 1.7), Vector3(-4.0, 4.0, 1.7), Vector3(-4.5, 6.5, 2.6), Vector3(12.5, 0.5, 3.0)],
	[Vector3(2.0, 12.0, 2.2), Vector3(1.2, 13.0, 2.4), Vector3(-22.0, 56.0, 9.0), Vector3(-22.0, 56.0, 28.0)],
]

var session: Node
var hub: AcademyHub
var headless := true
var first_run := false
var mode := "title"                       # "language", "title", "settings" (the pause pages over it), "gone"
var cam: Camera3D
var logo: TitleLogo
var layer: CanvasLayer
var root: Control
var dip: ColorRect
var items: Array = []                     # [id, Control]
var focus := 0
var langs: Array = []                     # [code, Control]
var lang_focus := 0
var t := 0.0
var _pad_repeat := 0.0
var _lang_cols := 4
var _still := false
var _underline: Tween


static func make(session_: Node, hub_: AcademyHub, first_run_: bool, language_first: bool) -> TitleScreen:
	var ts := TitleScreen.new()
	ts.name = "TitleScreen"
	ts.session = session_
	ts.hub = hub_
	ts.first_run = first_run_
	ts.headless = DisplayServer.get_name() == "headless"
	ts.mode = "language" if language_first else "title"
	session_.add_child(ts)
	return ts


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cam = Camera3D.new()
	cam.name = "TitleCam"
	cam.fov = Tuning.f("title.fov_deg")
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.far = 400.0
	hub.add_child(cam)
	cam.current = true
	_place_cam(0.0)
	logo = TitleLogo.make(cam)
	layer = CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	_build()
	add_to_group(&"ordan_motion_preferences")
	var prefs: Variant = Save.get_value("settings", {})
	if prefs is Dictionary:
		set_motion_preference(str(prefs.get("camera_motion", "normal")))
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if mode == "title" and not _still:
		logo.reveal()


## Hold the current view through Settings and the language grid. A switch during a cut
## must not leave the words behind a dimming veil or replay that dip when motion returns.
func set_motion_preference(choice: String) -> void:
	var still := choice in ["reduced", "off"]
	if still == _still:
		return
	_still = still
	if _still:
		dip.color.a = 0.0
		logo.skip_reveal()
		_show_focus(false)
	else:
		var per := Tuning.f("title.loop_s") / float(SHOTS.size())
		var half := Tuning.f("title.dip_s") * 0.5
		var elapsed := fposmod(t, per)
		t += clampf(elapsed, half, per - half) - elapsed


func vsize() -> Vector2:
	return get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1600, 900)


func k() -> float:
	return vsize().y / 900.0


## The whole screen again (a language change, a resize).
func _build() -> void:
	if root != null:
		root.queue_free()
	var vs := vsize()
	root = Control.new()
	root.size = vs
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	dip = ColorRect.new()
	dip.color = Color(0, 0, 0, 0)
	dip.size = vs
	dip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dip)
	items.clear()
	langs.clear()
	logo.fit(cam, vs)
	logo.visible = mode != "language"
	if mode == "language":
		_build_languages(vs)
	elif mode == "title" or mode == "settings":
		_build_menu(vs)


# ================================================================================================ the menu (2.3)

func menu_ids() -> Array:
	return ["start" if first_run else "continue", "settings", "quit"]


func _label_for(id: String) -> String:
	return {"start": "Start", "continue": "Continue", "settings": "Settings", "quit": "Quit"}[id]


## The menu's face: Cinzel bold for the Latin-script languages (when it has every letter), else the language's own.
func menu_font(text: String) -> Font:
	var code := Loc.code()
	if LATIN.has(code) and ResourceLoader.exists(CINZEL):
		var fv := FontVariation.new()
		fv.base_font = load(CINZEL)
		fv.variation_embolden = 0.6
		fv.spacing_glyph = int(2.0 * k())
		if HubFonts.covers(fv, text):
			return fv
	return HubFonts.face(true, code)


func menu_px() -> int:
	return int(maxf(Tuning.f("title.menu_px") * k(), Tuning.f("title.menu_min_px")))


func _build_menu(vs: Vector2) -> void:
	var ids := menu_ids()
	var gap := Tuning.f("title.menu_gap_px") * k()
	var cy := vs.y * Tuning.f("title.menu_y_k")
	# A soft pool of shade behind the words (no edge, never a panel: title_and_maker.md 2.3): the court's brass inlay
	# and the lamps run under them in every shot, and the words stay the brightest thing there.
	var pool := TextureRect.new()
	pool.name = "MenuShade"
	var g := Gradient.new()
	g.set_color(0, Color(NIGHT, Tuning.f("title.menu_shade_a")))
	g.set_color(1, Color(NIGHT, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 256
	gt.height = 128
	pool.texture = gt
	pool.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pool.stretch_mode = TextureRect.STRETCH_SCALE
	pool.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pool.size = Vector2(Tuning.f("title.menu_shade_w_px"), gap * float(ids.size()) * 1.7) * Vector2(k(), 1.0)
	pool.position = Vector2(vs.x * 0.5 - pool.size.x * 0.5, cy - pool.size.y * 0.5)
	root.add_child(pool)
	for i in ids.size():
		var id: String = ids[i]
		var text := Loc.t(_label_for(id))
		var item := Control.new()
		item.name = "Item_" + id
		item.mouse_filter = Control.MOUSE_FILTER_STOP
		var l := Label.new()
		l.text = text
		l.add_theme_font_override("font", menu_font(text))
		l.add_theme_font_size_override("font_size", HubFonts.size_for(menu_px(), Loc.code()))
		l.add_theme_color_override("font_color", PARCH)
		l.add_theme_color_override("font_shadow_color", Color(NIGHT, 0.6))
		l.add_theme_constant_override("shadow_offset_y", int(2 * k()))
		l.add_theme_constant_override("shadow_offset_x", 0)
		# (A soft dark edge: the words read over any shot, the court's brass inlay and the lamps included.)
		l.add_theme_color_override("font_outline_color", Color(NIGHT, Tuning.f("title.menu_outline_a")))
		l.add_theme_constant_override("outline_size", int(Tuning.f("title.menu_outline_px") * k()))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(l)
		var line := ColorRect.new()
		line.color = Color(BRASS, 0.9)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(line)
		var dia := Polygon2D.new()
		var r := 5.0 * k()
		dia.polygon = PackedVector2Array([Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0)])
		dia.color = BRASS
		item.add_child(dia)
		root.add_child(item)
		var sz := l.get_minimum_size()
		item.size = sz + Vector2(0, 8.0 * k())
		item.position = Vector2(vs.x * 0.5 - sz.x * 0.5, cy + (float(i) - 1.0) * gap - sz.y * 0.5)
		line.size = Vector2(0, maxf(2.0, 2.0 * k()))
		line.position = Vector2(sz.x * 0.5, sz.y + 2.0 * k())
		dia.position = Vector2(-10.0 * k() - r, sz.y * 0.55)
		var idx := i
		item.mouse_entered.connect(func() -> void: set_focus(idx))
		item.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				confirm())
		items.append([id, item])
	_show_focus(false)


func set_focus(i: int, sound := true) -> void:
	if items.is_empty():
		return
	i = clampi(i, 0, items.size() - 1)
	if i == focus:
		return
	focus = i
	if sound:
		Sfx.ui("tick", 0.25)
	_show_focus(true)


func _show_focus(animate: bool) -> void:
	# Rapid navigation can leave an old underline growing under the wrong choice.
	if _underline != null and _underline.is_valid():
		_underline.kill()
	for i in items.size():
		var item: Control = items[i][1]
		var l: Label = item.get_child(0)
		var line: ColorRect = item.get_child(1)
		var dia: Polygon2D = item.get_child(2)
		var on := i == focus and mode == "title"
		l.modulate.a = 1.0 if on else 0.7
		dia.visible = on
		var w := l.get_minimum_size().x
		var target_w := w if on else 0.0
		if animate and on and not _still:
			line.size.x = 0.0
			line.position.x = w * 0.5
			_underline = line.create_tween().set_parallel(true)
			_underline.tween_property(line, "size:x", target_w, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_underline.tween_property(line, "position:x", 0.0, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			line.size.x = target_w
			line.position.x = (w - target_w) * 0.5


func focused_id() -> String:
	if mode == "language":
		return String(langs[lang_focus][0]) if not langs.is_empty() else ""
	return String(items[focus][0]) if not items.is_empty() else ""


func confirm() -> void:
	if mode == "language":
		if langs.is_empty():
			return
		Sfx.ui("thump", 0.35)
		var code := String(langs[lang_focus][0])
		language_chosen.emit(code)
		return
	if mode != "title" or items.is_empty():
		return
	Sfx.ui("thump", 0.35)
	logo.skip_reveal()
	chosen.emit(String(items[focus][0]))


## Back from the Settings pages (AcademySession): the logo up again, the menu focused.
func settings_closed() -> void:
	mode = "title"
	logo.dim(1.0)
	_build()


func settings_opened() -> void:
	mode = "settings"
	logo.dim(0.3)
	_show_focus(false)


## The language was set: the title in it (from the language pick: the logo's reveal now).
func show_title() -> void:
	mode = "title"
	_build()
	if not _still:
		logo.reveal()


# ================================================================================================ the language pick (1.2)

## The language to focus first: the save's, else the system's (Loc.resolve), else English.
func prefocus_code() -> String:
	var pick := "auto"
	var st = Save.get_value("settings", {})
	if st is Dictionary:
		pick = str(st.get("language", "auto"))
	return Loc.resolve(pick)


func _build_languages(vs: Vector2) -> void:
	var scrim := ColorRect.new()
	scrim.color = Color(NIGHT, Tuning.f("title.scrim"))
	scrim.size = vs
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(scrim)
	var cw := Tuning.f("title.lang_cell_w_px") * k()
	var ch := Tuning.f("title.lang_cell_h_px") * k()
	_lang_cols = 4 if vs.x >= 1280.0 else 2
	var gap := 12.0 * k()
	cw = minf(cw, (vs.x * 0.86 - gap * float(_lang_cols - 1)) / float(_lang_cols))
	var rows := int(ceil(16.0 / float(_lang_cols)))
	var gw := cw * float(_lang_cols) + gap * float(_lang_cols - 1)
	var gh := ch * float(rows) + gap * float(rows - 1)
	var origin := Vector2((vs.x - gw) * 0.5, (vs.y - gh) * 0.5 + 40.0 * k())
	# The academy mark above the list (no words: no language is known yet).
	var mark := Control.new()
	mark.size = Vector2(64, 64) * k()
	mark.position = Vector2(vs.x * 0.5 - 32.0 * k(), origin.y - 100.0 * k())
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.draw.connect(func() -> void: _draw_mark(mark))
	root.add_child(mark)
	var want := prefocus_code()
	for i in Loc.LANGS.size():
		var code := String(Loc.LANGS[i][0])
		var cell := Control.new()
		cell.name = "Lang_" + code
		cell.size = Vector2(cw, ch)
		cell.position = origin + Vector2(float(i % _lang_cols) * (cw + gap), float(i / _lang_cols) * (ch + gap))
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		var l := Label.new()
		l.text = String(Loc.LANGS[i][1])
		l.add_theme_font_override("font", HubFonts.face(false, code))
		l.add_theme_font_size_override("font_size", HubFonts.size_for(Tuning.f("title.lang_px") * k(), code))
		l.add_theme_color_override("font_color", PARCH)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size = Vector2(cw, ch)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(l)
		var line := ColorRect.new()
		line.color = Color(BRASS, 0.9)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(line)
		root.add_child(cell)
		var idx := i
		cell.mouse_entered.connect(func() -> void: _set_lang_focus(idx))
		cell.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				confirm())
		langs.append([code, cell])
		if code == want:
			lang_focus = i
	_show_lang_focus()


func _draw_mark(c: Control) -> void:
	var s := c.size.x
	var ctr := Vector2(s * 0.5, s * 0.6)
	c.draw_arc(ctr, s * 0.3, 0.0, TAU, 48, Color(BRASS, 0.9), maxf(2.0, s * 0.06), true)
	c.draw_line(ctr + Vector2(0, -s * 0.3), ctr + Vector2(0, -s * 0.58), Color(BRASS, 0.9), maxf(2.0, s * 0.06), true)
	var d := s * 0.07
	var top := ctr + Vector2(0, -s * 0.6)
	c.draw_colored_polygon(PackedVector2Array([top + Vector2(0, -d), top + Vector2(d, 0), top + Vector2(0, d), top + Vector2(-d, 0)]), BRASS)


func _set_lang_focus(i: int, sound := true) -> void:
	i = clampi(i, 0, langs.size() - 1)
	if i == lang_focus:
		return
	lang_focus = i
	if sound:
		Sfx.ui("tick", 0.25)
	_show_lang_focus()


func _show_lang_focus() -> void:
	for i in langs.size():
		var cell: Control = langs[i][1]
		var l: Label = cell.get_child(0)
		var line: ColorRect = cell.get_child(1)
		var on := i == lang_focus
		l.modulate.a = 1.0 if on else 0.7
		var w := l.get_minimum_size().x
		line.visible = on
		line.size = Vector2(w, maxf(2.0, 2.0 * k()))
		line.position = Vector2((cell.size.x - w) * 0.5, cell.size.y * 0.5 + l.get_minimum_size().y * 0.5 + 2.0 * k())


# ================================================================================================ input

## Keys and buttons (HubInput hands them here while the title is up). True when used.
func handle_input(ev: InputEvent) -> bool:
	if mode == "gone" or mode == "settings":
		return false
	var dir := Vector2i.ZERO
	var ok := false
	if ev is InputEventKey and (ev as InputEventKey).pressed:
		var kc := (ev as InputEventKey).keycode
		match kc:
			KEY_UP, KEY_W:
				dir.y = -1
			KEY_DOWN, KEY_S:
				dir.y = 1
			KEY_LEFT, KEY_A:
				dir.x = -1
			KEY_RIGHT, KEY_D:
				dir.x = 1
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				ok = not (ev as InputEventKey).echo
	elif ev is InputEventJoypadButton and (ev as InputEventJoypadButton).pressed:
		match (ev as InputEventJoypadButton).button_index:
			JOY_BUTTON_DPAD_UP:
				dir.y = -1
			JOY_BUTTON_DPAD_DOWN:
				dir.y = 1
			JOY_BUTTON_DPAD_LEFT:
				dir.x = -1
			JOY_BUTTON_DPAD_RIGHT:
				dir.x = 1
			JOY_BUTTON_A:
				ok = true
	elif ev is InputEventJoypadMotion:
		var m := ev as InputEventJoypadMotion
		if absf(m.axis_value) > 0.6 and _pad_repeat <= 0.0:
			if m.axis == JOY_AXIS_LEFT_Y:
				dir.y = signi(int(signf(m.axis_value)))
			elif m.axis == JOY_AXIS_LEFT_X:
				dir.x = signi(int(signf(m.axis_value)))
			_pad_repeat = 0.35
		elif absf(m.axis_value) < 0.3:
			_pad_repeat = 0.0
	if dir == Vector2i.ZERO and not ok:
		return ev is InputEventKey or ev is InputEventJoypadButton
	if logo != null and mode == "title" and logo.reveal_t >= 0.0 and logo.reveal_t < Tuning.f("title.logo_reveal_s"):
		logo.skip_reveal()
	if ok:
		confirm()
	elif mode == "language":
		var i := lang_focus
		if dir.y != 0:
			i += dir.y * _lang_cols
		else:
			i += dir.x
		if i >= 0 and i < langs.size():
			_set_lang_focus(i)
	elif mode == "title" and dir.y != 0:
		set_focus(focus + dir.y)
	return true


# ================================================================================================ the camera (2.1)

func _place_cam(time: float) -> void:
	if cam == null:
		return
	var loop := Tuning.f("title.loop_s")
	var per := loop / float(SHOTS.size())
	var tt := fposmod(time, loop)
	var i := mini(int(tt / per), SHOTS.size() - 1)
	var u := (tt - per * float(i)) / per
	var s := u * u * (3.0 - 2.0 * u)
	var shot: Array = SHOTS[i]
	var a: Vector3 = shot[0]
	var b: Vector3 = shot[1]
	var fa: Vector3 = shot[2]
	var fb: Vector3 = shot[3]
	var from := a.lerp(b, s)
	var aim := fa.lerp(fb, s)
	var p := HubKit.at(from.x, from.y, from.z)
	var q := HubKit.at(aim.x, aim.y, aim.z)
	cam.global_position = p
	cam.look_at(q, Vector3.UP)
	# The dip between two shots (0.8 s, to 30 %).
	if dip != null:
		var half := Tuning.f("title.dip_s") * 0.5
		var to_cut := minf(absf(tt - per * float(i)), absf(per * float(i + 1) - tt))
		var d := clampf(1.0 - to_cut / half, 0.0, 1.0)
		dip.color.a = d * (1.0 - Tuning.f("title.dip_k"))


func _process(dt: float) -> void:
	_pad_repeat = maxf(0.0, _pad_repeat - dt)
	if not _still:
		t += dt
		_place_cam(t)
	if root != null and root.size != vsize():
		_build()


## Away (Continue / Start): its nodes freed; the academy stays.
func close() -> void:
	mode = "gone"
	if cam != null and is_instance_valid(cam):
		cam.current = false
		cam.queue_free()
	queue_free()
