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
const LAYER_RUBBLE := 32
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
	"marble": {"hp": 300.0, "density": 2.7, "dust": Color(0.86, 0.83, 0.77, 0.5), "chip": Color(0.9, 0.87, 0.8), "snd": ["crunch", "thud"]},
	"stone": {"hp": 420.0, "density": 2.5, "dust": Color(0.66, 0.62, 0.55, 0.5), "chip": Color(0.62, 0.58, 0.5), "snd": ["crunch", "thud"]},
	"wood": {"hp": 140.0, "density": 0.6, "dust": Color(0.6, 0.46, 0.3, 0.35), "chip": Color(0.55, 0.38, 0.2), "snd": ["chop", "crunch"]},
	"straw": {"hp": 56.0, "density": 0.15, "dust": Color(0.85, 0.72, 0.4, 0.4), "chip": Color(0.88, 0.75, 0.3), "snd": ["thump", "slap"]},
	"clay": {"hp": 32.0, "density": 1.6, "dust": Color(0.78, 0.5, 0.35, 0.4), "chip": Color(0.8, 0.42, 0.25), "snd": ["shatter", "shatter"]},
	# (Ordan: the ice of a spell wall. Light, brittle, it cracks and shatters; the wall that uses it sets its own hp_mul.)
	"ice": {"hp": 240.0, "density": 0.92, "dust": Color(0.85, 0.93, 1.0, 0.45), "chip": Color(0.8, 0.92, 1.0), "snd": ["crack", "shatter"]},
}

static var all: Array = []        # every whole or part-broken prop of the scene
static var pieces: Array = []     # the pieces lying about, oldest first
static var quiet := false         # a headless match draws and plays nothing
static var _shapes := {}          # "model:index" -> the piece's convex shape (made once)

## One of the lumps: a body of its own on the rubble's layer, still after a while and then fixed where it lies (a frozen body costs the solver nothing).
class Piece extends RigidBody3D:
	var still := 0.0
	var age := 0.0

	func _physics_process(dt: float) -> void:
		age += dt
		if global_position.y < -4.0:
			queue_free()
			return
		if linear_velocity.length_squared() < 0.0025 and angular_velocity.length_squared() < 0.01:
			still += dt
		else:
			still = 0.0
		# At rest for a second, or whatever it is doing after seven (a piece rolling on, or shoved about by the heap): fixed where it is.
		if still > 1.0 or age > 7.0:
			freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			freeze = true
			set_physics_process(false)

	func _exit_tree() -> void:
		Breakable.pieces.erase(self)

signal hit(prop: Breakable, at: Vector3, J: float, dir: Vector3)   # a blow it took (the host's: told to the guests)
signal broke(prop: Breakable)

var model := ""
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

## `shape` (at `shape_at`, in the prop's frame) is what a man runs into; `foot` is its entry in `obs` (removed when the prop is as good as gone).
static func make(holder: Node3D, model_: String, kind_: String, at: Vector3, yaw: float, shape: Shape3D, shape_at: Vector3, obs_: Array, foot_: Dictionary, visuals: bool, hp_mul := 1.0) -> Breakable:
	var b := Breakable.new()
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
	holder.add_child(b)
	b.position = at
	b.rotation.y = yaw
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
	var tpl := VoxelArt.make(model_ + "_chunks")
	if tpl == null:
		return
	var names := []
	var by := {}
	for ch in tpl.get_children():
		if ch is MeshInstance3D:
			names.append(String(ch.name))
			by[String(ch.name)] = ch
	names.sort()   # (as Strings: a StringName sorts by where it is interned, not by its letters; see _assemble)
	for i in names.size():
		_shapes["%s:%d" % [model_, i]] = _shape_of(by[names[i]] as MeshInstance3D)
	tpl.free()

static func _shape_of(mi: MeshInstance3D) -> Shape3D:
	var sh: Shape3D = mi.mesh.create_convex_shape(true, true)
	if sh == null:
		var box := BoxShape3D.new()
		box.size = mi.mesh.get_aabb().size.max(Vector3.ONE * 0.05)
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
	if broken or J < J_MIN:
		return false
	hp -= J * J * DAMAGE_K    # (what a blow does goes up with its square, as its energy does: a heavy hammer breaks what a sword only chips)
	_hits += 1
	hit.emit(self, at, J, dir)
	RuneTrap.floor_struck(at, J)   # (a heavy blow on a floor piece under a waiting glyph breaks it: DESIGN's runes, rule 2)
	if hp <= 0.0:
		collapse(at, dir, J)
		return true
	_show_blow(at, J, dir)
	return true

