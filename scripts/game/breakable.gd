class_name Breakable
extends StaticBody3D
## A prop of a campaign map that can be broken (arena_maps.gd): a table of offerings, a fallen column, a memorial stone, a statue, a stack of jars, a trough, a bale of hay, a wreck, a low wall.
## While whole it is one model and one solid shape (a man walks into it, a blade rings on it). Struck, it chips; struck hard or often, it comes apart into the
## pieces its model was made in beforehand (tools/gen_map_art.py, art/voxel/<model>_chunks.glb: irregular lumps, lighter where they were bare inside), which tumble away and lie.
##
## What the pieces are is read off their node names (`c07_l42_g1_n3-5-9`: piece 7, 42 litres, standing on the ground, touching pieces 3, 5 and 9). A piece that nothing holds up any more
## (the one under it was knocked out) falls too. The pieces are solid: they meet the sand, each other, the men, their weapons and the dead (user: a man walked through them). In a
## headless match, which draws none, the prop goes just the same (its shape and its footprint for the bots), and there is no rubble.
##
## Struck by a weapon the host feels it in Combat.report (the contact's impulse in N s). A guest does not break a thing itself: it is told (signal `hit`).

## The pieces' own layer (they meet the sand, each other, the men, the blades and the dead).
const LAYER_RUBBLE := preload("res://scripts/voxel/world_layers.gd").RUBBLE
## (Ordan) How it breaks: what the blow does to it, its big pieces, its small matter, its sound (docs/tech/destruction.md 22).
const Smash := preload("res://scripts/destruction/smash.gd")
## A blow of less than this (N s) only taps: a blade's flat, a fist, a man leaning on it.
const J_MIN := 7.0
## Hit points lost for a blow of J N s: J squared times this (a sword's 12 takes 14, a mace's 30 takes 90, a war hammer's 41 takes 168).
const DAMAGE_K := 0.1
## How many pieces lie about at most (the oldest sinks away first).
const CAP := 220
const CAP_LOW := 70

## Per material: hit points (N s of blow it takes), density (kg per litre), the colours of its dust and its chips, and what it sounds like. (Twice what they were: user, the scenery
## broke far too easily. A sword's blows take a wooden table in ten, a stone in thirty; a war hammer's, a stone in three.)
const KINDS := {
	"marble": {"hp": 300.0, "density": 2.7, "dust": Color(0.86, 0.83, 0.77, 0.5), "chip": Color(0.9, 0.87, 0.8), "snd": ["crunch", "thud"], "chunk": "marble"},
	"stone": {"hp": 420.0, "density": 2.5, "dust": Color(0.66, 0.62, 0.55, 0.5), "chip": Color(0.62, 0.58, 0.5), "snd": ["crunch", "thud"], "chunk": "stone"},
	"wood": {"hp": 140.0, "density": 0.6, "dust": Color(0.6, 0.46, 0.3, 0.35), "chip": Color(0.55, 0.38, 0.2), "snd": ["chop", "crunch"], "chunk": "wood"},
	"straw": {"hp": 56.0, "density": 0.15, "dust": Color(0.85, 0.72, 0.4, 0.4), "chip": Color(0.88, 0.75, 0.3), "snd": ["thump", "slap"], "chunk": "wood"},
	"clay": {"hp": 32.0, "density": 1.6, "dust": Color(0.78, 0.5, 0.35, 0.4), "chip": Color(0.8, 0.42, 0.25), "snd": ["shatter", "shatter"], "chunk": "stone"},
	# (Ordan) the ice of a spell wall. Light, brittle, it cracks and shatters; the wall that uses it sets its own hp_mul.
	"ice": {"hp": 240.0, "density": 0.92, "dust": Color(0.85, 0.93, 1.0, 0.45), "chip": Color(0.8, 0.92, 1.0), "snd": ["crack", "shatter"], "chunk": "ice"},
	# (Ordan, everything in a map breaks: docs/tech/destruction.md section 4) slate floor bands and coping, leaded glass,
	# iron gates and chains, plaster vault panels, the rammed earth behind outer walls, bronze fittings. `chunk` is the
	# grain set of the voxel chunk sound (docs/style/sound_style.md 3.2; metal has none yet: it plays stone's).
	"slate": {"hp": 260.0, "density": 2.8, "dust": Color(0.33, 0.34, 0.38, 0.4), "chip": Color(0.28, 0.29, 0.34), "snd": ["crunch", "thud"], "chunk": "stone"},
	"glass": {"hp": 40.0, "density": 2.5, "dust": Color(0.9, 0.85, 0.7, 0.0), "chip": Color(0.92, 0.82, 0.58), "snd": ["shatter", "shatter"], "chunk": "ice"},
	"iron": {"hp": 900.0, "density": 7.8, "dust": Color(0.2, 0.2, 0.2, 0.0), "chip": Color(0.24, 0.24, 0.26), "snd": ["clang", "clang"], "chunk": "stone"},
	"plaster": {"hp": 60.0, "density": 1.4, "dust": Color(0.9, 0.88, 0.84, 0.7), "chip": Color(0.92, 0.9, 0.86), "snd": ["crunch", "thud"], "chunk": "stone"},
	"earth": {"hp": 180.0, "density": 1.8, "dust": Color(0.42, 0.33, 0.23, 0.6), "chip": Color(0.34, 0.25, 0.17), "snd": ["thump", "thud"], "chunk": "stone"},
	"bronze": {"hp": 700.0, "density": 8.5, "dust": Color(0.4, 0.32, 0.2, 0.0), "chip": Color(0.62, 0.46, 0.25), "snd": ["clang", "clang"], "chunk": "marble"},
}

