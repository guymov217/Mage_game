extends Node3D
## The book itself, in the empty hand (docs/tech/spellbook.md). Two boards hinge about local Y, positive Z is the reading
## side. Drawing only: no weight, no joint, nothing a ray or a spell can meet; the wrist owns its place.
## Its reader sees the recipe and it turns its pages to his own camera. Anybody else sees the covers, or over his shoulder
## two pages of scribble: the recipe is never drawn on their screens, nor sent to them.
const Endings := preload("res://scripts/ordan/book/ending_help.gd")
const HALF := 0.395
const RISE := 0.255
const FOLD := 0.105
const LEATHER := Color("69331f")
const EDGE := Color("34190f")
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
const GLYPH := Vector2(0.285, 0.215)   # the room for a symbol with its arrow on a page, and how big a symbol gets in it
const GLYPH_MOST := 0.205
const PAGE_W := 0.315        # what a line may take of a page's width

static var _sets := {}       # every piece of the book and every symbol already drawn: one MultiMesh each, shared by all books
static var _pages := {}      # every page's ink: smooth meshes, for the symbol is writing and not a thing made of voxels
static var _wet: StandardMaterial3D
static var _grips := {}      # the holding hand's three pieces, by its size and side

var reader: MagisterCam          ## whose own book this is, on his own screen
var reading := false             ## held up close (the key is down)
var open := false
var _wizard: Wizard
var _boards: Array[MultiMeshInstance3D] = []
var _inks: Array[MeshInstance3D] = []
var _scrawls: Array[MultiMeshInstance3D] = []
var _nibs: Array[MultiMeshInstance3D] = []
var _heads: Array[Label3D] = []
var _tails: Array[Label3D] = []
var _routes := [PackedVector2Array(), PackedVector2Array()]
var _starts := [false, false]    ## on which page the pen goes down
var _turn: MultiMeshInstance3D
var _loose: MultiMeshInstance3D  ## the page a blow tore out of it
var _box := BoxMesh.new()
var _grip: Array[MeshInstance3D] = []   ## the hand that has it: the fingers behind the cover, the thumb on the page, the wrist
var _lit: StandardMaterial3D
var _bare: MeshInstance3D        ## his own open hand, out of sight while that one is there
var _lift := 0.0
var _ink_time := 0.0
var _turn_t := -1.0
var _turn_way := 1
var _fold := 1.0                 ## 0 open .. 1 shut
var _up_t := 0.0                 ## since he reached for it
var _shut_t := -1.0              ## >= 0: on its way out of the hand
var _flap := false               ## struck out of his reading
var _off := Vector3.INF          ## the wrist from his trunk, eased: the page must not shake with the arm
var _loose_t := -1.0
var _loose_v := Vector3.ZERO
var _mine := false
var _frame := Basis.IDENTITY     ## how the open book is turned, and how far its cover and its page are from the palm
var _planes := Vector2.ZERO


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
		_inks.append(_sheet(board))
		_scrawls.append(_piece(board, "Scrawl%d" % int(side), _scrawl_cells.bind(side)))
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
	for part: String in ["Fingers", "Thumb", "Wrist"]:
		var m := MeshInstance3D.new()
		m.name = part
		m.top_level = true
		m.visible = false
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_grip.append(m)


func bind(w: Wizard) -> void:
	_wizard = w


func _exit_tree() -> void:
	_let_go()


# ------------------------------------------------------------------------------------------------ in and out of the hand

func show_book() -> void:
	open = true
	_shut_t = -1.0
	_flap = false
	_turn_t = -1.0
	_turn.visible = false
	if not visible:
		_fold = 1.0
		_up_t = 0.0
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
	_let_go()
	if struck:
		_tear()


