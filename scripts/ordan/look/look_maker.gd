class_name LookMaker
extends Node
## The wizard maker (docs/style/title_and_maker.md 5): one panel, two places. The first run opens it before the academy
## (Done only, and the line "You can change your look at any time in the Robing Room."); the robing room's mirror opens
## it later (Apply and Cancel). The preview is the player's own wizard, the real Wizard (Fighter, FineBody, FineHead,
## WizardHat, the cloth layer) rebuilt from the look on the robing dais (AcademyHub "maker" arrival): what he sees is
## what the foe sees. The panel is the parchment column of the pause overlay (B8) in the left third; the right two
## thirds are the 3D view, nothing drawn over it.
## AcademySession owns it (its `overlay`): HubInput hands it every key, button and the view's drag (handle_input); the
## chips, arrows and buttons take the mouse themselves.

signal applied(look: Dictionary)
signal cancelled
signal built                                 # the preview wizard was rebuilt (tests, probes)

const PARCH := Color(0.91, 0.86, 0.75)       # #e8dcc0
const INK := Color(0.16, 0.12, 0.09)
const BRASS := Color(0.79, 0.64, 0.29)
const SCRIM := Color(0.04, 0.05, 0.09, 0.55)

## [id, label, rows [key, label]] (5.1, 5.4): the catalogue v1's sections (Items waits for the accessories).
const SECTIONS := [
	["body", "Body", [["frame", "Frame"], ["skin", "Skin"]]],
	["face", "Face", [["face", "Face"], ["iris", "Eye colour"]]],
	["hair", "Hair", [["hair_c", "Hair colour"], ["beard_c", "Beard colour"]]],
	["robe", "Robe", [["robe", "Robe"], ["trim", "Trim"], ["lining", "Lining"], ["sash", "Sash"], ["boots", "Boots"]]],
	["hat", "Hat", [["hat", "Hat"], ["felt", "Hat colour"], ["band", "Band colour"]]],
	["wand", "Wand", [["wood", "Wood"]]],
	["name", "Name", [["name", "Name"]]],
]
## The camera's framing per section (5.2): full body, head and shoulders, the face, the wand hand.
const FRAMING := {"body": "full", "face": "face", "hair": "head", "robe": "full", "hat": "head", "wand": "wand", "name": "full"}
const AIM_H := {"full": 1.02, "head": 1.62, "face": 1.66, "wand": 1.05}

var session: Node
var hub: AcademyHub
var first_run := false
var headless := true
## The seeds of Randomise from the count alone, as headless (a film drawn in windows gets the same looks in each).
var fixed_seeds := false
var look := {}
var opened_with := {}
var undo_stack: Array = []
var sec := 0
var row := 0                                 # a section row, then the presets row, then the buttons row
var btn := 0
var preset_i := 0
var asking := false                          # "Leave without applying?" is up
var ask_yes := false
var built_key := ""
var _rebuild_t := -1.0
var _rand_n := 0

# the view
var cam: Camera3D
var yaw := 0.0                               # the camera's angle around him (0: in front)
var zoom := 1.0
var _framing := "full"
var _aim := Vector3.ZERO
var _half := 1.2
var _dist := 3.2
var _idle_t := 0.0
var _drag := false
var _exclude: Array = []

# the panel
var layer: CanvasLayer
var root: Control
var panel_w := 480.0
var panel_x := 0.0
var row_nodes: Array = []                    # [kind, Control(underline holder), key]
var buttons: Array = []                      # [id, Button]
var name_edit: LineEdit
var name_typed := false                      # the player wrote the name himself here (Randomise keeps it)
var ask_box: Control