## A guest's: the blow the host says it took (Match, "mapb"). It is drawn and heard as the host's was, and the prop goes when the host says it went (`gone`), never by a count of the
## guest's own (a blow that did not reach him would leave his prop standing where the host's is rubble, or the other way about).
func told(at: Vector3, J: float, dir: Vector3, gone: bool) -> void:
	if broken:
		return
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
	_gone()
	broke.emit(self)

## What a blow that does not break it shows: dust, its sound, and the pieces nearest it knocked off.
func _show_blow(at: Vector3, J: float, dir: Vector3) -> void:
	var info: Dictionary = KINDS.get(kind, KINDS.stone)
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

## Every piece goes at once.
func collapse(at: Vector3, dir: Vector3, J: float) -> void:
	if broken:
		return
	broken = true
	var info: Dictionary = KINDS.get(kind, KINDS.stone)
	# (Ordan) A column goes over whole and breaks where it lands (FallingShaft); if it cannot (too few pieces), it bursts.
	if topples and (solid_rubble or not quiet):
		_assemble()
		if FallingShaft.fell(self, at, dir, J):
			_dust(at, dir, maxf(J, 40.0), 1.0)
			_sound(at, String((info.snd as Array)[1]), clampf(J / 60.0, 0.6, 1.0))
			_gone()
			broke.emit(self)
			return
	if _assembled or (not quiet and visual != null) or solid_rubble:
		_assemble()
		var live := []
		for i in _chunks.size():
			if _chunks[i].alive:
				live.append(i)
		for i in live:
			_release(i, at, dir, J, 1.0)
	_dust(at, dir, maxf(J, 40.0), 1.6)
	_sound(at, String((info.snd as Array)[1]), clampf(J / 60.0, 0.6, 1.0))
	_sound(at, String((info.snd as Array)[0]), 0.7)
	_gone()
	broke.emit(self)

## Remove its shapes and its footprint; the node itself goes at the end of the frame.
func _gone() -> void:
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

## The whole model is swapped for its pieces, each with its own shape: from now the prop is a set of lumps that can come off one by one.
func _assemble() -> void:
	if _assembled:
		return
	_assembled = true
	var tpl := VoxelArt.make(model + "_chunks")
	if tpl == null:
		return
	_root = tpl
	add_child(_root)
	if is_instance_valid(visual):
		visual.visible = false
		visual.queue_free()
		visual = null
	var named := {}
	for ch in _root.get_children():
		if ch is MeshInstance3D:
			named[String(ch.name)] = ch
	# (Ordan fix: by the names' letters, as Strings. A node's name is a StringName, and an Array of StringNames sorts by
	# where each was interned, not by its letters: the pieces came in an order that depended on what the process had done
	# before (the same fall landed 0.9 m apart after other tests), and piece i was not the piece the "n" neighbours of the
	# chunk names count by, so what held what up (_let_fall) was read wrong.)
	var names: Array = named.keys()
	names.sort()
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
		var ab: AABB = mi.mesh.get_aabb()
		_chunks.append({"node": mi, "c": ab.get_center(), "alive": true, "ground": ground, "nb": nb, "litres": litres, "shape": null})
	# The whole shape gives way to the pieces' own.
	if is_instance_valid(whole_shape):
		whole_shape.queue_free()
		whole_shape = null
	for i in _chunks.size():
		var key := "%s:%d" % [model, i]
		var sh: Shape3D = _shapes.get(key)
		if sh == null:
			sh = _shape_of(_chunks[i].node as MeshInstance3D)
			_shapes[key] = sh
		var cs := CollisionShape3D.new()
		cs.shape = sh
		add_child(cs)
		_chunks[i].shape = cs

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
	var local := to_local(at)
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
	if i < 0 or i >= _chunks.size() or not _chunks[i].alive:
		return
	var at: Vector3 = to_global(_chunks[i].c)
	_release(i, at, Vector3.DOWN, J_MIN, 0.1)
	_let_fall(at, Vector3.DOWN, J_MIN)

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
	var info: Dictionary = KINDS.get(kind, KINDS.stone)
	var kg := maxf(0.3, float(c.litres) * float(info.density))
	var com: Vector3 = c.c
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
	var cs := CollisionShape3D.new()
	cs.shape = _shapes.get("%s:%d" % [model, i])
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
	pieces.append(piece)
	trim()

## Over the cap (CAP, CAP_LOW on low quality), the oldest pieces go. (Ordan) Never a piece marked "cover" (a fallen
## column's stump and long pieces, FallingShaft): they are the cover the fight is played around, a few per column, and
## the chips go before them.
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
