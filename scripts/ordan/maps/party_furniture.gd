extends Breakable
## The social courts' furniture: a tea table laid for two and a study cabinet with a great book open on its middle shelf;
## a fishing table with the winter's prize fish (the lake), a casket with its tenant at home (the graveyard), a fruit stall
## (the bell market), a copper still on its bench (the alchemy hall) and a potting bench (the greenhouse); and out on the ice the
## ice cutters' loaded sled, with a snowman on top, and the bench they rest on.
## Three more stand in no room by themselves: a round table, a stool and a bucket, which a spell may bring (WholeMover.bring).
## Made by tools/gen_furniture_art.py, gen_furniture_more.py and gen_furniture_lake.py: the whole model, its pieces and their solids are one sculpture, joint by joint, so
## what flies is what stood there. It is an ordinary Breakable (spells, fire, blades, the wire and the round's end all treat
## it as one); this script gives it the shape between its legs, each piece its own weight and way, and the little scene
## that follows (furniture_mess.gd). A guest plays the same scene from the host's one blow, and it can strike nothing there.
const GROUP := &"party_furniture"
const Mess := preload("res://scripts/ordan/maps/furniture_mess.gd")
const MODELS := {"tea": "party_tea", "study": "party_study", "catch": "party_catch", "casket": "party_casket",
	"stall": "party_stall", "still": "party_still", "pots": "party_pots", "round": "party_round", "sled": "party_sled", "bench": "party_bench",
	"round": "party_round", "stool": "party_stool", "bucket": "party_bucket"}