static func make(session_: Node, hub_: AcademyHub, look_: Dictionary, first_run_: bool) -> LookMaker:
	var m := LookMaker.new()
	m.name = "LookMaker"
	m.session = session_
	m.hub = hub_
	m.first_run = first_run_
	m.headless = DisplayServer.get_name() == "headless"
	m.look = LookData.clean(look_) if not look_.is_empty() else LookData.default_look()
	m.opened_with = m.look.duplicate(true)
	session_.add_child(m)
	return m


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var pid := LookData.preset_ids()
	for i in pid.size():
		if LookData.build_key(LookData.preset(String(pid[i]))) == LookData.build_key(look):
			preset_i = i
	rebuild_now()
	cam = Camera3D.new()
	cam.name = "MakerCam"
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.near = 0.05
	hub.add_child(cam)
	cam.current = true
	layer = CanvasLayer.new()
	layer.layer = 16
	add_child(layer)
	_build()
	_frame(true)
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func k() -> float:
	return vsize().y / 900.0


func vsize() -> Vector2:
	return get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1600, 900)


func section_id() -> String:
	return String(SECTIONS[sec][0])


func rows() -> Array:
	return SECTIONS[sec][2]


## The focused row's kind: "key" (a section row), "preset", "buttons".
func row_kind() -> String:
	if row < rows().size():
		return "key"
	return "preset" if row == rows().size() else "buttons"


func row_key() -> String:
	return String(rows()[row][0]) if row < rows().size() else ""


func button_ids() -> Array:
	return ["randomise", "undo", "done"] if first_run else ["randomise", "undo", "apply", "cancel"]


static func button_label(id: String) -> String:
	return {"randomise": "Randomise", "undo": "Undo", "apply": "Apply", "cancel": "Cancel", "done": "Done"}[id]


## True when the look differs from the one the maker opened with.
func changed() -> bool:
	return LookData.build_key(look) != LookData.build_key(opened_with) or String(look.name) != String(opened_with.name)


# ================================================================================================ the look

## The values a row offers (trims filtered by the house pairs: the panel never shows a forbidden pair).
func values(key: String) -> Array:
	if key == "trim":
		return LookData.trims_for(String(look.robe))
	return LookData.options(key)


## One change: undo kept, the look cleaned (house pairs), the preview rebuilt after a short wait (the last wins).
func set_key(key: String, id: Variant) -> void:
	var next := look.duplicate(true)
	next[key] = id
	# (a generated name follows the face: a woman's face, a woman's name; one the player typed is his own)
	if key == "face" and not name_typed and LookData.generated_name(String(look.name)) \
			and LookData.womans_face(String(id)) != LookData.womans_face(String(look.get("face", ""))):
		next["name"] = LookData.random_name(hash([String(look.name), String(id)]), LookData.womans_face(String(id)))
	next = LookData.clean(next)
	if next == look:
		return
	_push_undo()
	var shape := LookData.SHAPES.has(key)
	look = next
	if key != "name":
		_rebuild_t = Tuning.f("maker.rebuild_s")
	_sound("shape" if shape else "colour")
	_refresh()


func step(key: String, d: int) -> void:
	var vs := values(key)
	if vs.is_empty():
		return
	var i := vs.find(look.get(key, ""))
	i = posmod((i if i >= 0 else 0) + d, vs.size())
	set_key(key, vs[i])


func randomise() -> void:
	_push_undo()
	_rand_n += 1
	var seed_ := hash([Time.get_ticks_usec(), _rand_n]) if not (headless or fixed_seeds) else 7919 * _rand_n + hash(String(look.name))
	# (a name the player typed is kept; a generated one is drawn anew with the rest of him)
	var keep := String(look.name) if (name_typed or not LookData.generated_name(String(look.name))) else ""
	look = LookData.random(seed_, keep)
	if name_edit != null and is_instance_valid(name_edit):
		name_edit.text = String(look.name)
	_rebuild_t = Tuning.f("maker.rebuild_s")
	_sound("random")
	_refresh()


func apply_preset(i: int) -> void:
	var ids := LookData.preset_ids()
	preset_i = posmod(i, ids.size())
	_push_undo()
	look = LookData.preset(String(ids[preset_i]), String(look.name))
	_rebuild_t = Tuning.f("maker.rebuild_s")
	_sound("shape")
	_refresh()


func undo_last() -> void:
	if undo_stack.is_empty():
		return
	look = undo_stack.pop_back()
	_rebuild_t = Tuning.f("maker.rebuild_s")
	_sound("shape")
	_refresh()


