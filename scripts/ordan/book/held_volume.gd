extends Node3D
## The book itself, in the empty hand (docs/tech/spellbook.md). Two boards hinge about local Y, positive Z is the reading
## side. Drawing only: no weight, no joint, nothing a ray or a spell can meet; the wrist owns its place.
## Its reader sees the recipe and it turns its pages to his own camera. Anybody else sees the covers, or over his shoulder
## two pages of scribble: the recipe is never drawn on their screens, nor sent to them.
const HALF := 0.395
const RISE := 0.255
const FOLD := 0.105
const LEATHER := Color("542635")
const EDGE := Color("271824")
const GOLD := Color("eeb75a")
const PAPER := Color("ffdfa0")
const PEN := Color("452535")
const RED := Color("b53637")

const SCRAWL := Color("a9643c")
## How the spell is finished, in two or three words under its second symbol.
const GUIDE := {"bolt":"Flick, let go", "beam":"Flick & hold", "wall":"Sweep across",
	"burst":"Let go", "nova":"Circle it", "rune":"Flick down", "raise":"Flick up", "imbue":"Hook back"}
const COLOURS := {"fire":"f38541", "water":"64d1f2", "ice":"b0efff", "earth":"d79e60",
	"air":"85e4c3", "blades":"e2e1d4", "light":"fff396","telekinesis":"daa7f6",
	"lightning":"d4b2ff", "necromancy":"77e4ad","blood":"ff7684"}
const PAGE_W := 0.315        # what a line may take of a page's width

static var _sets := {}       # every piece of the book and every symbol already drawn: one MultiMesh each, shared by all books

var reader: MagisterCam          ## whose own book this is, on his own screen
var reading := false             ## held up close (the key is down)
var open := false
var _wizard: Wizard
var _boards: Array[MultiMeshInstance3D] = []
var _inks: Array[MultiMeshInstance3D] = []
var _scrawls: Array[MultiMeshInstance3D] = []
var _nibs: Array[MultiMeshInstance3D] = []
var _tabs: Array[MultiMeshInstance3D] = []
var _heads: Array[Label3D] = []
var _tails: Array[Label3D] = []
var _routes := [PackedVector2Array(), PackedVector2Array()]
var _turn: MultiMeshInstance3D
var _loose: MultiMeshInstance3D  ## the page a blow tore out of it
var _box := BoxMesh.new()
var _lift := 0.0
var _ink_time := 0.0
var _turn_t := -1.0
var _turn_way := 1
var _fold := 1.0                 ## 0 open .. 1 shut
var _shut_t := -1.0              ## >= 0: on its way out of the hand
var _flap := false               ## struck out of his reading
var _off := Vector3.INF          ## the wrist from his trunk, eased: the page must not shake with the arm
var _loose_t := -1.0
var _loose_v := Vector3.ZERO
var _mine := false


func _init() -> void:
	name = "HeldVolume"
	visible = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 20        # after the camera has its place
	set_process(false)
	_box.size = Vector3.ONE
	for side: float in [-1.0, 1.0]:
		var board := _piece(self, "LeftBoard" if side < 0.0 else "RightBoard", _board_cells.bind(side))
		_boards.append(board)
		_inks.append(_piece(board, "Ink"))
		_scrawls.append(_piece(board, "Scrawl%d" % int(side), _scrawl_cells.bind(side)))
		_tabs.append(_piece(board, "LeatherLoop%d" % int(side), _tab_cells.bind(side)))
		var cx := side * HALF * 0.5
		_heads.append(_line(board, Vector3(cx, 0.165, 0.011)))
		_tails.append(_line(board, Vector3(cx, -0.152, 0.011)))
		var nib := _piece(board, "Quill", func() -> Array:
			var tip := []
			_block(tip, 0, 0, 0, 0.044, 0.044, 0.005, PEN, 0.2)
			_block(tip, 0, 0, 0.005, 0.031, 0.031, 0.005, Color("fffde4"), 1.7)
			return tip)
		nib.rotation.z = PI * 0.25
		nib.visible = false
		_nibs.append(nib)
	_piece(self, "Spine", _spine_cells)
	_turn = _piece(self, "TurningLeaf", _leaf_cells)
	_turn.position.z = 0.028
	_turn.visible = false