static var all: Array = []        # every whole or part-broken prop of the scene
static var pieces: Array = []     # the pieces lying about, oldest first
static var quiet := false         # a headless match draws and plays nothing
static var _shapes := {}          # "model:index" -> the piece's convex shape (made once)
## (Ordan) "model" -> its pieces read once (docs/tech/destruction.md 3.2): names, meshes, their materials, middles, litres,
## ground flags, neighbours. A burst builds its pieces from this instead of instancing the chunk scene each time (that was
## 2.2-3.1 ms a Breakable in the probe).
static var _tpl := {}
## (Ordan) "model" -> {"whole": hull points, "chunks": [hull points per piece, template order]} read from a structure
## asset's <name>_hulls.json (tools/gen_masonry_art.py): shapes made from these points instead of hulling the voxel
## meshes at load (50 s for the destruction test room's 122 models).
static var hulls := {}

## One of the lumps: a body of its own on the rubble's layer, still after a while and then fixed where it lies (a frozen body costs the solver nothing).
class Piece extends RigidBody3D:
	var still := 0.0
	var age := 0.0
	var apart := 0.0      # so long yet it passes through rubble (it was cut out of what it flies apart from: `free_of`)

	func free_of(s: float) -> void:
		apart = s
		collision_mask &= ~Breakable.LAYER_RUBBLE

	func _physics_process(dt: float) -> void:
		age += dt
		if apart > 0.0:
			apart -= dt
			# (Not where it is only drawn, a guest's: DuelWorld._cosmetic_rubble.)
			if apart <= 0.0 and collision_layer != 0:
				collision_mask |= Breakable.LAYER_RUBBLE
		if global_position.y < -4.0:
			queue_free()
			return
		if linear_velocity.length_squared() < 0.0025 and angular_velocity.length_squared() < 0.01:
			still += dt
		else:
			still = 0.0
		# At rest for a second, or whatever it is doing after seven (a piece rolling on, or shoved about by the heap): fixed where it is.
		# (Ordan) Never in mid-air, nor on somebody who will get up again (Debris.settled).
		if (still > 1.0 or age > 7.0) and Debris.settled(self):
			freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			freeze = true
			set_physics_process(false)

	func _exit_tree() -> void:
		Breakable.pieces.erase(self)
		Debris.forget(self)

signal hit(prop: Breakable, at: Vector3, J: float, dir: Vector3)   # a blow it took (the host's: told to the guests)
signal broke(prop: Breakable)

var model := ""
var has_chunk_model := true      # Procedural props can use their whole shape until they crumble.
var kind := "stone"
var hp := 100.0
var hp_max := 100.0
var pid := -1                    # its number in the map (the same on every peer: the order the map builds them)
var broken := false
var obs: Array = []              # the bots' footprints, of which `foot` is this prop's
var foot: Dictionary = {}
var whole_shape: CollisionShape3D = null
var visual: Node3D = null
var _chunks: Array = []          # per piece: {node, c (centre), mesh, alive, ground, nb (neighbour indices), litres, shape}
var _root: Node3D = null         # the assembled pieces
var _assembled := false
var _hits := 0
## (Ordan) How many props broke in the last second, this one with them, by the host's count (0: not told; Smash.crowd_now):
## it goes with the word of the blow, so that every peer parts the prop into the same bodies.
var crowd := 0
var _note_frame := -1
var _note_J := 0.0
var _note_at := Vector3.ZERO
var _note_dir := Vector3.ZERO
var _note_queued := false
var _ep_frame := -99
var _ep_peak := 0.0
var _last_sound := -9.0          # (the clock's seconds: a sound is thinned out by it, and nothing else is)
var _pieces_of: Node = null      # where the pieces are put (the map's holder)
## (Ordan) A tall prop (a column) does not burst outward when it goes: it falls over whole on its stump and breaks where it
## lands into a few long pieces that lie as cover (FallingShaft). Set per prop by whoever builds it (Courtyard).
var topples := false
## (Ordan) Its pieces exist even where nothing is drawn (a headless host, a test): the rubble is cover for every peer, not a
## look. No dust and no sound when quiet; only the bodies. Set per prop (Courtyard), so Wrecksmith's own props are unchanged.
var solid_rubble := false
## (Ordan, docs/tech/destruction.md) A masonry block, floor tile or prop in a map's support graph: `structure` is the map's
## Structure and `node` its index there; `carrying` turns false (once) when it no longer holds up what rests on it (broken,
## burnt through, chipped below masonry.carry_frac of its litres, gone to fall): the graph is told and what it carried falls.
var structure: Structure = null
var node := -1
var carrying := true
## A masonry block: a blow chips specks and dust until its hit points are below masonry.chip_below_frac (then each blow
## sheds one chunk); chunks under debris.gameplay_litres are drawn specks only, never bodies.
var masonry := false
var family := ""
var litres_total := 0.0
var local_box := AABB()          # its solid's box in its own frame (StructureHits: the face nearest a blast)