func _push_undo() -> void:
	undo_stack.append(look.duplicate(true))
	while undo_stack.size() > Tuning.i("maker.undo_max"):
		undo_stack.pop_front()


## The preview wizard in the current look, now (no wait). Nothing when he already wears it.
func rebuild_now() -> void:
	_rebuild_t = -1.0
	var key := LookData.build_key(look)
	if key == built_key and hub.wizard != null and is_instance_valid(hub.wizard):
		return
	hub.respawn_player(look, "maker", false)
	built_key = key
	# (The wand's school light would tint the robe: his colours are judged in the room's own light, 5.2.)
	if hub.wizard != null:
		hub.wizard.tip_light_off = true
	_exclude.clear()
	if hub.wizard != null:
		_collect(hub.wizard)
	built.emit()


func _collect(n: Node) -> void:
	if n is CollisionObject3D:
		_exclude.append((n as CollisionObject3D).get_rid())
	for c in n.get_children():
		_collect(c)


func _sound(kind: String) -> void:
	match kind:
		"colour":
			Sfx.ui("tick", 0.18)
		"shape":
			Sfx.ui("thump", 0.22)
		"random":
			Sfx.ui("slash", 0.12)
		"ok":
			Sfx.ui("thump", 0.35)
		"back":
			Sfx.ui("tick", 0.3)


# ================================================================================================ apply, cancel, done (5.6)

## Apply / Done: the look as it is (name committed), the preview him already.
func apply() -> void:
	if name_edit != null:
		_commit_name()
	rebuild_now()
	_sound("ok")
	var out := LookData.clean(look)
	close()
	applied.emit(out)


## Cancel: with unapplied changes, asks once ("Leave without applying?"); `force` leaves at once.
func cancel(force := false) -> void:
	if first_run:
		return
	if changed() and not force and not asking:
		_ask(true)
		return
	_sound("back")
	look = opened_with.duplicate(true)
	close()
	cancelled.emit()


func close() -> void:
	if hub != null and is_instance_valid(hub) and hub.wizard != null and is_instance_valid(hub.wizard):
		hub.wizard.tip_light_off = false
	if cam != null and is_instance_valid(cam):
		cam.current = false
		cam.queue_free()
	cam = null
	queue_free()


func _ask(on: bool) -> void:
	asking = on
	ask_yes = false
	if ask_box != null:
		ask_box.queue_free()
		ask_box = null
	if on:
		_build_ask()


# ================================================================================================ the panel (5.1)