## The solid while it stands, in its own frame: [size, middle]; the first is what others read as its one shape. (The table is
## open between its legs: a bolt goes through there.) The pot and the cups are their pieces' own hulls.
const SOLIDS := {
	"tea": [[Vector3(1.44, 0.06, 0.84), Vector3(0, 0.89, 0)], [Vector3(1.28, 0.1, 0.72), Vector3(0, 0.81, 0)],
		[Vector3(0.1, 0.76, 0.1), Vector3(-0.6, 0.38, -0.32)], [Vector3(0.1, 0.76, 0.1), Vector3(0.6, 0.38, -0.32)],
		[Vector3(0.1, 0.76, 0.1), Vector3(-0.6, 0.38, 0.32)], [Vector3(0.1, 0.76, 0.1), Vector3(0.6, 0.38, 0.32)]],
	"study": [[Vector3(1.44, 1.88, 0.52), Vector3(0, 0.94, 0)], [Vector3(1.5, 0.12, 0.6), Vector3(0, 1.94, 0.01)],
		[Vector3(0.9, 0.18, 0.1), Vector3(0, 2.09, 0.22)]],
	"catch": [[Vector3(1.48, 0.06, 0.84), Vector3(0, 0.89, 0)],
		[Vector3(0.1, 0.86, 0.18), Vector3(-0.52, 0.43, -0.3)], [Vector3(0.1, 0.86, 0.18), Vector3(0.52, 0.43, -0.3)],
		[Vector3(0.1, 0.86, 0.18), Vector3(-0.52, 0.43, 0.3)], [Vector3(0.1, 0.86, 0.18), Vector3(0.52, 0.43, 0.3)]],
	"casket": [[Vector3(1.04, 2.2, 0.48), Vector3(0, 1.1, 0)], [Vector3(1.24, 0.7, 0.44), Vector3(0, 1.42, 0)],
		[Vector3(1.04, 0.1, 0.72), Vector3(0, 0.05, 0.04)]],
	"stall": [[Vector3(1.52, 0.06, 0.84), Vector3(0, 0.83, 0)], [Vector3(1.26, 0.54, 0.06), Vector3(0, 0.51, 0.32)],
		[Vector3(0.1, 2.22, 0.1), Vector3(-0.68, 1.11, -0.38)], [Vector3(0.1, 2.22, 0.1), Vector3(0.68, 1.11, -0.38)],
		[Vector3(0.1, 0.8, 0.1), Vector3(-0.68, 0.4, 0.32)], [Vector3(0.1, 0.8, 0.1), Vector3(0.68, 0.4, 0.32)]],
	"still": [[Vector3(1.48, 0.06, 0.84), Vector3(0, 0.89, 0)], [Vector3(1.12, 0.04, 0.56), Vector3(0, 0.24, 0)],
		[Vector3(0.1, 0.86, 0.1), Vector3(-0.62, 0.43, -0.32)], [Vector3(0.1, 0.86, 0.1), Vector3(0.62, 0.43, -0.32)],
		[Vector3(0.1, 0.86, 0.1), Vector3(-0.62, 0.43, 0.32)], [Vector3(0.1, 0.86, 0.1), Vector3(0.62, 0.43, 0.32)]],
	"pots": [[Vector3(1.52, 0.06, 0.84), Vector3(0, 0.89, 0)], [Vector3(1.28, 0.46, 0.06), Vector3(0, 1.17, -0.35)],
		[Vector3(1.52, 0.06, 0.32), Vector3(0, 1.39, -0.24)], [Vector3(1.24, 0.06, 0.6), Vector3(0, 0.39, 0)],
		[Vector3(0.1, 1.56, 0.1), Vector3(-0.68, 0.78, -0.36)], [Vector3(0.1, 1.56, 0.1), Vector3(0.68, 0.78, -0.36)],
		[Vector3(0.1, 0.86, 0.1), Vector3(-0.68, 0.43, 0.34)], [Vector3(0.1, 0.86, 0.1), Vector3(0.68, 0.43, 0.34)]],
	"round": [[Vector3(1.06, 0.08, 1.06), Vector3(0, 0.86, 0)], [Vector3(1.38, 0.08, 0.58), Vector3(0, 0.86, 0)],
		[Vector3(0.58, 0.08, 1.38), Vector3(0, 0.86, 0)], [Vector3(1.5, 0.06, 0.2), Vector3(0, 0.86, 0)], [Vector3(0.2, 0.06, 1.5), Vector3(0, 0.86, 0)],
		[Vector3(0.2, 0.7, 0.2), Vector3(0, 0.47, 0)], [Vector3(0.66, 0.1, 0.6), Vector3(0, 0.05, 0.06)]],
	"stool": [[Vector3(0.38, 0.06, 0.38), Vector3(0, 0.43, 0)], [Vector3(0.3, 0.4, 0.3), Vector3(0, 0.2, 0)]],
	"bucket": [[Vector3(0.34, 0.32, 0.34), Vector3(0, 0.16, 0)]],
	"sled": [[Vector3(1.34, 0.4, 0.64), Vector3(-0.01, 0.56, 0)], [Vector3(0.86, 0.32, 0.42), Vector3(-0.2, 0.92, 0)],
		[Vector3(1.44, 0.08, 0.8), Vector3(0, 0.32, 0)], [Vector3(1.44, 0.28, 0.08), Vector3(-0.02, 0.14, -0.34)],
		[Vector3(1.44, 0.28, 0.08), Vector3(-0.02, 0.14, 0.34)]],
	"bench": [[Vector3(1.56, 0.06, 0.44), Vector3(0, 0.43, 0)], [Vector3(1.52, 0.42, 0.06), Vector3(0, 0.79, -0.2)],
		[Vector3(0.12, 0.4, 0.34), Vector3(-0.6, 0.2, 0)], [Vector3(0.12, 0.4, 0.34), Vector3(0.6, 0.2, 0)],
		[Vector3(0.1, 1.1, 0.1), Vector3(-0.64, 0.55, -0.26)], [Vector3(0.1, 1.1, 0.1), Vector3(0.64, 0.55, -0.26)],
		[Vector3(0.06, 1.5, 0.06), Vector3(0.8, 0.75, -0.26)]],
}
## Its own small warm light: a candle, a lantern, the lamp in the cabinet's crown (its middle, its own frame).
const LAMP := {"tea": Vector3(0.32, 1.32, -0.2), "study": Vector3(0, 2.1, 0.62), "catch": Vector3(0.6, 1.14, 0.42),
	"casket": Vector3(0.1, 1.05, 0.8), "stall": Vector3(-0.28, 1.2, 0.6), "still": Vector3(-0.1, 1.2, 0.5), "pots": Vector3(0.5, 1.25, 0.5),
	"sled": Vector3(0.5, 1.2, 0.45), "bench": Vector3(0.54, 1.25, 0.1)}
