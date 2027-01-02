extends Node3D
## The book itself, in the empty hand (docs/tech/spellbook.md): the same solid book as on the academy's lectern (book_model.gd), with
## the same painter's cloths on its leaves (book_paint.gd, spell_cloth.gd). Here is only what the hand does with it. Drawing only: no
## weight, no joint, nothing a ray or a spell can meet; the wrist owns its place.
## Its reader sees the recipe and it turns its pages to his own camera. Anybody else sees the covers, or over his shoulder two
## pages of scribble and ribbons without a sign: the recipe is never drawn on their screens, nor sent to them.
##   await cut(card)     its two leaves cut from cells and kept, one a frame: a page is cut before the fight, never when it is opened
##   set_recipe(card, ribbons, page)     shows it; ribbons: the cards of all pages, in order
const Size := preload("res://scripts/ordan/book/book_size.gd")
const Endings := preload("res://scripts/ordan/book/ending_help.gd")
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const Model := preload("res://scripts/ordan/book/book_model.gd")
const Cloth := preload("res://scripts/ordan/book/spell_cloth.gd")
const Paint := Model.Paint
const HALF := 0.40
const RISE := 0.24
const FOLD := Model.FOLD
const BACK := 0.082                  # how deep the spine is, behind the pages
const PAGE_W := 0.31                 # what a line may take of a page's width
const GLOW := 0.10                   # (dark cloth in a dark hall: it must not sink into the night)
const TITLE := 0.078
const OVER := 0.034                  # .. and where two lines stand over a cloth
const TITLE_Y := Model.TITLE_Y
const NOTHING := {"school_a": "", "school_b": "", "a": "", "b": "", "form": ""}

static var _scrawl: ArrayMesh        # the page nobody but its reader sees
static var _grips := {}              # the holding hand's three pieces, by its size and side

var reader: MagisterCam          ## whose own book this is, on his own screen
var reading := false             ## held up close (the key is down)
var open := false
var book := Model.new()
var _wizard: Wizard
var _boards: Array[Node3D] = []
var _mine_side: Array[Node3D] = []    ## on each leaf what only its reader sees: his cloths and their words ..
var _scrawls: Array[MeshInstance3D] = []    ## .. and what everybody else does
var _leaves := {}                ## every page cut for this book: its key -> [left cloth, right cloth]
var _shown := ""
var _stood := {}                 ## pages whose signs have stood up once
var _since := INF                ## seconds since he turned to this one
var _heads: Array[Label3D] = []
var _tails: Array[Label3D] = []
var _ribbons := [[], -1]         ## the cards of all pages, and which is open
var _ribbons_for := ""           ## whom the ribbons are hung for now
var _turn: Node3D
var _loose: Node3D               ## the page a blow tore out of it
var _grip: Array[MeshInstance3D] = []   ## the hand that has it: the fingers behind the cover, the thumb on the page, the wrist
var _bare: MeshInstance3D        ## his own open hand, out of sight while that one is there
var _lift := 0.0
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
var _times := 1.0                ## the size he chose in the settings, for his own eye alone
var _frame := Basis.IDENTITY     ## how the open book is turned, and how far its cover and its page are from the palm
var _planes := Vector2.ZERO


func _init() -> void:
	name = "HeldVolume"
	visible = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 20        # after the camera has its place
	set_process(false)
	add_to_group(&"ordan_book_size")
	set_book_size(Save.get_value("settings", {}))
	add_child(book)
	_boards.assign([book.left, book.right])
	for i in 2:
		var mine := Node3D.new()
		mine.name = "Mine"
		_boards[i].add_child(mine)
		_mine_side.append(mine)
		var other := MeshInstance3D.new()
		other.name = "Scrawl"
		other.material_override = VoxelArt.material("cloth@%s" % SCRAWL_CM)
		other.position = Model.corner(i)
		_boards[i].add_child(other)
		_scrawls.append(other)
		var x := (i * 2.0 - 1.0) * Model.middle()
		_heads.append(Model.words(mine, Vector3(x, TITLE_Y, 0.002)))
		_tails.append(Model.words(mine, Vector3(x, -TITLE_Y, 0.002)))
		_heads[i].line_spacing = -28.0
	_turn = book._turn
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
	_turn.visible = true
	var side := CastBody.other(_wizard.wand_side())
	if _wizard.hands.has(side):
		var meshes := _pieces((_wizard.f.arm[side].fore as VoxelPart).part_scale, -1.0 if side == "L" else 1.0)
		for i in 3:
			_grip[i].mesh = meshes[i]
			_grip[i].material_override = _wizard.hands[side].material_override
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

static func key_of(card: Dictionary) -> String:
	return "%s>%s/%s%s" % [card.get("school_a", ""), card.get("school_b", ""), card.get("form", ""), "-" if card.get("inverse", false) else ""]