## Gone this instant: the hand is wanted (the Ward).
func vanish() -> void:
	open = false
	_shut_t = -1.0
	_turn_t = -1.0
	_turn.visible = false
	_let_go()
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
	for n: Node3D in _scrawls + _nibs + [_turn]:
		n.visible = true
	var side := CastBody.other(_wizard.wand_side())
	if _wizard.hands.has(side):
		var meshes := _pieces((_wizard.f.arm[side].fore as VoxelPart).part_scale, -1.0 if side == "L" else 1.0)
		for i in 3:
			_grip[i].mesh = meshes[i]
			_grip[i].material_override = _skins(_wizard.hands[side])[int(i == 1)]
	for k in 3:
		if open or not is_inside_tree() or not is_instance_valid(reader):
			break
		visible = true
		global_transform = Transform3D(reader.global_basis.scaled(Vector3.ONE * 0.002), reader.global_position - reader.global_basis.z * 0.6)
		_loose.visible = true
		_loose.global_transform = global_transform
		for g in _grip:
			g.visible = true
			g.global_transform = global_transform
		await get_tree().process_frame
	_loose.visible = false
	_turn.visible = false
	if not open:
		_let_go()
		visible = false


static func _s(what: String) -> float:
	return float((Tuning.value("book.time_s") as Dictionary)[what])


# ------------------------------------------------------------------------------------------------ the page

## One spell on the open spread: its first symbol left, its second right ({}: nothing learned yet).
func set_recipe(card: Dictionary) -> void:
	_ink_time = -_s("turn") if open else 0.0
	if card.is_empty():
		for i in 2:
			_inks[i].mesh = null
			_routes[i] = PackedVector2Array()
		_write(_heads[0], Loc.t("No spells yet"), 0.066, 2)
		for label: Label3D in [_heads[1], _tails[0], _tails[1]]:
			label.text = ""
		return
	var a := GlyphBank.canonical_path(card.a)
	if card.get("inverse", false) and GlyphBank.mirror_mode(card.a) == "polarity":
		for i in a.size():
			a[i].x = 1.0 - a[i].x
	var ink_a := Color(COLOURS.get(card.get("school_a", ""), "efa365"))
	var finish := Endings.form_name(card.form)
	var how := Loc.t(GUIDE[card.form]) if GUIDE.has(card.form) else ""
	var title := short_name(card.name, finish)
	var one: bool = card.b == ""
	if one:
		# One symbol: its name has the first page, the whole drawing the second.
		_ink_page(0, PackedVector2Array(), ink_a, "", false)
		_ink_page(1, a, ink_a, card.form, true)
		_write(_heads[0], title, 0.078, 2)
		_write(_heads[1], "", 0.0, 1)
		_write(_tails[0], finish, 0.072, 1)
	else:
		var b := GlyphBank.canonical_path(card.b)
		_ink_page(0, a, ink_a, "", true, _laid(1, b, card.form))
		_ink_page(1, b, Color(COLOURS.get(card.get("school_b", ""), "b3d5fa")), card.form, false)
		_write(_heads[0], title, 0.066, 2)
		_write(_heads[1], finish, 0.072, 1)
		_write(_tails[0], Loc.t("Pause"), 0.056, 1)
	_heads[0].position.y = 0.05 if one else 0.165
	_tails[0].position.y = -0.055 if one else -0.158
	_tails[1].position.y = -0.158
	_write(_tails[1], how, 0.056, 2)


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
		# Shut until the arm has brought it up from his side: it unfolds beside him, never across his robe.
		_up_t += dt
		if _fold < 1.0 or _up_t > 0.4 or (_off != Vector3.INF and _off.y > float(Tuning.value("book.grip").unfold)):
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