func _build() -> void:
	if root != null:
		root.queue_free()
	var vs := vsize()
	var kk := k()
	panel_w = clampf(vs.x * Tuning.f("maker.panel_k"), Tuning.f("maker.panel_min_px") * kk, Tuning.f("maker.panel_max_px") * kk)
	panel_x = vs.x * Tuning.f("title.safe_k")
	root = Control.new()
	root.size = vs
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var scrim := ColorRect.new()
	scrim.color = SCRIM
	scrim.position = Vector2(0, 0)
	scrim.size = Vector2(panel_x * 2.0 + panel_w, vs.y)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(scrim)
	var bg := ColorRect.new()
	bg.color = Color(PARCH, 0.92)
	bg.position = Vector2(panel_x, vs.y * Tuning.f("title.safe_k"))
	bg.size = Vector2(panel_w, vs.y * (1.0 - 2.0 * Tuning.f("title.safe_k")))
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(bg)
	for sx in [panel_x, panel_x + panel_w]:
		var edge := ColorRect.new()
		edge.color = BRASS
		edge.position = Vector2(sx - 1.0, bg.position.y)
		edge.size = Vector2(maxf(1.0, 1.5 * kk), bg.size.y)
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(edge)
	var pad := 22.0 * kk
	var col := VBoxContainer.new()
	col.name = "Column"
	col.position = bg.position + Vector2(pad, pad)
	col.size = Vector2(panel_w - pad * 2.0, bg.size.y - pad * 2.0)
	col.add_theme_constant_override("separation", int(10 * kk))
	root.add_child(col)
	# The heading: the room's name (the first run too: it is the same room).
	col.add_child(_label("The Robing Room", Tuning.f("maker.tab_px") * 1.35, INK, true))
	# The section tabs.
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", int(14 * kk))
	tabs.add_theme_constant_override("v_separation", int(4 * kk))
	for i in SECTIONS.size():
		var tb := _flat_button(Loc.t(String(SECTIONS[i][1])), Tuning.f("maker.tab_px"), i == sec)
		tb.name = "Tab_" + String(SECTIONS[i][0])
		var idx := i
		tb.pressed.connect(func() -> void: set_section(idx))
		tabs.add_child(tb)
	col.add_child(tabs)
	col.add_child(_rule())
	# The rows (scrolling if a language makes them long).
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rows_box := VBoxContainer.new()
	rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows_box.add_theme_constant_override("separation", int(12 * kk))
	scroll.add_child(rows_box)
	col.add_child(scroll)
	row_nodes.clear()
	buttons.clear()
	name_edit = null
	for r: Array in rows():
		rows_box.add_child(_row(String(r[0]), String(r[1]), col.size.x))
	col.add_child(_rule())
	# Presets, then the buttons.
	col.add_child(_preset_row())
	var brow := HFlowContainer.new()
	brow.add_theme_constant_override("h_separation", int(18 * kk))
	for id: String in button_ids():
		var b := _flat_button(Loc.t(button_label(id)), Tuning.f("maker.row_px"), false, id == "apply" or id == "done")
		b.name = "Button_" + id
		var bid := id
		b.pressed.connect(func() -> void: press(bid))
		brow.add_child(b)
		buttons.append([id, b])
	var holder := VBoxContainer.new()
	holder.add_child(brow)
	if first_run:
		var note := _label("You can change your look at any time in the Robing Room.", Tuning.f("maker.row_px") * 0.8, Color(INK, 0.75), false, col.size.x)
		holder.add_child(note)
	row_nodes.append(["buttons", holder, ""])
	col.add_child(holder)
	_show_focus()
	if asking:
		_build_ask()


func _refresh() -> void:
	var keep_name := name_edit != null and name_edit.has_focus()
	_build()
	if keep_name and name_edit != null:
		name_edit.grab_focus()
		name_edit.caret_column = name_edit.text.length()


func set_section(i: int) -> void:
	if name_edit != null:
		_commit_name()
	sec = posmod(i, SECTIONS.size())
	row = 0
	_sound("back")
	_build()
	_frame(false)
	if row_kind() == "key" and row_key() == "name" and name_edit != null:
		name_edit.grab_focus()


func _label(text: String, px: float, color: Color, bold := false, width := 0.0) -> Label:
	var l := Label.new()
	l.text = Loc.t(text)
	l.add_theme_font_override("font", HubFonts.face(bold, Loc.code()))
	l.add_theme_font_size_override("font_size", HubFonts.size_for(px * k(), Loc.code()))
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if width > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(width, 0)
	return l