## `shape` (at `shape_at`, in the prop's frame) is what a man runs into; `foot` is its entry in `obs` (removed when the prop is as good as gone).
static func make(holder: Node3D, model_: String, kind_: String, at: Vector3, yaw: float, shape: Shape3D, shape_at: Vector3, obs_: Array, foot_: Dictionary, visuals: bool, hp_mul := 1.0) -> Breakable:
	return _outfit(Breakable.new(), holder, model_, kind_, at, yaw, shape, shape_at, obs_, foot_, visuals, hp_mul)

## (Ordan) `make` for a prop with a script of its own (PartyFurniture): the same frame, solid, number and look.
static func _outfit(b: Breakable, holder: Node3D, model_: String, kind_: String, at: Vector3, yaw: float, shape: Shape3D, shape_at: Vector3, obs_: Array, foot_: Dictionary, visuals: bool, hp_mul: float) -> Breakable:
	b.model = model_
	b.kind = kind_
	b.hp_max = float(KINDS.get(kind_, KINDS.stone).hp) * hp_mul
	b.hp = b.hp_max
	b.obs = obs_
	b.foot = foot_
	b.collision_layer = VoxelPart.LAYER_WORLD
	b.collision_mask = 0
	b.pid = all.size()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = shape_at
	b.add_child(cs)
	b.whole_shape = cs
	# (Put in its place before it enters the world: a static body added at the origin and moved after was met there by
	# every query until the next physics step (a man's first step stood on what was under the tiles).)
	b.position = at
	b.rotation.y = yaw
	holder.add_child(b)
	b._pieces_of = holder
	if visuals:
		b.visual = VoxelArt.make(model_)
		if b.visual != null:
			b.add_child(b.visual)
	all.append(b)
	return b

func _exit_tree() -> void:
	all.erase(self)

## The pieces of a model made ready (read, and their shapes made) when the map is built, so that the first blow on it does not stall the fight.
## `headless_too`: also when nothing is drawn (Ordan's solid rubble: the first fall on a headless host would cost the
## shapes' making, some 0.6 s for a column, in one physics step).
static func warm(model_: String, headless_too := false) -> void:
	if (quiet and not headless_too) or _shapes.has("%s:0" % model_):
		return
	Smash.Loose.ready(model_)
	var hp: Array = (hulls[model_] as Dictionary).get("chunks", []) if hulls.has(model_) else []
	if not hp.is_empty():
		# (Its pieces' hulls were made beforehand: the shapes come from them, and the pieces' meshes are read only when
		# a block of it first breaks. A map holds every model's shapes, not every model's pieces.)
		for i in hp.size():
			_shapes["%s:%d" % [model_, i]] = shape_of_points(hp[i]) if (hp[i] as Array).size() >= 12 else null
		return
	var t := template(model_)
	if t.is_empty():
		return
	for i in (t.names as Array).size():
		if i < hp.size() and (hp[i] as Array).size() >= 12:
			_shapes["%s:%d" % [model_, i]] = shape_of_points(hp[i])
		else:
			_shapes["%s:%d" % [model_, i]] = _shape_of_mesh((t.meshes as Array)[i])

## A convex shape of hull points (flat x, y, z list).
static func shape_of_points(flat: Array) -> Shape3D:
	var pts := PackedVector3Array()
	for k in range(0, flat.size() - 2, 3):
		pts.append(Vector3(float(flat[k]), float(flat[k + 1]), float(flat[k + 2])))
	var c := ConvexPolygonShape3D.new()
	c.points = pts
	return c