const HULLS := {"tea": ["pot", "cup", "saucer", "candle"], "study": [], "catch": ["fish", "stand", "cup", "candle", "pail"], "casket": [],
	"stall": ["awna", "awnb", "pumpkin", "melon0", "melon1"], "still": ["retort", "flask0", "flask1", "flask2"], "pots": ["pot0", "pot1", "sprout", "can"],
	"sled": ["snowman", "candle"], "bench": ["kettle", "cup", "candle"], "round": [], "stool": [], "bucket": []}
## What a blow that does not break it takes first, one joint a blow: the crockery; the shelf (and the book on it); his head.
const FIRST := {"tea": ["cup", "saucer", "candle", "pot"], "study": ["shelf", "books2", "bookv0"], "catch": ["cup", "sprat2", "sprat0", "fish"],
	"casket": ["skull", "armr", "arml"], "stall": ["fruit5", "fruit3", "fruit8", "melon1", "pumpkin"], "still": ["mortar", "flask2", "flask0"],
	"pots": ["pot6", "sprout", "pot3", "can"], "sled": ["saw", "candle", "snowman"], "bench": ["cup", "kettle", "skatel", "blanket"],
	"round": [], "stool": [], "bucket": ["grip"]}

static var _joints := {}   # kind -> its joints' names in the pieces' order

var style := ""
var light_layers := 1      # the render layers it is lit on, whole or in pieces (party_furnish sets the scenery's)
var _extra: Array = []     # its other solids while whole
var _mess: Mess = null
var _going := false        # it is coming apart now (not one joint off a standing piece)


## `foot` on the floor, its front (+Z) turned by `yaw`. The same body on every peer; drawn where the court is.
static func build(court: Node3D, kind_: String, foot_: Vector3, yaw: float, drawn: bool) -> Breakable:
	prepare(kind_)
	var b: Breakable = new()
	b.set(&"style", kind_)
	b.solid_rubble = true
	var box: Array = SOLIDS[kind_][0]
	_outfit(b, court, MODELS[kind_], "wood", foot_, yaw, _box(box[0]), box[1], [], {}, drawn, Tuning.f("party.furniture_hp_mul." + kind_))
	b.name = "Party" + kind_.capitalize()
	b.add_to_group(GROUP)
	b.add_to_group("flammable")
	b.call(&"_solids")
	if drawn and LAMP.has(kind_):
		var lamp := OmniLight3D.new()
		lamp.name = "Lamp"
		lamp.light_color = Color(1.0, 0.68, 0.36)
		lamp.light_energy = Tuning.f("party.furniture_lamp")
		lamp.omni_range = 3.2
		lamp.shadow_enabled = false
		b.add_child(lamp)
		lamp.position = LAMP[kind_]
	return b