func bind(w: Wizard) -> void:
	_wizard = w


# ------------------------------------------------------------------------------------------------ in and out of the hand

func show_book() -> void:
	open = true
	_shut_t = -1.0
	_flap = false
	_turn_t = -1.0
	_turn.visible = false
	if not visible:
		_fold = 1.0
		_lift = 1.0 if reading else 0.0
		_off = Vector3.INF
	_ink_time = -_s("turn")
	set_process(true)
	_follow(0.0)


## Shut and put away. `struck`: a blow did it. The boards clap together and bounce, and a page flies.
func put_away(struck := false) -> void:
	if not open:
		return
	open = false
	_flap = struck
	_shut_t = 0.0
	_turn_t = -1.0
	_turn.visible = false
	if struck:
		_tear()


## Gone this instant: the hand is wanted (the Ward).
func vanish() -> void:
	open = false
	_shut_t = -1.0
	_turn_t = -1.0
	_turn.visible = false
	visible = false
	set_process(_loose_t >= 0.0)


func turn_page(way := 1) -> void:
	if open:
		_turn_way = 1 if way > 0 else -1
		_turn_t = 0.0
		_turn.visible = true


## Drawn for three frames a millimetre tall, in front of the reader, before the fight needs it.
func warm() -> void:
	if not is_inside_tree() or not is_instance_valid(reader):
		return
	_tear()
	_loose_t = -1.0
	for n: Node3D in _scrawls + _tabs + _nibs + [_turn]:
		n.visible = true
	for k in 3:
		if open or not is_inside_tree() or not is_instance_valid(reader):
			break
		visible = true
		global_transform = Transform3D(reader.global_basis.scaled(Vector3.ONE * 0.002), reader.global_position - reader.global_basis.z * 0.6)
		_loose.visible = true
		_loose.global_transform = global_transform
		await get_tree().process_frame
	_loose.visible = false
	_turn.visible = false
	if not open:
		visible = false


static func _s(what: String) -> float:
	return float((Tuning.value("book.time_s") as Dictionary)[what])


# ------------------------------------------------------------------------------------------------ the page

## One spell on the open spread: its first symbol left, its second right ({}: nothing learned yet).
func set_recipe(card: Dictionary) -> void:
	_ink_time = -_s("turn") if open else 0.0
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	if not card.is_empty():
		a = GlyphBank.canonical_path(card.a)
		if card.get("inverse", false) and GlyphBank.mirror_mode(card.a) == "polarity":
			for i in a.size():
				a[i].x = 1.0 - a[i].x
		if card.b != "":
			b = GlyphBank.canonical_path(card.b)
	_routes[0] = _inscribe(0, a, Color(COLOURS.get(card.get("school_a", ""), "efa365")))
	_routes[1] = _inscribe(1, b, Color(COLOURS.get(card.get("school_b", ""), "b3d5fa")))
	if card.is_empty():
		_write(_heads[0], Loc.t("No spells yet"), 0.066, 2)
		for label: Label3D in [_heads[1], _tails[0], _tails[1]]:
			label.text = ""
		return
	var finish := preload("res://scripts/ordan/book/ending_help.gd").form_name(card.form)
	_write(_heads[0], short_name(card.name, finish), 0.066, 2)
	_write(_heads[1], finish, 0.072, 1)
	_write(_tails[0], Loc.t("Pause") if not b.is_empty() else "", 0.056, 1)
	# One symbol alone: how to finish it has the whole second page.
	_tails[1].position.y = -0.152 if not b.is_empty() else 0.0
	_write(_tails[1], Loc.t(GUIDE[card.form]) if GUIDE.has(card.form) else "", 0.056 if not b.is_empty() else 0.066, 2)


## The spell's name without its form, which has the other page to itself.
static func short_name(title: String, finish: String) -> String:
	for word: String in [finish, SpellNames.part("Ray"), SpellNames.part("Bolt")]:
		if word != "" and title.length() > word.length() + 1 and title.ends_with(word):
			return title.trim_suffix(word).strip_edges()
	return title