## (Ordan) A model's pieces, read once (the chunk scene is instanced here and never again): {names, meshes, mats (per mesh,
## its surfaces' materials), xf, c (middles), ground, nb, litres}. Empty when the model has no pieces.
static func template(model_: String) -> Dictionary:
	if _tpl.has(model_):
		return _tpl[model_]
	var tpl := VoxelArt.make(model_ + "_chunks")
	if tpl == null:
		_tpl[model_] = {}
		return {}
	var named := {}
	for ch in tpl.get_children():
		if ch is MeshInstance3D:
			named[String(ch.name)] = ch
	# (Ordan) By the names' letters, as Strings, for every model (masonry and the older props alike): a node's name is a
	# StringName, and an Array of StringNames sorts by where each was interned, not by its letters, so piece i would not be
	# the piece the "n" neighbours (`n4-6`, piece numbers) count by, and the order would depend on what the process had
	# done before (the same fall landed 0.9 m apart after other tests).
	var names: Array = named.keys()
	names.sort()
	var t := {"names": names, "meshes": [], "mats": [], "xf": [], "c": [], "ground": [], "nb": [], "litres": []}
	for nm in names:
		var mi: MeshInstance3D = named[nm]
		var parts: PackedStringArray = String(nm).split("_")
		var nb := []
		var ground := false
		var litres := 1.0
		for p in parts:
			if p.begins_with("l") and p.length() > 1:
				litres = float(p.substr(1))
			elif p.begins_with("g"):
				ground = p.substr(1) == "1"
			elif p.begins_with("n") and p.length() > 1 and p != "nx":
				for q in p.substr(1).split("-"):
					nb.append(int(q))
		var mats := []
		for i in mi.mesh.get_surface_count():
			mats.append(mi.get_surface_override_material(i))
		(t.meshes as Array).append(mi.mesh)
		(t.mats as Array).append(mats)
		(t.xf as Array).append(mi.transform)
		(t.c as Array).append(mi.mesh.get_aabb().get_center())
		(t.ground as Array).append(ground)
		(t.nb as Array).append(nb)
		(t.litres as Array).append(litres)
	tpl.free()
	_tpl[model_] = t
	return t