func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(BRASS, 0.6)
	r.custom_minimum_size = Vector2(0, maxf(1.0, 1.5 * k()))
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _flat_button(text: String, px: float, on: bool, bold := false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", HubFonts.face(bold or on, Loc.code()))
	b.add_theme_font_size_override("font_size", HubFonts.size_for(px * k(), Loc.code()))
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(st, Color(INK, 1.0 if on else 0.62))
	var none := StyleBoxEmpty.new()
	var line := StyleBoxFlat.new()
	line.bg_color = Color(0, 0, 0, 0)
	line.border_color = BRASS
	line.border_width_bottom = maxi(2, int(2.5 * k()))
	b.add_theme_stylebox_override("normal", line if on else none)
	b.add_theme_stylebox_override("hover", line)
	b.add_theme_stylebox_override("pressed", line)
	b.add_theme_stylebox_override("focus", none)
	return b


## A row: its label (the focus underline under it), then a stepper (shapes), a swatch grid (colours) or the name field.
func _row(key: String, label_: String, w: float) -> Control:
	var box := VBoxContainer.new()
	box.name = "Row_" + key
	box.add_theme_constant_override("separation", int(6 * k()))
	var head := _label(label_, Tuning.f("maker.row_px"), INK, true)
	box.add_child(head)
	var line := ColorRect.new()
	line.color = BRASS
	line.custom_minimum_size = Vector2(0, maxf(2.0, 2.0 * k()))
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line)
	if key == "name":
		name_edit = LineEdit.new()
		name_edit.name = "NameEdit"
		name_edit.text = String(look.name)
		name_edit.max_length = LookData.NAME_MAX
		name_edit.custom_minimum_size = Vector2(w, Tuning.f("maker.chip_px") * k())
		name_edit.add_theme_font_override("font", HubFonts.face(false, Loc.code()))
		name_edit.add_theme_font_size_override("font_size", HubFonts.size_for(Tuning.f("maker.row_px") * k(), Loc.code()))
		name_edit.add_theme_color_override("font_color", INK)
		name_edit.add_theme_color_override("caret_color", INK)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.35)
		sb.border_color = Color(INK, 0.5)
		sb.set_border_width_all(1)
		sb.content_margin_left = 8.0 * k()
		name_edit.add_theme_stylebox_override("normal", sb)
		name_edit.add_theme_stylebox_override("focus", sb)
		name_edit.text_submitted.connect(func(_t: String) -> void: _commit_name())
		name_edit.focus_exited.connect(_commit_name)
		box.add_child(name_edit)
	elif LookData.SHAPES.has(key):
		box.add_child(_stepper(Loc.t(LookData.label(key, String(look[key]))), func(d: int) -> void: step(key, d), w))
	else:
		var grid := HFlowContainer.new()
		grid.add_theme_constant_override("h_separation", int(6 * k()))
		grid.add_theme_constant_override("v_separation", int(6 * k()))
		for id: String in values(key):
			grid.add_child(_chip(key, id))
		box.add_child(grid)
	row_nodes.append(["key", box, key])
	return box


func _stepper(value: String, on_step: Callable, w: float) -> Control:
	var h := HBoxContainer.new()
	h.custom_minimum_size = Vector2(w, 0)
	var left := _flat_button("<", Tuning.f("maker.row_px") * 1.2, true, true)
	left.pressed.connect(func() -> void: on_step.call(-1))
	var mid := _label(value, Tuning.f("maker.row_px"), INK)
	mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.text = value
	var right := _flat_button(">", Tuning.f("maker.row_px") * 1.2, true, true)
	right.pressed.connect(func() -> void: on_step.call(1))
	h.add_child(left)
	h.add_child(mid)
	h.add_child(right)
	return h


## A swatch chip (no names on screen: 5.4): the colour, a 2 px dark inner border (the darkest robes read on
## parchment), a brass ring on the chosen one; a derived "" chip shows what it derives from with a pale slash.
func _chip(key: String, id: String) -> Control:
	var c := Control.new()
	c.name = "Chip_%s_%s" % [key, id if id != "" else "same"]
	var s := Tuning.f("maker.chip_px") * k()
	c.custom_minimum_size = Vector2(s, s)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var col := LookData.color(key, id, look)
	var on := String(look.get(key, "")) == id
	c.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, c.size)
		if on:
			c.draw_rect(r, BRASS)
			r = r.grow(-maxf(2.0, 3.0 * k()))
		c.draw_rect(r, Color(0.08, 0.06, 0.05))
		c.draw_rect(r.grow(-2.0), col)
		if id == "":
			c.draw_line(r.position + Vector2(r.size.x - 4.0, 4.0), r.position + Vector2(4.0, r.size.y - 4.0), Color(PARCH, 0.85), maxf(2.0, 2.0 * k()), true))
	c.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			set_key(key, id))
	return c