## As big as the page lets it, on one line or `lines`; letters are lost only when even the smallest would not fit.
static func fit(font: Font, text: String, height: float, lines: int) -> Dictionary:
	var px := 64
	var room := func(h: float) -> float: return PAGE_W * px / h
	var wide := func(t: String) -> float: return font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var flat := text.replace("\n", " ").strip_edges()
	var best := {"text": flat, "h": minf(height, PAGE_W * px / maxf(1.0, wide.call(flat))), "cut": false}
	if lines > 1 and best.h < height * 0.8:
		# Two lines, broken where the longer one is shortest. Scripts that write without spaces break anywhere.
		var spaced := flat.contains(" ")
		for i in range(1, flat.length()):
			if spaced and flat[i] != " ":
				continue
			var one := flat.left(i).strip_edges()
			var two := flat.substr(i).strip_edges()
			var h := minf(height * 0.78, PAGE_W * px / maxf(1.0, maxf(wide.call(one), wide.call(two))))
			if h > best.h:
				best = {"text": one + "\n" + two, "h": h, "cut": false}
	var least := height * 0.46
	if best.h < least:
		var t := flat
		while t.length() > 1 and wide.call(t + "…") > room.call(least):
			t = t.left(-1).strip_edges()
		best = {"text": t + "…", "h": least, "cut": true}
	return best


func _write(label: Label3D, phrase: String, height: float, lines: int) -> void:
	if phrase == "":
		label.text = ""
		return
	label.font = OrdanFonts.name_font(Loc.code())
	var f := fit(label.font, phrase, height, lines)
	label.pixel_size = f.h / label.font_size
	label.text = f.text


func _line(leaf: Node3D, at: Vector3) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.font_size = 64
	label.outline_size = 0
	label.line_spacing = -14.0
	label.modulate = Color("301726")
	label.shaded = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.double_sided = false
	leaf.add_child(label)
	return label


# ------------------------------------------------------------------------------------------------ every drawn frame

func _process(dt: float) -> void:
	_fall(dt)
	if open:
		_fold = move_toward(_fold, 0.0, dt / _s("open"))
	elif _shut_t >= 0.0:
		_shut_t += dt
		_fold = _clap(_shut_t) if _flap else move_toward(_fold, 1.0, dt / _s("shut"))
		if _shut_t >= (_s("flap") if _flap else _s("shut") + _s("away")):
			_shut_t = -1.0
			visible = false
	elif _loose_t < 0.0:
		set_process(false)
		return
	if not open and _shut_t < 0.0:
		return
	_lift = move_toward(_lift, 1.0 if reading and open else 0.0, dt * 5.6)
	_follow(dt)
	_guide(dt)
	if _turn_t >= 0.0:
		_turn_t += dt
		var u := smoothstep(0.0, _s("turn"), _turn_t)
		_turn.rotation.y = lerpf(-FOLD, -PI + FOLD, u if _turn_way > 0 else 1.0 - u)
		if _turn_t >= _s("turn"):
			_turn.visible = false
			_turn_t = -1.0


## Struck: together in a blink, a bounce back open, and shut.
func _clap(at: float) -> float:
	var k := at / _s("flap")
	if k < 0.2:
		return smoothstep(0.0, 0.2, k)
	return 1.0 - 0.34 * maxf(0.0, sin((k - 0.2) / 0.32 * PI)) * float(k < 0.52)


func _guide(dt: float) -> void:
	_ink_time += dt
	var gap := 1.0 if (_routes[1] as PackedVector2Array).is_empty() else 2.0
	for side in 2:
		var route: PackedVector2Array = _routes[side]
		var progress := (fmod(_ink_time, gap + 0.33) - 0.98 * side) / 0.78
		var nib := _nibs[side]
		nib.visible = _mine and open and _ink_time >= 0.0 and route.size() >= 2 and progress >= 0.0 and progress < 1.0
		if nib.visible:
			var k := progress * (route.size() - 1)
			var i := mini(floori(k), route.size() - 2)
			var p := route[i].lerp(route[i + 1], k - i)
			nib.position = Vector3(p.x, p.y, 0.023)