## The quill goes over the drawing as he will: the first symbol, a stop, the second, and out along the arrow.
func _guide(dt: float) -> void:
	_ink_time += dt
	var one: bool = _routes[0].is_empty()
	for side in 2:
		var route: PackedVector2Array = _routes[side]
		var progress := (fmod(_ink_time, 1.5 if one else 2.5) - (0.0 if one else 1.1 * side)) / (0.78 if side == 0 else 1.0)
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
		_let_go()
		return
	var fore: VoxelPart = f.arm[side].fore
	var trunk := f.torso.get_global_transform_interpolated().origin
	var wrist := fore.get_global_transform_interpolated() * f.hand_point
	_off = wrist - trunk if _off == Vector3.INF else _off.lerp(wrist - trunk, 1.0 - exp(-dt * Tuning.f("book.steady_hz")))
	_mine = is_instance_valid(reader) and get_viewport().get_camera_3d() == reader
	_place(trunk + _off, Vector3(sin(_wizard.face_yaw), 0, cos(_wizard.face_yaw)), side)
	if open:
		_hold(fore, side, trunk + _off)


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
	var n := (-forward + Vector3.UP * 0.38 - out * 0.2).normalized()
	var zoom := float(size[0])
	if _mine:
		n = (cam.global_basis.z + Vector3.UP * lerpf(0.24, 0.10, rise) - out * 0.09).normalized()
		# (an eye drawn in by a wall behind him must not find the book filling the picture)
		zoom = lerpf(float(size[1]), float(size[2]), rise) * clampf(cam.global_position.distance_to(wrist) / float(size[3]), 0.35, 1.0)
	if open:
		zoom *= lerpf(1.0, 0.45, _fold)
	var edge := -1.0 if side == "L" else 1.0
	for i in 2:
		_boards[i].rotation.y = (1.0 - 2.0 * i) * lerpf(FOLD, PI * 0.485, smoothstep(0.0, 1.0, _fold))
		_boards[i].position.x = (2.0 * i - 1.0) * 0.022 * _fold
		_inks[i].visible = _mine
		_heads[i].visible = _mine and _fold < 0.9
		_tails[i].visible = _mine and _fold < 0.9
		_scrawls[i].visible = not _mine
	var x := Vector3.UP.cross(n).normalized()
	var frame := Basis(x, n.cross(x), n)
	# The palm is under the spine, the boards between the fingers behind and the thumb before.
	var held: Dictionary = Tuning.value("book.grip")
	var along := lerpf(float(held.out), float(held.out_up), rise if _mine else 0.0) * edge * (1.0 - _fold)
	var middle := frame.x * along + frame.y * (RISE * zoom + float(held.foot)) + n * float(held.fore)
	_frame = frame
	_planes = Vector2(float(held.fore) - 0.082 * zoom, float(held.fore) + 0.008 * zoom)
	if _shut_t >= 0.0:
		# On its way to his belt; struck, it drops first and turns over.
		var gone := clampf((_shut_t - _s("flap") + _s("away")) / _s("away"), 0.0, 1.0) if _flap else clampf((_shut_t - _s("shut")) / _s("away"), 0.0, 1.0)
		var drop := smoothstep(0.15, 1.0, _shut_t / _s("flap")) * 0.34 if _flap else 0.0
		wrist -= Vector3.UP * (drop + 0.3 * gone)
		if _flap:
			frame = frame.rotated(n, edge * 1.1 * smoothstep(0.1, 0.9, _shut_t / _s("flap")))
		zoom *= maxf(0.01, 1.0 - gone)
	global_transform = Transform3D(frame.scaled(Vector3.ONE * zoom), wrist + middle)
	visible = true


# ------------------------------------------------------------------------------------------------ the hand that has it

## The hand he is drawn with is an open one. While he reads it gives way to one that holds: the palm under the spine, four
## fingers behind the cover, the thumb over the page's lower edge. Drawing only, built once for a size of hand.
func _hold(fore: VoxelPart, side: String, hand: Vector3) -> void:
	var own: MeshInstance3D = _wizard.hands.get(side)
	if not is_instance_valid(own):
		return
	if own != _bare:
		_let_go()
		_bare = own
	own.layers = 0
	var s := fore.part_scale
	var pieces := _pieces(s, -1.0 if side == "L" else 1.0)
	var palm := hand + _frame * Vector3(0.0, -0.056 * s, lerpf(_planes.x, _planes.y, 0.42))
	var root := fore.get_global_transform_interpolated() * (Vector3(0.0, Tuning.f("wizard.wrist_y_m"), 0.0) * s)
	var up := palm - root
	var y := up.normalized()
	var x := (_frame.x - y * _frame.x.dot(y)).normalized()
	_grip[0].global_transform = Transform3D(_frame, hand + _frame.z * _planes.x)
	_grip[1].global_transform = Transform3D(_frame, hand + _frame.z * _planes.y)
	_grip[2].global_transform = Transform3D(Basis(x, y * maxf(0.2, up.length() / WRIST), x.cross(y)), root)
	for i in 3:
		_grip[i].mesh = pieces[i]
		_grip[i].material_override = _skins(own)[int(i == 1)]
		_grip[i].visible = true