## The cloths of a spell, one for each leaf. A single sign has the right leaf and its name the left.
static func cloths(card: Dictionary) -> Array:
	return Paint.cloths(card.school_a, card.get("school_b", ""), card.form, card.get("inverse", false))


func has_page(card: Dictionary) -> bool:
	return _leaves.has(key_of(card)) and _leaves[key_of(card)].size() == cloths(card).size()


## Cuts what this page still needs: on another thread, unless it has to be there at once.
func cut(card: Dictionary, at_once := false) -> void:
	if card.is_empty():
		return
	var all := cloths(card)
	var key := key_of(card)
	var mine: Array = _leaves.get_or_add(key, [])
	if not at_once:
		for i in all.size():
			Cloth.warm(all, "hand", i)
	while mine.size() < all.size():
		while not at_once and is_inside_tree() and not Cloth.ready(all, "hand", mine.size()):
			await get_tree().process_frame
		if mine.size() >= all.size():          # (meanwhile he wanted to see it)
			return
		var i := mine.size()
		var c := Cloth.new()
		c.dress(all, "hand", i, Vector2i.ZERO, {"glow": GLOW})
		c.visible = false
		var side := i if all.size() > 1 else 1
		c.position = Model.corner(side)
		_mine_side[side].add_child(c)
		mine.append(c)
		if not at_once and is_inside_tree():
			await get_tree().process_frame
			if not is_inside_tree():
				return


## The ribbons and the strangers' page, which every book in the court has.
func cut_ribbons(cards: Array, at_once := false) -> void:
	Model.ribbon_of(NOTHING)
	_scribble()
	for k in cards.size():
		if not at_once and is_inside_tree():
			await get_tree().process_frame
			if not is_inside_tree():
				return
		Model.ribbon_of(cards[k])


## One spell on the open spread: its first sign left, its second right ({}: nothing learned yet).
func set_recipe(card: Dictionary, all := [], page := 0) -> void:
	_ribbons = [all, page]
	_ribbons_for = ""
	for c: Node3D in _leaves.get(_shown, []):
		c.visible = false
	for label: Label3D in _heads + _tails:
		label.text = ""
	_shown = ""
	if card.is_empty():
		_write(_heads[0], Loc.t("No spells yet"), 0.066, 2)
		return
	_shown = key_of(card)
	if not has_page(card):
		cut(card, true)
	# (Who turns on at once is looking for another page: there everything lies already.)
	var lie: bool = _stood.has(_shown) or not open or _since < Model.LEAFING_S or book._still
	_since = 0.0
	_stood[_shown] = true
	for c: Node3D in _leaves[_shown]:
		c.visible = true
		if lie:
			c.lie()
		else:
			c.begin(Cloth.FIGHT_S)
	var finish := Endings.form_name(card.form)
	var title := short_name(card.name, finish)
	var one: bool = _leaves[_shown].size() == 1
	_write(_heads[0], title, TITLE * (1.1 if one else 1.0), 2, 0.061 if one else OVER)
	_write(_tails[0] if one else _heads[1], finish, TITLE, 1)
	_heads[0].position.y = 0.05 if one else TITLE_Y
	_tails[0].position.y = -0.055


## The spell's name without its form, which has the other page to itself.
static func short_name(title: String, finish: String) -> String:
	if finish != "" and title.ends_with(Book.BETWEEN + finish):
		return title.trim_suffix(Book.BETWEEN + finish)
	for word: String in [finish, SpellNames.part("Ray"), SpellNames.part("Bolt")]:
		if word != "" and title.length() > word.length() + 1 and (title.ends_with(word) or title.to_lower().ends_with(" " + word.to_lower())):
			return title.left(-word.length()).strip_edges()
	return title


## As big as the page lets it, on one line or `lines`; letters are lost only when even the smallest would not fit.
## two: how high the letters of two lines may be (over a cloth there is little room).
static func fit(font: Font, text: String, height: float, lines: int, two_high := 0.061) -> Dictionary:
	var px := 64
	var room := func(h: float) -> float: return PAGE_W * px / h
	var wide := func(t: String) -> float: return font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var flat := text.replace("\n", " ").strip_edges()
	var best := {"text": flat, "h": minf(height, PAGE_W * px / maxf(1.0, wide.call(flat))), "cut": false}
	if lines > 1 and best.h < two_high:
		# Two lines, broken where the longer one is shortest, at a space or behind a hyphen. Scripts that write without either break
		# anywhere.
		var spaced := flat.contains(" ") or flat.contains("-")
		for i in range(1, flat.length()):
			if spaced and flat[i] != " " and flat[i - 1] != "-":
				continue
			var one := flat.left(i).strip_edges()
			var two := flat.substr(i).strip_edges()
			var h := minf(two_high, PAGE_W * px / maxf(1.0, maxf(wide.call(one), wide.call(two))))
			if h > best.h:
				best = {"text": one + "\n" + two, "h": h, "cut": false}
	var least := height * 0.34
	if best.h < least:
		var t := flat
		while t.length() > 1 and wide.call(t + "…") > room.call(least):
			t = t.left(-1).strip_edges()
		best = {"text": t + "…", "h": least, "cut": true}
	return best