func _follow(dt: float) -> void:
	if not is_inside_tree() or not is_instance_valid(_wizard) or not is_instance_valid(_wizard.f):
		visible = false
		return
	var f := _wizard.f
	var side := CastBody.other(_wizard.wand_side())
	if not CastBody.hand_there(_wizard, side) or not f.torso.is_inside_tree():
		visible = false
		return
	var fore: VoxelPart = f.arm[side].fore
	var trunk := f.torso.get_global_transform_interpolated().origin
	var wrist := fore.get_global_transform_interpolated() * f.hand_point
	_off = wrist - trunk if _off == Vector3.INF else _off.lerp(wrist - trunk, 1.0 - exp(-dt * Tuning.f("book.steady_hz")))
	_mine = is_instance_valid(reader) and get_viewport().get_camera_3d() == reader
	_place(trunk + _off, Vector3(sin(_wizard.face_yaw), 0, cos(_wizard.face_yaw)), side)


## In the recording of a finished match (ReplayStage): open in that hand, and like everybody else's.
func replay(on: bool, wrist := Vector3.ZERO, forward := Vector3.FORWARD, side := "L") -> void:
	visible = on
	if on:
		_mine = false
		_fold = 0.0
		_shut_t = -1.0
		_place(wrist, forward, side)


func _place(wrist: Vector3, forward: Vector3, side: String) -> void:
	var cam := reader
	var out := forward.cross(Vector3.UP) * (-1.0 if side == "L" else 1.0)
	var size: Array = Tuning.arr("book.size")
	var rise := smoothstep(0.0, 1.0, _lift)
	# His own pages look at his own eye. Everybody else sees them look at his face.
	var n := (-forward * 0.86 + Vector3.UP * 0.5 - out * 0.12).normalized()
	var zoom := float(size[0])
	if _mine:
		n = (cam.global_basis.z + Vector3.UP * lerpf(0.24, 0.10, rise) - out * 0.09).normalized()
		# (an eye drawn in by a wall behind him must not find the book filling the picture)
		zoom = lerpf(float(size[1]), float(size[2]), rise) * clampf(cam.global_position.distance_to(wrist) / float(size[3]), 0.35, 1.0)
	var edge := -1.0 if side == "L" else 1.0
	for i in 2:
		_boards[i].rotation.y = (1.0 - 2.0 * i) * lerpf(FOLD, PI * 0.485, smoothstep(0.0, 1.0, _fold))
		_boards[i].position.x = (2.0 * i - 1.0) * 0.022 * _fold
		_inks[i].visible = _mine
		_heads[i].visible = _mine and _fold < 0.9
		_tails[i].visible = _mine and _fold < 0.9
		_scrawls[i].visible = not _mine
		_tabs[i].visible = (i == 1) == (side == "L")
	var x := Vector3.UP.cross(n).normalized()
	var frame := Basis(x, n.cross(x), n)
	# Shut, the hand has it by the spine; open, by the inner bottom corner.
	var grip := lerpf(0.448, 0.06, _fold) * edge
	var middle := frame.x * grip + frame.y * 0.202 + n * 0.019
	if _shut_t >= 0.0:
		# On its way to his belt; struck, it drops first and turns over.
		var gone := clampf((_shut_t - _s("flap") + _s("away")) / _s("away"), 0.0, 1.0) if _flap else clampf((_shut_t - _s("shut")) / _s("away"), 0.0, 1.0)
		var drop := smoothstep(0.15, 1.0, _shut_t / _s("flap")) * 0.34 if _flap else 0.0
		wrist -= Vector3.UP * (drop + 0.3 * gone)
		if _flap:
			frame = frame.rotated(n, edge * 1.1 * smoothstep(0.1, 0.9, _shut_t / _s("flap")))
		zoom *= maxf(0.01, 1.0 - gone)
	global_transform = Transform3D(frame.scaled(Vector3.ONE * zoom), wrist + middle * zoom)
	visible = true


# ------------------------------------------------------------------------------------------------ the page he lost