## A MeshInstance3D of piece `i` of a template (its mesh shared, its materials set).
static func piece_mesh(t: Dictionary, i: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = String((t.names as Array)[i])
	mi.mesh = (t.meshes as Array)[i]
	mi.transform = (t.xf as Array)[i]
	var mats: Array = (t.mats as Array)[i]
	for k in mats.size():
		if mats[k] != null:
			mi.set_surface_override_material(k, mats[k])
	mi.lod_bias = 128.0
	return mi

## The shape of piece `i` of a model, worked out once.
static func piece_shape(model_: String, i: int) -> Shape3D:
	var key := "%s:%d" % [model_, i]
	var sh: Shape3D = _shapes.get(key)
	if sh == null:
		sh = _shape_of_mesh((template(model_).meshes as Array)[i])
		_shapes[key] = sh
	return sh


## Works out the pieces of a model until `until` (Time.get_ticks_usec); true once there is nothing left to do.
static func warm_some(model_: String, until: int) -> bool:
	var t := template(model_)
	for i in ((t.meshes as Array).size() if not t.is_empty() else 0):
		if not _shapes.has("%s:%d" % [model_, i]):
			if Time.get_ticks_usec() >= until:
				return false
			piece_shape(model_, i)
	return true


static func _shape_of_mesh(mesh: Mesh) -> Shape3D:
	var sh: Shape3D = mesh.create_convex_shape(true, true)
	if sh == null:
		var box := BoxShape3D.new()
		box.size = mesh.get_aabb().size.max(Vector3.ONE * 0.05)
		sh = box
	return sh

## How hard the pieces of what was broken are thrown, by the blow that broke it.
static func _speed_of(J: float, kg: float) -> float:
	return clampf(J / maxf(kg, 4.0) * 0.9, 1.2, 7.5)

## The contacts of one physics step with this prop (a blade laid flat meets it at six points, each carrying a share of the blow): their impulses are added, and the sum is the blow
## (applied once the step's contacts are all in).
func note(at: Vector3, J: float, dir: Vector3) -> void:
	var f := Engine.get_physics_frames()
	if f != _note_frame:
		_flush_note()
		_note_frame = f
	_note_at = (_note_at * _note_J + at * J) / maxf(_note_J + J, 0.0001) if _note_J + J > 0.0 else at
	_note_dir = _note_dir + dir * J
	_note_J += J
	if not _note_queued:
		_note_queued = true
		_flush_note.call_deferred()

func _flush_note() -> void:
	_note_queued = false
	var J := _note_J
	var at := _note_at
	var dir := _note_dir.normalized() if _note_dir.length() > 0.0001 else Vector3.ZERO
	_note_J = 0.0
	_note_dir = Vector3.ZERO
	if J <= 0.0 or not is_inside_tree():
		return
	# A weapon that stays against it (a man leaning on it, a blade laid on it) keeps pressing every step: that is one touch, not a hundred blows. Within a run of steps in contact
	# only what is more than the hardest so far counts, so a blow that lands counts whole and the pressing after it counts for nothing.
	if _note_frame - _ep_frame > 4:
		_ep_peak = 0.0
	_ep_frame = _note_frame
	var blow := J - _ep_peak
	_ep_peak = maxf(_ep_peak, J)
	if blow > 0.0:
		struck(at, blow, dir)

## A blow of `J` (N s) at the point `at` (world), going the way of `dir`. True when it did anything.
func struck(at: Vector3, J: float, dir: Vector3) -> bool:
	if has_meta(&"transmute_locked") and not broken:
		var sealed_prop: Variant = get_meta(&"transmute_locked")
		if is_instance_valid(sealed_prop) and sealed_prop.defend_prop(self,J):
			return false
	if broken or J < J_MIN:
		return false
	if has_meta(&"whole_hold"):   # (Ordan) a spell moves it just now: it may answer the blow (WholeMover)
		J = (get_meta(&"whole_hold") as RefCounted).by_mover(at, J, dir)
		if J < J_MIN or broken:
			return true
	if has_meta(&"joint_rust") and is_instance_valid(get_meta(&"joint_rust")) and get_meta(&"joint_rust").rust_ready(self):
		hp = 0.0
		_lost(Structure.CAUSE_BROKEN)
	var exchange_k := 1.0
	if has_meta(&"ord_entry_trade"):
		var exchange: Variant = get_meta(&"ord_entry_trade")
		if is_instance_valid(exchange) and exchange.has_method(&"entry_wear"):
			exchange_k = exchange.entry_wear(self,at)
	hp -= J * J * DAMAGE_K * exchange_k
	_hits += 1
	crowd = Smash.crowd_now()
	hit.emit(self, at, J, dir)
	RuneTrap.floor_struck(at, J)   # (a heavy blow on a floor piece under a waiting glyph breaks it: DESIGN's runes, rule 2)
	if hp <= 0.0:
		collapse(at, dir, J)
		return true
	_show_blow(at, J, dir)
	return true

## A guest's: the blow the host says it took (Match, "mapb"). It is drawn and heard as the host's was, and the prop goes when the host says it went (`gone`), never by a count of the
## guest's own (a blow that did not reach him would leave his prop standing where the host's is rubble, or the other way about).
func told(at: Vector3, J: float, dir: Vector3, gone: bool, crowd_ := 0) -> void:
	if broken:
		return
	crowd = crowd_
	if gone:
		hp = 0.0
		collapse(at, dir, J)
		return
	hp = maxf(1.0, hp - J * J * DAMAGE_K)
	_hits += 1
	_show_blow(at, J, dir)

## Gone, with nothing to see or hear of its going: for one who comes into a fight where it was broken before he came (Match, "mapb_all").
func away() -> void:
	if broken:
		return
	broken = true
	hp = 0.0
	_lost(1)
	_gone()
	broke.emit(self)

## (Ordan) It no longer holds up what rests on it: the support graph is told once (Structure.lost), and what only it held
## creaks and falls. `cause`: Structure.CAUSE_*.
func _lost(cause: int) -> void:
	if not carrying:
		return
	carrying = false
	if structure != null and is_instance_valid(structure) and node >= 0:
		structure.lost(node, cause)

## (Ordan) Its litres still on it (its pieces not yet knocked off), as a share of the whole: below masonry.carry_frac it
## stops carrying.
func _left_frac() -> float:
	if not _assembled or _chunks.is_empty():
		return 1.0
	var tot := 0.0
	var left := 0.0
	for c in _chunks:
		tot += float(c.litres)
		if c.alive:
			left += float(c.litres)
	return left / maxf(tot, 0.001)

func _check_carry() -> void:
	if structure != null and carrying and _left_frac() < Tuning.f("masonry.carry_frac"):
		_lost(2)

## (Ordan) The block leaves its place as ONE body (FallingBlock: its whole shape and mesh), from rest, to break where it
## lands. The Breakable itself is gone (its shapes, its footprint, its node). Null when it is already broken.
func fall_whole(cause: int) -> FallingBlock:
	if broken:
		return null
	broken = true
	carrying = false
	var fb := FallingBlock.make(self, cause)
	_gone()
	return fb

## What a blow that does not break it shows: dust, its sound, and the pieces nearest it knocked off.
func _show_blow(at: Vector3, J: float, dir: Vector3) -> void:
	var info: Dictionary = KINDS.get(kind, KINDS.stone)
	if masonry:
		_masonry_blow(at, J, dir, info)
		return
	_dust(at, dir, J, 0.5)
	var now := Time.get_ticks_msec() * 0.001
	if now - _last_sound > 0.15:
		_sound(at, String((info.snd as Array)[0]), clampf(J / 40.0, 0.35, 0.9))
		_last_sound = now
	# The first blow swaps it for its pieces; each blow after takes off the ones nearest it (one to three, by the blow's weight, one more under 45 per cent of its hit points), and what they held up falls.
	if (not quiet or solid_rubble) and (_assembled or visual != null or solid_rubble):
		_assemble()
		var n := 1 + int(J / 35.0)
		if hp < hp_max * 0.45:
			n += 1
		_chip(at, dir, J, mini(n, 3))
	if not broken:
		Smash.stood(self, at, J, dir)

## (Ordan) A masonry block struck and still standing: chips and dust fly from the blow (Fx specks, the material's grains),
## and only once its hit points are below masonry.chip_below_frac does each blow shed a chunk (so a strong first hit leaves
## a column drum standing and carrying: the cover rule, two strong hits). Below masonry.carry_frac of its litres it stops
## carrying.
func _masonry_blow(at: Vector3, J: float, dir: Vector3, info: Dictionary) -> void:
	_dust(at, dir, J, 0.45)
	DustFx.chips(at, dir, J, info.chip, kind)
	var now := Time.get_ticks_msec() * 0.001
	if now - _last_sound > 0.08:
		ChunkSound.burst(String(info.get("chunk", "stone")), clampi(int(J * 0.6), 2, 40), at, clampf(J / 50.0, 0.35, 0.9))
		_last_sound = now
	if hp < hp_max * Tuning.f("masonry.chip_below_frac") and (not quiet or solid_rubble):
		if structure != null:
			structure.unbatch(node)
		_assemble()
		_chip(at, dir, J, 1)
		_check_carry()
	if not broken:
		Smash.stood(self, at, J, dir)

## Every piece goes at once.
func collapse(at: Vector3, dir: Vector3, J: float) -> void:
	if broken:
		return
	broken = true
	var info: Dictionary = KINDS.get(kind, KINDS.stone)
	if masonry:
		# (Ordan) It stops carrying now; its pieces come off now, or on the next step when this step's bursts are spent
		# (structure.burst_per_tick: a blow beyond it is applied in full, its pieces follow a step later).
		_lost(3)
		if structure != null and is_instance_valid(structure) and not structure.take_burst():
			structure.defer_burst(self, at, dir, J)
			return
		burst_now(at, dir, J)
		return
	# (Ordan) A column goes over whole and breaks where it lands (FallingShaft); if it cannot (too few pieces), it bursts.
	if topples and (solid_rubble or not quiet):
		_assemble()
		if FallingShaft.fell(self, at, dir, J):
			Smash.scatter(self, at, dir, J)
			_sound(at, String((info.snd as Array)[1]), clampf(J / 60.0, 0.6, 1.0))
			_gone()
			broke.emit(self)
			return
	if _assembled or (not quiet and visual != null) or solid_rubble:
		_assemble()
	Smash.breaks(self, at, dir, J)
	_gone()
	broke.emit(self)

## (Ordan) A masonry block bursts: every piece comes off (the gameplay-sized ones as bodies, the rest as specks), with the
## release's dust and the material's chunk burst. Called by collapse, or a step later by Structure (the burst budget).
func burst_now(at: Vector3, dir: Vector3, J: float) -> void:
	if not is_inside_tree():
		return
	var info: Dictionary = KINDS.get(kind, KINDS.stone)
	if structure != null and is_instance_valid(structure):
		structure.unbatch(node)
		structure.note_burst(self)
	if not quiet or solid_rubble:
		_assemble()
		for i in _chunks.size():
			if _chunks[i].alive:
				_release(i, at, dir, J, 1.0)
	_dust(at, dir, maxf(J, 40.0), 1.4)
	DustFx.burst_cloud(global_position, info.dust, litres_total, kind)
	ChunkSound.burst(String(info.get("chunk", "stone")), int(litres_total * 8.0), at, 1.0)
	_sound(at, String((info.snd as Array)[1]), clampf(J / 80.0, 0.35, 0.8))
	Smash.scatter(self, at, dir, J)
	_gone()
	broke.emit(self)

## Remove its shapes and its footprint; the node itself goes at the end of the frame.
func _gone() -> void:
	if not quiet:
		Smash.SmashMatter.unsettle(self)
	if structure != null and is_instance_valid(structure) and node >= 0:
		structure.gone(node)
	if is_instance_valid(whole_shape):
		whole_shape.queue_free()
	for c in get_children():
		if c is CollisionShape3D:
			c.queue_free()
	if foot.size() > 0:
		obs.erase(foot)
	if is_instance_valid(visual):
		visual.queue_free()
	if is_instance_valid(_root):
		_root.queue_free()
	collision_layer = 0
	all.erase(self)
	queue_free()

## How far its body reaches from its middle (a half of its footprint's longer side).
func reach() -> float:
	if foot.size() > 0:
		return maxf(foot.max.x - foot.min.x, foot.max.y - foot.min.y) * 0.5
	return 0.6

# ---------------------------------------------------------------------------------------------- the pieces

## The render layers the whole is drawn on: its pieces stand, fly and lie in the same light it stood in. (In the courtyard and the
## library the scenery has a layer of its own, past the lamps that pick out the wizards: on the common one a struck stone turned
## white in a dark wall.)
var _layers := 1
func lit_layers() -> int:
	if not _assembled and is_instance_valid(visual):
		if visual is VisualInstance3D:
			return (visual as VisualInstance3D).layers
		for g: Node in visual.find_children("*", "GeometryInstance3D", true, false):
			return (g as VisualInstance3D).layers
	elif not _assembled and structure != null and is_instance_valid(structure) and structure.draw != null:
		return structure.draw.layers_of(node)
	return _layers

## The whole model is swapped for its pieces, each with its own shape: from now the prop is a set of lumps that can come off one by one.
func _assemble() -> void:
	if _assembled:
		return
	_layers = lit_layers()
	_assembled = true
	if not has_chunk_model:
		return
	var t := template(model)
	if t.is_empty():
		return
	_root = Node3D.new()
	_root.name = model + "_chunks"
	add_child(_root)
	if is_instance_valid(visual):
		visual.visible = false
		visual.queue_free()
		visual = null
	for i in (t.names as Array).size():
		var mi := piece_mesh(t, i)
		mi.layers = _layers
		_root.add_child(mi)
		_chunks.append({"node": mi, "c": (t.c as Array)[i], "alive": true, "ground": (t.ground as Array)[i], "nb": (t.nb as Array)[i], "litres": (t.litres as Array)[i], "shape": null})
	# The whole shape gives way to the pieces' own.
	if is_instance_valid(whole_shape):
		whole_shape.queue_free()
		whole_shape = null
	var k := float(get_meta(&"whole_size", 1.0))   # (Ordan) a spell has made it larger or smaller (WholeMover.grow)
	_root.scale = Vector3.ONE * k
	for i in _chunks.size():
		var cs := CollisionShape3D.new()
		cs.shape = sized(piece_shape(model, i), k)
		add_child(cs)
		_chunks[i].shape = cs

## (Ordan) The same solid, `k` times as large.
static func sized(s: Shape3D, k: float) -> Shape3D:
	if s == null or is_equal_approx(k, 1.0):
		return s
	var out := s.duplicate() as Shape3D
	if out is BoxShape3D:
		out.size *= k
	elif out is ConvexPolygonShape3D:
		var pts := PackedVector3Array()
		for p: Vector3 in (s as ConvexPolygonShape3D).points:
			pts.append(p * k)
		out.points = pts
	elif out is SphereShape3D:
		out.radius *= k
	elif out is CylinderShape3D or out is CapsuleShape3D:
		out.radius *= k
		out.height *= k
	return out

func _alive_count() -> int:
	var n := 0
	for c in _chunks:
		if c.alive:
			n += 1
	return n

## Up to `n` of the pieces nearest the blow come off; whatever they held up comes after them.
func _chip(at: Vector3, dir: Vector3, J: float, n: int) -> void:
	if _chunks.is_empty():
		return
	var local := to_local(at) / float(get_meta(&"whole_size", 1.0))
	var order := []
	for i in _chunks.size():
		if _chunks[i].alive:
			order.append([(_chunks[i].c as Vector3).distance_to(local), i])
	order.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	if topples:
		# (Ordan) A column is not undercut by one blow (DESIGN "כל מחסה נשבר בשתי פגיעות חזקות"): a chip never takes a
		# piece the rest stands on (the foot, or the last drum that carries the shaft); the next nearest goes instead. The
		# column goes over when its hit points are gone (collapse: FallingShaft).
		var took := 0
		for k in order.size():
			if took >= n:
				break
			var i := int(order[k][1])
			_chunks[i].alive = false
			var keystone := not _unheld().is_empty()
			_chunks[i].alive = true
			if keystone:
				continue
			_release(i, at, dir, J, 0.7)
			took += 1
	else:
		for k in mini(n, order.size()):
			_release(int(order[k][1]), at, dir, J, 0.7)
	_let_fall(at, dir, J)
	if _alive_count() <= maxi(1, _chunks.size() / 5):
		collapse(at, dir, J)

## Pieces that no longer reach the ground through the pieces that are left fall.
func _let_fall(at: Vector3, dir: Vector3, J: float) -> void:
	var loose := _unheld()
	# (Ordan) A column whose shaft has lost what held it (two pieces and more at once) does not come down as loose
	# drums: it goes over whole from what is left (collapse -> FallingShaft).
	if topples and not broken and loose.size() >= 2:
		collapse(at, dir, J)
		return
	for i in loose:
		_release(i, at, dir, J * 0.25, 0.6)

## The live pieces that no longer reach the ground through the live pieces (the chunks' "n" neighbours), in order.
func _unheld() -> Array:
	var held := {}
	var queue := []
	for i in _chunks.size():
		if _chunks[i].alive and _chunks[i].ground:
			held[i] = true
			queue.append(i)
	while not queue.is_empty():
		var i: int = queue.pop_back()
		for j in _chunks[i].nb:
			if j < _chunks.size() and _chunks[j].alive and not held.has(j):
				held[j] = true
				queue.append(j)
	var out := []
	for i in _chunks.size():
		if _chunks[i].alive and not held.has(i):
			out.append(i)
	return out

## (Ordan) A piece burnt through falls off where it is, barely pushed (PropFire: chunks charred past the end). What it held
## up comes after it as usual.
func burn_away(i: int) -> void:
	if has_meta(&"stone_span") and kind == "stone":
		return
	if i < 0 or i >= _chunks.size() or not _chunks[i].alive:
		return
	var at: Vector3 = to_global(_chunks[i].c)
	_release(i, at, Vector3.DOWN, J_MIN, 0.1)
	_let_fall(at, Vector3.DOWN, J_MIN)
	_check_carry()
	if _alive_count() == 0 and not broken:
		broken = true
		_lost(4)
		_gone()
		broke.emit(self)

## One piece becomes a body of its own, thrown away from the blow.
func _release(i: int, at: Vector3, dir: Vector3, J: float, spread: float) -> void:
	var c: Dictionary = _chunks[i]
	if not c.alive:
		return
	c.alive = false
	if is_instance_valid(c.shape):
		(c.shape as CollisionShape3D).queue_free()
	var mi: MeshInstance3D = c.node
	if not is_instance_valid(mi):
		return
	if Smash.row_off(self, i, at, dir):
		mi.queue_free()
		return
	var info: Dictionary = KINDS.get(kind, KINDS.stone)
	var k := float(get_meta(&"whole_size", 1.0))
	var kg := maxf(0.3, float(c.litres) * float(info.density)) * k * k
	var com: Vector3 = (c.c as Vector3) * k
	if masonry and float(c.litres) < Tuning.f("debris.gameplay_litres"):
		# (Ordan) Too small to matter to play: drawn specks where it was, flung the way it would have flown; no body.
		var p0: Vector3 = to_global(com)
		var away := (p0 - at)
		away = away.normalized() if away.length() > 0.01 else dir
		DustFx.specks(p0, away, float(c.litres), info.chip, J)
		mi.queue_free()
		return
	var piece := Piece.new()
	piece.collision_layer = LAYER_RUBBLE
	# (Solid to a man, a weapon and the dead too, as the prop was: user, the pieces were "transparent", a man walked through the rubble. Still a piece at rest is fixed, a static
	# body: what lies about costs the solver what a step on the sand does.)
	piece.collision_mask = VoxelPart.LAYER_WORLD | LAYER_RUBBLE | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_CORPSE
	piece.mass = kg
	piece.continuous_cd = true
	piece.linear_damp = 0.4
	piece.angular_damp = 1.4
	var pm := PhysicsMaterial.new()
	pm.friction = 1.0
	pm.bounce = 0.05
	piece.physics_material_override = pm
	var holder: Node = _pieces_of if is_instance_valid(_pieces_of) else get_parent()
	holder.add_child(piece)
	piece.global_transform = global_transform * Transform3D(Basis(), com)
	mi.get_parent().remove_child(mi)
	piece.add_child(mi)
	mi.position = -com
	mi.scale *= k
	var cs := CollisionShape3D.new()
	cs.shape = sized(_shapes.get("%s:%d" % [model, i]), k)
	cs.position = -com
	piece.add_child(cs)
	# Away from the blow, up a little, spinning: by the blow's weight and by how heavy the piece is. (A generator of its own: the same on every peer, and no draw of the game's.)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%d:%d" % [pid, i, _hits])
	var out := (piece.global_position - at)
	out.y = 0.0
	out = out.normalized() if out.length() > 0.01 else dir
	var v := (out * 0.6 + dir.normalized() * 0.5 * (1.0 if dir.length() > 0.01 else 0.0)).normalized() * _speed_of(J, kg) * spread
	v.y += 1.0 + rng.randf() * 1.2 * spread
	piece.linear_velocity = v
	piece.angular_velocity = Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * 9.0 * spread
	if masonry:
		piece.set_meta("kind", kind)
		piece.set_meta("litres", float(c.litres))
		piece.add_to_group("ammo")
		ChunkSound.knocker(piece, String(info.get("chunk", "stone")), float(c.litres))
	_let_go(i, piece, at, dir, J)
	Debris.count(piece)

## (Ordan) A piece has just come off, its place and speed set: a prop with a script of its own may give it its own mass and way.
func _let_go(_i: int, _piece: Piece, _at: Vector3, _dir: Vector3, _J: float) -> void:
	pass

## Over the cap (CAP, CAP_LOW on low quality), the oldest pieces go. (Ordan) Never a piece marked "cover" (a fallen
## column's stump and long pieces, FallingShaft): they are the cover the fight is played around, a few per column, and
## the chips go before them.
## (Kept for callers that count no new piece; Debris.count does the same when one is added.)
static func trim() -> void:
	var cap := CAP_LOW if (Fx.current != null and Fx.current.quality == "low") else CAP
	var k := 0
	while pieces.size() > cap and k < pieces.size():
		var old = pieces[k]
		if is_instance_valid(old) and (old as Node).has_meta("cover"):
			k += 1
			continue
		pieces.remove_at(k)
		if is_instance_valid(old):
			(old as Node).queue_free()

# ---------------------------------------------------------------------------------------------- the look and the sound

func _dust(at: Vector3, dir: Vector3, J: float, big: float) -> void:
	if quiet or Fx.current == null:
		return
	var info: Dictionary = KINDS.get(kind, KINDS.stone)
	var away := (-dir.normalized() + Vector3(0, 0.6, 0)).normalized() if dir.length() > 0.01 else Vector3.UP
	Fx.current.burst("dust", at, int(clampf(J * 0.25 * big, 4.0, 40.0)), away, 0.6 + 0.4 * big, info.dust)
	Fx.current.burst("debris", at, int(clampf(J * 0.2 * big, 3.0, 26.0)), away, 0.7 + J / 90.0, info.chip)

func _sound(at: Vector3, snd: String, gain: float) -> void:
	if quiet or Sfx == null:
		return
	Sfx.play(snd, at, gain)