## His skin, and the same with the bright page's light on it: the thumb lies on the paper, away from every lamp.
func _skins(own: MeshInstance3D) -> Array:
	var skin: StandardMaterial3D = own.material_override
	if _lit == null or _lit.albedo_color != skin.albedo_color:
		_lit = skin.duplicate()
		_lit.emission_enabled = true
		_lit.emission = skin.albedo_color * PAPER
		_lit.emission_energy_multiplier = 0.4
	return [skin, _lit]


static func _pieces(s: float, left: float) -> Array:
	var key := "%d %.3f" % [int(left), s]
	if not _grips.has(key):
		_grips[key] = [_fingers(s, left), _thumb(s, left), _wrist(s)]
	return _grips[key]


const WRIST := 0.08      # how long the wrist's piece is made, before it is stretched to where the palm is


func _let_go() -> void:
	if is_instance_valid(_bare):
		_bare.layers = 1
	_bare = null
	for g in _grip:
		g.visible = false


static func _skin(capsules: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c: Array in capsules:
		WizardLook._capsule(st, c[0], c[1], c[2], c[3], 10)
	st.generate_normals()
	return st.commit()


## From the cover's back (z 0) away from the reader, and the palm under it.
static func _fingers(s: float, left: float) -> ArrayMesh:
	var all := []
	var mid := Vector3(0.0, -0.056, 0.053) * s
	for i in 4:
		var x := -left * (i - 1.5) * 0.0175 * s
		var knuckle := Vector3(x * 1.15, -0.034 * s, -0.010 * s)
		var bend := Vector3(x * 1.5, 0.022 * s, -0.013 * s)
		var end := Vector3(x * 1.75, (0.056 + [0.0, 0.010, 0.008, -0.006][i]) * s, -0.009 * s)
		all.append([mid + Vector3(x, 0, 0), knuckle, 0.0155 * s, 0.0115 * s])
		all.append([knuckle, bend, 0.0098 * s, 0.0085 * s])
		all.append([bend, end, 0.0085 * s, 0.0070 * s])
	return _skin(all)


## From the page (z 0) toward the reader.
static func _thumb(s: float, left: float) -> ArrayMesh:
	var ball := Vector3(left * 0.020, -0.050, 0.002) * s
	var joint := Vector3(left * 0.024, -0.014, 0.014) * s
	var nail := Vector3(left * 0.015, 0.052, 0.012) * s
	return _skin([[Vector3(0.0, -0.056, -0.073) * s, ball, 0.0155 * s, 0.0175 * s], [ball, joint, 0.0175 * s, 0.0130 * s], [joint, nail, 0.0130 * s, 0.0104 * s]])


static func _wrist(s: float) -> ArrayMesh:
	var all := []
	for i in 4:
		var x := (i - 1.5) * 0.0175 * s
		all.append([Vector3(x * 0.5, 0, 0), Vector3(x, WRIST, 0), 0.0145 * s, 0.0155 * s])
	return _skin(all)


## Where the open pages are on `cam`'s screen (the spell's name keeps off them: OrdanHud).
func screen_box(cam: Camera3D) -> Rect2:
	var box := Rect2()
	for i in 4:
		var at := global_transform * Vector3(HALF * (1.0 if i % 2 else -1.0), RISE * (1.0 if i > 1 else -1.0), 0.0)
		if cam.is_position_behind(at):
			return Rect2()
		var p := cam.unproject_position(at)
		box = Rect2(p, Vector2.ZERO) if i == 0 else box.expand(p)
	return box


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
	_block(cells, cx, 0, -0.001, 0.355, 0.463, 0.009, PAPER, 0.74)
	_block(cells, side * 0.029, 0, 0.004, 0.018, 0.46, 0.004, Color("bd7d43"), 0.70)
	for end: float in [-1.0, 1.0]:
		_block(cells, side * 0.385, end * 0.211, -0.030, 0.024, 0.092, 0.079, GOLD, 0.75)
		_block(cells, side * 0.341, end * 0.246, -0.03, 0.078, 0.022, 0.079, GOLD, 0.75)
		_block(cells, side * 0.366, end * 0.226, 0.009, 0.032, 0.032, 0.012, Color("fff2b0"), 1.15)
		_block(cells, cx, end * 0.205, 0.005, 0.286, 0.005, 0.004, Color("a66442"), 0.59)
	return cells


func _spine_cells() -> Array:
	var cells := []
	_block(cells, 0, 0, -0.041, 0.065, 0.518, 0.067, EDGE)
	for y: float in [-0.23, -0.15, 0.15, 0.23]:
		_block(cells, 0, y, -0.041, 0.07, 0.022, 0.074, GOLD, 0.55)
	return cells


func _leaf_cells() -> Array:
	var cells := []
	_block(cells, 0.18, 0, 0, 0.36, 0.46, 0.004, PAPER, 0.76)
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


## Where a symbol stands on page `i` and, with a `form`, where the pen goes on from its end: {line, tip}, in the page's metres.
static func _laid(i: int, path: PackedVector2Array, form: String, alone := false) -> Dictionary:
	if path.is_empty():
		return {"line": PackedVector2Array(), "tip": Vector2.INF}
	var bounds := Rect2(path[0], Vector2.ZERO)
	for point in path:
		bounds = bounds.expand(point)
	var unit := maxf(0.001, maxf(bounds.size.x, bounds.size.y))
	var tail: Vector2 = Endings.TAIL.get(form, Vector2.ZERO) * unit
	var all := bounds.expand(path[-1] + tail)
	# (a symbol by itself has the heading's room too)
	var k := minf(minf(GLYPH.x / maxf(0.001, all.size.x), GLYPH.y * (1.35 if alone else 1.0) / maxf(0.001, all.size.y)), GLYPH_MOST * (1.25 if alone else 1.0) / unit)
	var at := Vector2((i * 2.0 - 1.0) * (HALF * 0.5 + 0.006), 0.042 if alone else 0.006)
	var line := PackedVector2Array()
	for point in path:
		line.append(at + (point - all.get_center()) * k * Vector2(1.0, -1.0))
	return {"line": line, "tip": line[-1] + tail * k * Vector2(1.0, -1.0) if tail != Vector2.ZERO else Vector2.INF}


## Page `i`'s ink, drawn once for all books: the symbol, the red dot where the whole drawing starts (`first`), the red arrow on
## from its end (`form`), or the faint way over the gutter to the `next` symbol, for it is all one line.
func _ink_page(i: int, path: PackedVector2Array, ink: Color, form: String, first: bool, next := {}) -> void:
	var key := "ink %d %s %s %s %s %s" % [i, ink.to_html(), hash(path), form, first, hash(next.get("line"))]
	_starts[i] = first and not path.is_empty()
	var laid := _laid(i, path, form, first and i == 1)
	var line: PackedVector2Array = laid.line
	var tip: Vector2 = laid.tip
	if not _pages.has(key):
		_pages[key] = _ink_mesh(laid, ink, first, next)
	_inks[i].mesh = _pages[key]
	_routes[i] = line + PackedVector2Array([tip]) if tip != Vector2.INF else line


func _sheet(board: Node3D) -> MeshInstance3D:
	if _wet == null:
		_wet = StandardMaterial3D.new()
		_wet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_wet.vertex_color_use_as_albedo = true
		_wet.vertex_color_is_srgb = true
		_wet.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MeshInstance3D.new()
	node.name = "Ink"
	node.material_override = _wet
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	board.add_child(node)
	return node


static func _ink_mesh(laid: Dictionary, ink: Color, first: bool, next := {}) -> ArrayMesh:
	var line: PackedVector2Array = laid.line
	if line.is_empty():
		return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_draw_sign(st, line, ink)
	if not next.is_empty():
		_draw_link(st, line, next.line)
	if laid.tip != Vector2.INF:
		_draw_arrow(st, line[-1], laid.tip)
	if first:
		_draw_start(st, line[0])
	return st.commit()


## Dark edge, the school's colour in it.
static func _draw_sign(st: SurfaceTool, line: PackedVector2Array, ink: Color) -> void:
	var sharp := _cornered(line)
	_band(st, sharp, 0.037, 0.0085, PEN)
	_band(st, sharp, 0.022, 0.0115, ink.darkened(0.22))


## The one place where the pen goes down.
static func _draw_start(st: SurfaceTool, at: Vector2) -> void:
	_dot(st, at, 0.026, 0.0165, PEN)
	_dot(st, at, 0.021, 0.0185, RED)


static func _draw_arrow(st: SurfaceTool, from: Vector2, tip: Vector2) -> void:
	var way := (tip - from).normalized()
	var root := tip - way * 0.045
	_band(st, PackedVector2Array([from, root + way * 0.004]), 0.019, 0.0145, RED)
	_three(st, tip + way * 0.008, root + way.orthogonal() * 0.032, root - way.orthogonal() * 0.032, 0.0145, RED)


## From where the line leaves the first symbol's side to where the second begins, quiet: dots, and a small point at the end.
static func _draw_link(st: SurfaceTool, line: PackedVector2Array, next: PackedVector2Array) -> void:
	var right := -INF
	for p in line:
		right = maxf(right, p.x)
	var from := Vector2(right + 0.032, line[-1].y)
	var to := next[0] - Vector2(0.024, 0.0)
	var way := (to - from).normalized()
	if to.x - from.x < 0.03:
		return
	var faint := RED.lerp(PAPER, 0.3)
	var n := maxi(1, roundi((from.distance_to(to) - 0.03) / 0.024))
	for k in n:
		_dot(st, from.lerp(to - way * 0.03, float(k) / n), 0.0055, 0.0125, faint)
	_three(st, to, to - way.rotated(0.5) * 0.028, to - way.rotated(-0.5) * 0.028, 0.0125, faint)


## The bank's strokes are evenly spaced points, which cut a corner that falls between two of them: it is drawn whole again.
static func _cornered(line: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in line.size():
		out.append(line[i])
		if i < 1 or i + 2 >= line.size():
			continue
		var a := line[i] - line[i - 1]
		var b := line[i + 2] - line[i + 1]
		if absf(a.angle_to(b)) < 0.6:
			continue
		var at: Variant = Geometry2D.line_intersects_line(line[i], a.normalized(), line[i + 1], b.normalized())
		if at is Vector2 and maxf(at.distance_to(line[i]), at.distance_to(line[i + 1])) < 1.5 * maxf(a.length(), b.length()) and (at - line[i]).dot(a) > 0.0:
			out.append(at)
	return out


static func _band(st: SurfaceTool, line: PackedVector2Array, wide: float, z: float, tint: Color) -> void:
	var half := wide * 0.5
	var before := Vector2.ZERO
	for i in range(1, line.size()):
		var way := (line[i] - line[i - 1]).normalized()
		if way == Vector2.ZERO:
			continue
		var n := way.orthogonal() * half
		_three(st, line[i - 1] + n, line[i] + n, line[i] - n, z, tint)
		_three(st, line[i - 1] + n, line[i] - n, line[i - 1] - n, z, tint)
		if before != Vector2.ZERO:
			# The outside of the turn, out to its point.
			var turn := before.angle_to(way)
			var one := before.rotated(PI * 0.5) * (-signf(turn)) * half
			var two := way.rotated(PI * 0.5) * (-signf(turn)) * half
			var at := line[i - 1]
			_three(st, at, at + one, at + two, z, tint)
			if absf(turn) < 2.5 and absf(turn) > 0.02:
				_three(st, at + one, at + (one + two).normalized() * half / cos(turn * 0.5), at + two, z, tint)
		before = way
	_dot(st, line[0], half, z, tint)
	_dot(st, line[-1], half, z, tint)


static func _dot(st: SurfaceTool, at: Vector2, radius: float, z: float, tint: Color) -> void:
	for k in 20:
		_three(st, at, at + Vector2.from_angle(TAU * k / 20.0) * radius, at + Vector2.from_angle(TAU * (k + 1) / 20.0) * radius, z, tint)


static func _three(st: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, z: float, tint: Color) -> void:
	for p: Vector2 in [a, b, c]:
		st.set_color(tint)
		st.add_vertex(Vector3(p.x, p.y, z))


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