func _tear() -> void:
	if _loose == null:
		_loose = _piece(self, "TurningLeaf", _leaf_cells)
		_loose.top_level = true
		_loose.name = "LoosePage"
	_loose_t = 0.0
	_loose.visible = true
	_loose.global_transform = Transform3D(global_basis.orthonormalized().scaled(Vector3.ONE * 0.9), global_position)
	_loose_v = global_basis.z.normalized() * 1.1 + Vector3.UP * 2.1


## It goes up, turns over, and rocks down through the air like paper.
func _fall(dt: float) -> void:
	if _loose_t < 0.0:
		return
	_loose_t += dt
	var life := _s("loose")
	if _loose_t >= life:
		_loose_t = -1.0
		_loose.visible = false
		return
	_loose_v.y = move_toward(_loose_v.y, -0.55, dt * 5.5)
	_loose_v.x *= exp(-dt * 1.1)
	_loose_v.z *= exp(-dt * 1.1)
	var rock := sin(_loose_t * 5.2)
	var size := 0.9 * smoothstep(0.0, 0.25, life - _loose_t)
	var turned := Basis(Vector3.UP, _loose_t * 2.3) * Basis(Vector3.RIGHT, -PI * 0.5 + rock * 0.7) * Basis(Vector3.BACK, rock * 0.4)
	_loose.global_transform = Transform3D(turned.scaled(Vector3.ONE * maxf(0.01, size)),
		_loose.global_position + (_loose_v + turned.x.normalized() * rock * 0.5) * dt)


# ------------------------------------------------------------------------------------------------ its voxels

func _board_cells(side: float) -> Array:
	var cells := []
	var cx := side * HALF * 0.5
	_block(cells, cx, 0, -0.051, HALF, RISE * 2, 0.025, LEATHER)
	_block(cells, cx, 0, -0.066, 0.355, 0.468, 0.008, EDGE)
	_block(cells, cx, 0, -0.072, 0.342, 0.455, 0.006, LEATHER)
	# A brass lozenge on the outside, visible from across the court.
	for i in range(-4, 5):
		_block(cells, cx, i * 0.021, -0.078, (5 - absi(i)) * 0.035, 0.022, 0.008, GOLD, 0.63)
	_block(cells, cx, 0, -0.085, 0.049, 0.049, 0.009, Color("2d9595"), 0.78)
	for j in 4:
		var tone := Color("b4723c") if j % 2 == 0 else Color("e6b568")
		_block(cells, cx, 0, -0.034 + j * 0.009, 0.362, 0.469, 0.009, tone, 0.54)
	_block(cells, cx, 0, -0.001, 0.355, 0.463, 0.009, PAPER, 0.94)
	_block(cells, side * 0.029, 0, 0.004, 0.018, 0.46, 0.004, Color("bd7d43"), 0.70)
	for end: float in [-1.0, 1.0]:
		_block(cells, side * 0.385, end * 0.211, -0.030, 0.024, 0.092, 0.079, GOLD, 0.75)
		_block(cells, side * 0.341, end * 0.246, -0.03, 0.078, 0.022, 0.079, GOLD, 0.75)
		_block(cells, side * 0.366, end * 0.226, 0.009, 0.032, 0.032, 0.012, Color("fff2b0"), 1.15)
		_block(cells, cx, end * 0.205, 0.005, 0.286, 0.005, 0.004, Color("a66442"), 0.59)
		_block(cells, cx, end * 0.205, 0.009, 0.023, 0.023, 0.004, RED, 0.66)
	return cells


func _tab_cells(side: float) -> Array:
	# The fingers clasp a bound corner tab outside the writing.
	var links := []
	for h: float in [-0.148, -0.218]:
		_block(links, side * 0.422, h, -0.029, 0.109, 0.022, 0.04, LEATHER)
		_block(links, side * 0.394, h, -0.006, 0.023, 0.028, 0.008, GOLD, 0.55)
	_block(links, side * 0.461, -0.183, -0.029, 0.032, 0.094, 0.052, EDGE)
	_block(links, side * 0.461, -0.183, 0.0, 0.035, 0.057, 0.011, LEATHER)
	return links