static func _box(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return s


## Its pieces' solids and names, read once a session.
static func prepare(kind_: String) -> void:
	if _joints.has(kind_):
		return
	var model_: String = MODELS[kind_]
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/voxel/%s_hulls.json" % model_))
	if d is Dictionary:
		_joints[kind_] = d.names
		Breakable.hulls[model_] = {"chunks": d.chunks}
	Breakable.warm(model_, true)
	Breakable.template(model_)


func _solids() -> void:
	for spec: Array in (SOLIDS[style] as Array).slice(1):
		_solid(_box(spec[0]), spec[1])
	for joint: String in HULLS[style]:
		_solid(Breakable._shapes["%s:%d" % [model, joint_index(joint)]], Vector3.ZERO)


func _solid(shape: Shape3D, at: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = at
	add_child(cs)
	_extra.append(cs)


func joint(i: int) -> String:
	return String((_joints[style] as Array)[i])


func joint_index(named: String) -> int:
	return (_joints[style] as Array).find(named)


## Its weight: what its pieces weigh together (party.furniture_kg).
func kg() -> float:
	var of: Dictionary = Tuning.value("party.furniture_kg")
	var sum := 0.0
	for named: String in _joints[style]:
		sum += float(of.get(named, of.get(named.rstrip("0123456789ab"), 3.0)))
	return sum


## Something small is still on it (WholeMover.shed).
func loose_left() -> bool:
	if not _assembled:
		return not (FIRST[style] as Array).is_empty() and style != "bucket"
	for named: String in FIRST[style]:
		var i := joint_index(named)
		if i >= 0 and i < _chunks.size() and _chunks[i].alive:
			return style != "bucket"
	return false


## Its solids while it stands, [[size, middle], ...] in its own frame, and how high they reach (PartyHeave).
func boxes() -> Array:
	return SOLIDS[style]


func tall() -> float:
	var top := 0.0
	for spec: Array in SOLIDS[style]:
		top = maxf(top, (spec[1] as Vector3).y + (spec[0] as Vector3).y * 0.5)
	return top


## The scene its breaking began (null while it stands whole).
func fresh_mess() -> Mess:
	return _mess if is_instance_valid(_mess) else null


func _assemble() -> void:
	if _assembled:
		return
	for cs in _extra:
		if is_instance_valid(cs):
			cs.queue_free()
	_extra.clear()
	super._assemble()
	# The pieces stand (and fly) in the same light the whole stood in: no jump in brightness at the first blow.
	for c: Dictionary in _chunks:
		if is_instance_valid(c.node):
			(c.node as GeometryInstance3D).layers = light_layers


## A blow it stands: something small comes off first, and only then its timber.
func _chip(at: Vector3, dir: Vector3, J: float, n: int) -> void:
	for named: String in FIRST[style]:
		var i := joint_index(named)
		if i >= 0 and i < _chunks.size() and _chunks[i].alive:
			_release(i, at, dir, J, 0.7)
			_let_fall(at, dir, J)
			return
	super._chip(at, dir, J, n)


## The candle (the cabinet's crown) takes its light with it, and goes out where it lies.
func _snuff(named: String, piece: Node3D) -> void:
	var lamp := get_node_or_null(^"Lamp") as OmniLight3D
	if lamp == null or not named in ["candle", "crown"]:
		return
	lamp.reparent(piece)
	var out := lamp.create_tween()
	out.tween_interval(1.6)
	out.tween_property(lamp, "light_energy", 0.0, 1.0)
	out.tween_callback(lamp.queue_free)


func collapse(at: Vector3, dir: Vector3, J: float) -> void:
	if broken:
		return
	_going = true
	super.collapse(at, dir, J)
	if is_instance_valid(_mess):
		_mess.curtain(at, dir, J)


## Each piece off it goes by what it is (Mess has the parts written out).
func _let_go(i: int, piece: Breakable.Piece, at: Vector3, dir: Vector3, J: float) -> void:
	if not is_instance_valid(_mess):
		_mess = Mess.new()
		_mess.setup(self, style)
		(_pieces_of if is_instance_valid(_pieces_of) else get_parent()).add_child(_mess)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%d:%d" % [pid, i, _hits])
	_snuff(joint(i), piece)
	piece.set_meta(&"whole_fall", true)
	_mess.take(piece, joint(i), at, dir, J, _going, rng)
	piece.mass *= pow(float(get_meta(&"whole_size", 1.0)), 2.0)