func _preset_row() -> Control:
	var box := VBoxContainer.new()
	box.name = "Row_presets"
	box.add_child(_label("Presets", Tuning.f("maker.row_px"), INK, true))
	var line := ColorRect.new()
	line.color = BRASS
	line.custom_minimum_size = Vector2(0, maxf(2.0, 2.0 * k()))
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line)
	var ids := LookData.preset_ids()
	box.add_child(_stepper(Loc.t(LookData.preset_label(String(ids[preset_i]))), func(d: int) -> void: apply_preset(preset_i + d), panel_w * 0.8))
	row_nodes.append(["preset", box, ""])
	return box


## The focus: the brass underline under the focused row's label (others dimmed); on the buttons row, the button.
func _show_focus() -> void:
	for i in row_nodes.size():
		var n: Array = row_nodes[i]
		var box: Control = n[1]
		var on := i == row and not asking
		box.modulate.a = 1.0 if on else 0.8
		if String(n[0]) != "buttons" and box.get_child_count() > 1:
			(box.get_child(1) as Control).modulate.a = 1.0 if on else 0.0
	for j in buttons.size():
		var b: Button = buttons[j][1]
		var on := row_kind() == "buttons" and j == btn and not asking
		b.add_theme_stylebox_override("normal", _underline() if on else StyleBoxEmpty.new())
		for st in ["font_color", "font_hover_color"]:
			b.add_theme_color_override(st, Color(INK, 1.0 if on else 0.7))


func _underline() -> StyleBoxFlat:
	var line := StyleBoxFlat.new()
	line.bg_color = Color(0, 0, 0, 0)
	line.border_color = BRASS
	line.border_width_bottom = maxi(2, int(2.5 * k()))
	return line


func _build_ask() -> void:
	var vs := vsize()
	ask_box = Control.new()
	ask_box.size = vs
	ask_box.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(ask_box)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.size = vs
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ask_box.add_child(dim)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(PARCH, 0.97)
	sb.border_color = BRASS
	sb.set_border_width_all(maxi(1, int(1.5 * k())))
	sb.set_content_margin_all(22.0 * k())
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", int(14 * k()))
	v.add_child(_label("Leave without applying?", Tuning.f("maker.row_px") * 1.1, INK, true))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", int(30 * k()))
	for it in [["yes", "Yes"], ["no", "No"]]:
		var on := (String(it[0]) == "yes") == ask_yes
		var b := _flat_button(Loc.t(String(it[1])), Tuning.f("maker.row_px"), on, on)
		var yes := String(it[0]) == "yes"
		b.pressed.connect(func() -> void: _answer(yes))
		h.add_child(b)
	v.add_child(h)
	p.add_child(v)
	ask_box.add_child(p)
	p.reset_size()
	p.position = (vs - p.get_combined_minimum_size()) * 0.5


func _answer(yes: bool) -> void:
	_ask(false)
	if yes:
		cancel(true)
	else:
		_show_focus()


func press(id: String) -> void:
	match id:
		"randomise":
			randomise()
		"undo":
			undo_last()
		"apply", "done":
			apply()
		"cancel":
			cancel()


func _commit_name() -> void:
	if name_edit == null or not is_instance_valid(name_edit):
		return
	var n := LookData.clean_name(name_edit.text)
	if n != String(look.name):
		_push_undo()
		look["name"] = n
		name_typed = true
	if name_edit.text != n and not name_edit.has_focus():
		name_edit.text = n


func _move_row(d: int) -> void:
	if name_edit != null and name_edit.has_focus():
		name_edit.release_focus()
	row = clampi(row + d, 0, rows().size() + 1)
	_sound("colour")
	_show_focus()
	if row_kind() == "key" and row_key() == "name" and name_edit != null:
		name_edit.grab_focus()


func _value(d: int) -> void:
	match row_kind():
		"key":
			if row_key() != "name":
				step(row_key(), d)
		"preset":
			apply_preset(preset_i + d)
		"buttons":
			btn = clampi(btn + d, 0, buttons.size() - 1)
			_sound("colour")
			_show_focus()


# ================================================================================================ input (5.3)