func _spine_cells() -> Array:
	var cells := []
	_block(cells, 0, 0, -0.041, 0.065, 0.518, 0.067, EDGE)
	for y: float in [-0.23, -0.15, 0.15, 0.23]:
		_block(cells, 0, y, -0.041, 0.07, 0.022, 0.074, GOLD, 0.55)
	# A woven bookmark and split tail just below the gutter.
	_block(cells, -0.019, -0.203, 0.012, 0.032, 0.213, 0.006, RED, 0.58)
	for x: float in [-0.030, -0.008]:
		_block(cells, x, -0.316, 0.012, 0.010, 0.017, 0.006, RED, 0.58)
	_block(cells, -0.019, -0.281, 0.017, 0.033, 0.009, 0.005, GOLD, 0.85)
	return cells


func _leaf_cells() -> Array:
	var cells := []
	_block(cells, 0.18, 0, 0, 0.36, 0.46, 0.004, PAPER, 0.96)
	for i in 9:
		for face: float in [0.003, -0.003]:
			_block(cells, 0.17, 0.156 - 0.038 * i, face, 0.205 + 0.03 * (i % 3), 0.009, 0.004, SCRAWL, 0.72)
	return cells


## What everybody but its reader finds on his pages.
func _scrawl_cells(side: float) -> Array:
	var cells := []
	var cx := side * HALF * 0.5
	for i in 8:
		var w := 0.27 - 0.045 * ((i * 2 + int(side > 0.0)) % 3)
		_block(cells, cx - 0.5 * (0.28 - w), 0.15 - 0.043 * i, 0.006, w, 0.011, 0.005, SCRAWL, 0.72)
	return cells


## A symbol's ink on page `i`, and the way the quill goes over it. Drawn once for all.
func _inscribe(i: int, path: PackedVector2Array, ink: Color) -> PackedVector2Array:
	var side := 2.0 * i - 1.0
	var route := PackedVector2Array()
	var key := "ink %d %s %s" % [i, ink.to_html(), hash(path)]
	var cells := []
	var pixels := {}
	var prev := Vector2.ZERO
	var cx := side * HALF * 0.5
	var bounds := Rect2()
	if not path.is_empty():
		bounds.position = path[0]
	for point in path:
		bounds = bounds.expand(point)
	var scale_by := minf(0.257 / maxf(0.001, bounds.size.x), 0.18 / maxf(0.001, bounds.size.y))
	var fresh := not _sets.has(key)
	for j in path.size():
		var p := (path[j] - bounds.get_center()) * scale_by * 100.0
		route.append(Vector2(cx + p.x * 0.01, -p.y * 0.01))
		if not fresh:
			continue
		if j == 0:
			prev = p
		var steps := maxi(1, ceili(prev.distance_to(p) * 2.0))
		for k in steps:
			pixels[Vector2i(prev.lerp(p, (k + 1.0) / steps).round())] = true
		prev = p
	if fresh:
		for pixel: Vector2i in pixels:
			var x := cx + pixel.x * 0.01
			var y := -pixel.y * 0.01
			_block(cells, x, y, 0.008, 0.032, 0.032, 0.007, PEN, 0.24)
			_block(cells, x, y, 0.014, 0.018, 0.018, 0.006, ink.darkened(0.20), 0.86)
		_sets[key] = _set_of(cells)
	_inks[i].multimesh = _sets[key]
	return route


## A part of the book under `parent`, sharing its voxels with every other book that has it.
func _piece(parent: Node, label: String, cells := Callable()) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.material_override = VoxelShape.shared_material()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if cells.is_valid():
		if not _sets.has(label):
			_sets[label] = _set_of(cells.call())
		node.multimesh = _sets[label]
	parent.add_child(node)
	return node


func _block(cells: Array, x: float, y: float, z: float, w: float, h: float, depth: float, tint: Color, glow := 0.0) -> void:
	cells.append([Transform3D(Basis.from_scale(Vector3(w, h, depth)), Vector3(x, y, z)), tint, glow])


func _set_of(cells: Array) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _box
	mm.instance_count = cells.size()
	for i in cells.size():
		mm.set_instance_transform(i, cells[i][0])
		mm.set_instance_color(i, cells[i][1])
		mm.set_instance_custom_data(i, Color(cells[i][2], 1.0, 0.2, 0.0))
	return mm