func _write(label: Label3D, phrase: String, height: float, lines: int, two_high := 0.061) -> void:
	if phrase == "":
		label.text = ""
		return
	label.font = OrdanFonts.name_font(Loc.code())
	var f := fit(label.font, phrase, height, lines, two_high)
	label.pixel_size = f.h / label.font_size
	label.text = f.text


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
	if open:
		book.tick(dt)
		_since += dt
		if _fold < 0.3 and (_turn_t < 0.0 or _turn_t > _s("turn") * 0.5):          # (nothing stands up before he can see it)
			for c: Node3D in _leaves.get(_shown, []):
				c.tick(dt)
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


## The settings page changes it under an open book too.
func set_book_size(prefs: Variant) -> void:
	_times = Size.times(prefs)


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
		zoom = lerpf(float(size[1]), float(size[2]), rise) * _times * clampf(cam.global_position.distance_to(wrist) / float(size[3]), 0.35, 1.0)
	if open:
		zoom *= lerpf(1.0, 0.45, _fold)
	var edge := -1.0 if side == "L" else 1.0
	for i in 2:
		_boards[i].rotation.y = (1.0 - 2.0 * i) * lerpf(FOLD, PI * 0.485, smoothstep(0.0, 1.0, _fold))
		_boards[i].position.x = (2.0 * i - 1.0) * 0.022 * _fold
		_mine_side[i].visible = _mine
		_scrawls[i].visible = not _mine
	_hang(_mine)
	var x := Vector3.UP.cross(n).normalized()
	var frame := Basis(x, n.cross(x), n)
	# The palm is under the spine, the boards between the fingers behind and the thumb before.
	var held: Dictionary = Tuning.value("book.grip")
	var along := lerpf(float(held.out), float(held.out_up), rise if _mine else 0.0)
	if _mine and side == "R":          # (the ribbons hang on his own hat's side)
		along += float(held.ribbons)
	along *= edge * (1.0 - _fold)
	var middle := frame.x * along + frame.y * (RISE * zoom + float(held.foot)) + n * float(held.fore)
	_frame = frame
	_planes = Vector2(float(held.fore) - BACK * zoom, float(held.fore) + 0.008 * zoom)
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
		_grip[i].material_override = own.material_override
		_grip[i].visible = true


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
	var nail := Vector3(left * 0.014, 0.036, 0.012) * s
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
		_loose = Node3D.new()
		_loose.top_level = true
		_loose.name = "LoosePage"
		var art := VoxelArt.make(Model.ART)
		Model._take(art, "leaf", _loose)
		art.free()
		add_child(_loose)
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


# ------------------------------------------------------------------------------------------------ what the others see

const SCRAWL_CM := 0.5


## His four ribbons for him, as many without a sign for everybody else.
func _hang(mine: bool) -> void:
	var whom := "%s %d" % [mine, _ribbons[1]]
	if whom == _ribbons_for:
		return
	_ribbons_for = whom
	if mine:
		book.set_ribbons(_ribbons[0], _ribbons[1])
		return
	_scribble()
	for m in _scrawls:
		m.mesh = _scrawl
	book.set_ribbons([NOTHING, NOTHING, NOTHING, NOTHING], -1)


## Eight lines of a hand nobody can read, on bare paper. The same on every page of every book.
static func _scribble() -> void:
	if _scrawl != null:
		return
	var cell := SCRAWL_CM / 100.0
	var w := roundi(Model.FIELD.x * Model.C / cell)
	var h := roundi(Model.FIELD.y * Model.C / cell)
	var r := Model.Relief.new(w, h, cell)
	r.rect(0, 0, w, h, 1, Color("e2c795"), 0.04, Vector2i(3, 5))
	for i in 8:
		var y := 5.0 + i * 7.0
		var line := PackedVector2Array()
		for k in roundi((w - 10 - 9 * ((i * 2) % 3)) / 2.0):
			line.append(Vector2(5.0 + k * 2.0, y + 2.2 * sin(k * 1.9 + i) * (0.35 + 0.65 * absf(sin(k * 0.37 + i * 2.0)))))
		r.board(line, 1.6, 0.0, 2, Color("6d4333"), Color("6d4333"), 1)
	_scrawl = r.mesh()