## Keys, buttons, the wheel and the view's drag (HubInput hands them here). True when used.
func handle_input(ev: InputEvent) -> bool:
	_idle_t = 0.0
	if asking:
		return _ask_input(ev)
	var typing := name_edit != null and is_instance_valid(name_edit) and name_edit.has_focus()
	if ev is InputEventKey:
		var e := ev as InputEventKey
		if not e.pressed:
			return not typing
		var kc := e.keycode
		if typing and not [KEY_UP, KEY_DOWN, KEY_ESCAPE, KEY_TAB, KEY_ENTER, KEY_KP_ENTER].has(kc):
			return false
		if (kc == KEY_ENTER or kc == KEY_KP_ENTER) and e.ctrl_pressed:
			apply()
			return true
		if kc == KEY_Z and e.ctrl_pressed:
			undo_last()
			return true
		match kc:
			KEY_ESCAPE:
				if typing:
					name_edit.release_focus()
				else:
					cancel()
			KEY_TAB:
				set_section(sec + (-1 if e.shift_pressed else 1))
			KEY_Q:
				set_section(sec - 1)
			KEY_E:
				set_section(sec + 1)
			KEY_UP, KEY_W:
				_move_row(-1)
			KEY_DOWN, KEY_S:
				_move_row(1)
			KEY_LEFT, KEY_A:
				_value(-1)
			KEY_RIGHT, KEY_D:
				_value(1)
			KEY_R:
				randomise()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if typing:
					_commit_name()
					_move_row(1)
				elif row_kind() == "buttons":
					press(String(buttons[btn][0]))
		return true
	if ev is InputEventJoypadButton:
		var b := ev as InputEventJoypadButton
		if not b.pressed:
			return true
		match b.button_index:
			JOY_BUTTON_LEFT_SHOULDER:
				set_section(sec - 1)
			JOY_BUTTON_RIGHT_SHOULDER:
				set_section(sec + 1)
			JOY_BUTTON_DPAD_UP:
				_move_row(-1)
			JOY_BUTTON_DPAD_DOWN:
				_move_row(1)
			JOY_BUTTON_DPAD_LEFT:
				_value(-1)
			JOY_BUTTON_DPAD_RIGHT:
				_value(1)
			JOY_BUTTON_X:
				undo_last()
			JOY_BUTTON_RIGHT_STICK:
				randomise()
			JOY_BUTTON_START:
				apply()
			JOY_BUTTON_A:
				if row_kind() == "buttons":
					press(String(buttons[btn][0]))
			JOY_BUTTON_B:
				cancel()
		return true
	if ev is InputEventJoypadMotion:
		return true
	if ev is InputEventMouseButton:
		var m := ev as InputEventMouseButton
		var in_view := m.position.x > panel_x + panel_w + 8.0
		if m.button_index == MOUSE_BUTTON_WHEEL_UP and m.pressed and in_view:
			zoom = clampf(zoom * Tuning.f("maker.wheel_k"), Tuning.f("maker.zoom_min"), Tuning.f("maker.zoom_max"))
			return true
		if m.button_index == MOUSE_BUTTON_WHEEL_DOWN and m.pressed and in_view:
			zoom = clampf(zoom / Tuning.f("maker.wheel_k"), Tuning.f("maker.zoom_min"), Tuning.f("maker.zoom_max"))
			return true
		if m.button_index == MOUSE_BUTTON_LEFT:
			if m.pressed and in_view:
				_drag = true
				return true
			if not m.pressed and _drag:
				_drag = false
				return true
		return false
	if ev is InputEventMouseMotion and _drag:
		yaw -= (ev as InputEventMouseMotion).relative.x * Tuning.f("maker.drag_rad_px")
		return true
	return false


func _ask_input(ev: InputEvent) -> bool:
	if ev is InputEventKey and (ev as InputEventKey).pressed:
		match (ev as InputEventKey).keycode:
			KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D, KEY_TAB:
				ask_yes = not ask_yes
				_build_ask_again()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_answer(ask_yes)
			KEY_ESCAPE:
				_answer(false)
		return true
	if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).pressed:
		match (ev as InputEventJoypadButton).button_index:
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
				ask_yes = not ask_yes
				_build_ask_again()
			JOY_BUTTON_A:
				_answer(ask_yes)
			JOY_BUTTON_B:
				_answer(false)
		return true
	return ev is InputEventKey or ev is InputEventJoypadButton


func _build_ask_again() -> void:
	if ask_box != null:
		ask_box.queue_free()
	_build_ask()


# ================================================================================================ the view (5.2)

func _frame(snap: bool) -> void:
	_framing = String(FRAMING.get(section_id(), "full"))
	if snap:
		_place_cam(1.0)


func _targets() -> Array:
	var dist := Tuning.f("maker.cam_full_m")
	var half := Tuning.f("maker.frame_full_m")
	var side := 0.0
	match _framing:
		"head":
			dist = Tuning.f("maker.cam_head_m")
			half = Tuning.f("maker.frame_head_m")
		"face":
			dist = Tuning.f("maker.cam_face_m")
			half = Tuning.f("maker.frame_face_m")
		"wand":
			dist = Tuning.f("maker.cam_wand_m")
			half = Tuning.f("maker.frame_wand_m")
			side = -0.7
	return [hub.dais_top() + Vector3.UP * float(AIM_H[_framing]), dist, half * zoom, side]


func _place_cam(a: float) -> void:
	if cam == null or hub == null:
		return
	var t := _targets()
	_aim = _aim.lerp(t[0], a) if _aim != Vector3.ZERO else t[0]
	_dist = lerpf(_dist, float(t[1]), a)
	_half = lerpf(_half, float(t[2]), a)
	var face := hub.wizard.face_yaw if hub.wizard != null and is_instance_valid(hub.wizard) else -PI * 0.5
	var ang := face + yaw + float(t[3])
	var dir := Vector3(sin(ang), 0.0, cos(ang))
	var want := _aim + dir * _dist + Vector3.UP * 0.05 * _dist
	# The room's walls: the camera never goes behind them (a short ray from his middle).
	var d := _dist
	var space := hub.get_world_3d().direct_space_state if hub.is_inside_tree() else null
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(_aim, want)
		q.exclude = _exclude
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			d = maxf(0.4, _aim.distance_to(hit.position) - 0.15)
	var pos := _aim + (want - _aim).normalized() * d
	cam.global_position = pos
	cam.look_at(_aim, Vector3.UP)
	# The frame's height held whatever the distance (the walls may bring him close): the field of view follows.
	cam.fov = clampf(rad_to_deg(2.0 * atan(_half / maxf(0.2, d))), 20.0, 80.0)
	# He stands in the middle of the view (the right two thirds), not behind the panel.
	var vs := vsize()
	var half_w := d * tan(deg_to_rad(cam.fov) * 0.5) * vs.x / vs.y
	var view_mid := (panel_x * 2.0 + panel_w + vs.x) * 0.5
	cam.h_offset = -(view_mid / vs.x - 0.5) * 2.0 * half_w


func _process(dt: float) -> void:
	if _rebuild_t >= 0.0:
		_rebuild_t -= dt
		if _rebuild_t < 0.0:
			rebuild_now()
	_idle_t += dt
	if not asking:
		# The right stick turns him, the triggers zoom; idle, he turns by himself.
		var rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
		if absf(rx) > 0.2:
			yaw -= deg_to_rad(Tuning.f("maker.turn_dps")) * rx * dt
			_idle_t = 0.0
		var tz := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
		if absf(tz) > 0.2:
			zoom = clampf(zoom * (1.0 - tz * dt), Tuning.f("maker.zoom_min"), Tuning.f("maker.zoom_max"))
			_idle_t = 0.0
		if _idle_t > Tuning.f("maker.idle_s") and not _drag:
			yaw += deg_to_rad(Tuning.f("maker.idle_turn_dps")) * dt
	_place_cam(clampf(dt / maxf(0.01, Tuning.f("maker.cam_ease_s")) * 3.0, 0.0, 1.0))
	if root != null and root.size != vsize():
		_build()
