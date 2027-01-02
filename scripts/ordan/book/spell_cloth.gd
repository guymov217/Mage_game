extends Node3D
## A spell's cloth as a thing: what book_paint.gd cuts, and its signs standing up out of their dark seats in the order of the hand. It
## knows no page and no hand: whoever carries it sets its transform. Its upper left corner lies at the origin, its front looks to +Z.
##   dress(all, size, which, dims, opts)     all: Paint.cloths(..); the rest as in Paint.cut. opts.cell: metres; opts.one: a single
##                        still mesh (always so for "list" and "ribbon"); opts.glow: how much of its own light the cloth has (a dark hall)
##   warm(..)             the same arguments: cuts it on another thread beforehand
##   begin(whole_s)       the signs stand up, whole after `whole_s`: WHOLE_S at the lectern, FIGHT_S in battle. Two leaves that hold one
##                        spell between them begin together: each knows when its own signs' turn is
##   lie()                everything lies in its place, now           moving() -> bool
##   tick(dt) -> Array    moves them; returns the pieces that came to lie in this frame (for a sound, a jump of the leaf)
const Paint := preload("res://scripts/ordan/book/book_paint.gd")
const WHOLE_S := 0.45
const FIGHT_S := 0.25
const STEEP := 62.0                                # degrees: how far a sign stands up
const OWN_COLOUR := 0.62
const RISE := 0.38                                 # the share of its time in which it does
const WHEN := [[[0.11, 0.80]], [[0.11, 0.60], [0.60, 1.0]], [[0.11, 0.44], [0.44, 0.71], [0.71, 1.0]]]          # of the whole: for one, two, three pieces
const KEEP := 90
static var _cut := {}                              # what is cut stays a while
static var _jobs := {}                             # key -> the thread that is cutting it
static var _lock := Mutex.new()
var spell := []
var _nodes := {}                                   # piece -> MeshInstance3D
var _hinges := {}                                  # piece -> [pivot, axis]
var _order := []
var _clock := -1.0
var _whole := WHOLE_S


static func key_of(all: Array, size: String, which: int, dims: Vector2i, opts: Dictionary) -> String:
	return "%s %s %d %s %s %s %s" % [all.map(func(c: Dictionary) -> String: return c.key), size, which, dims, opts.get("ending", true), opts.get("cell", 0.0), opts.get("one", false)]


## Cuts it and keeps it, without showing it: {"base": mesh, "pieces": {piece: [mesh, pivot, axis]}, "seam": column}.
static func prepare(all: Array, size: String, which := -1, dims := Vector2i.ZERO, opts := {}) -> Dictionary:
	var key := key_of(all, size, which, dims, opts)
	if _jobs.has(key):
		WorkerThreadPool.wait_for_task_completion(_jobs[key])
		_jobs.erase(key)
	_lock.lock()
	var had: Variant = _cut.get(key)
	_lock.unlock()
	if had != null:
		return had
	return _make(key, all, size, which, dims, opts)


## Is it there already?
static func ready(all: Array, size: String, which := -1, dims := Vector2i.ZERO, opts := {}) -> bool:
	_lock.lock()
	var there := _cut.has(key_of(all, size, which, dims, opts))
	_lock.unlock()
	return there


## Has it cut on another thread, before anybody asks for it: nothing stands still when a page is turned.
static func warm(all: Array, size: String, which := -1, dims := Vector2i.ZERO, opts := {}) -> void:
	for key: String in _jobs.keys():
		if WorkerThreadPool.is_task_completed(_jobs[key]):
			WorkerThreadPool.wait_for_task_completion(_jobs[key])
			_jobs.erase(key)
	var key := key_of(all, size, which, dims, opts)
	_lock.lock()
	var had := _cut.has(key)
	_lock.unlock()
	if all.is_empty() or had or _jobs.has(key):
		return
	_jobs[key] = WorkerThreadPool.add_task(_make.bind(key, all, size, which, dims, opts))


static func _make(key: String, all: Array, size: String, which: int, dims: Vector2i, opts: Dictionary) -> Dictionary:
	var r := Paint.cut(all, size, which, dims, opts)
	r.cell = opts.get("cell", r.cell)
	var made := {"pieces": {}, "seam": r.seam}
	if size in ["list", "ribbon"] or opts.get("one", false):
		made.base = r.mesh(Vector3.ZERO, -1)
	else:
		made.base = r.mesh()
		for piece: int in r.pieces():
			var on: Paint.Relief = r.over[piece]
			on.cell = r.cell
			made.pieces[piece] = [on.mesh(), Vector3(on.origin.x, -on.origin.y, 0) * r.cell, Vector3(on.lean.x, -on.lean.y, 0).cross(Vector3.BACK).normalized()]
	_lock.lock()
	_cut[key] = made
	while _cut.size() > KEEP:
		_cut.erase(_cut.keys()[0])
	_lock.unlock()
	return made


func dress(all: Array, size: String, which := -1, dims := Vector2i.ZERO, opts := {}) -> void:
	for c in get_children():
		c.queue_free()
	_nodes.clear()
	_hinges.clear()
	_clock = -1.0
	spell = all
	if all.is_empty():
		return
	var made := prepare(all, size, which, dims, opts)
	var stuff := VoxelArt.material("cloth@%s" % (opts.get("cell", Paint.Relief.CELL) * 100.0))
	if opts.has("glow"):
		stuff = stuff.duplicate()
		stuff.set_shader_parameter("emission", opts.glow)
	_show(made.base, stuff)
	for piece: int in made.pieces:
		_nodes[piece] = _show(made.pieces[piece][0], stuff.duplicate())
		_nodes[piece].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		_hinges[piece] = made.pieces[piece].slice(1)
	_order = [Paint.SIGN_A] + ([Paint.SIGN_B] if all.size() > 1 else []) + ([Paint.ENDING] if opts.get("ending", true) else [])


func _show(mesh: Mesh, stuff: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = stuff
	add_child(node)
	return node


func begin(whole_s := WHOLE_S) -> void:
	_whole = whole_s
	_clock = 0.0
	_pose()


func lie() -> void:
	_clock = -1.0
	for piece: int in _nodes:
		_nodes[piece].transform = Transform3D.IDENTITY
		_nodes[piece].visible = true
		_nodes[piece].material_override.set_shader_parameter("emission", 0.0)


func moving() -> bool:
	return _clock >= 0.0


func tick(dt: float) -> Array:
	if _clock < 0.0:
		return []
	var was := _clock
	_clock += dt
	var down := []
	for piece: int in _nodes:
		var end: float = _turn(piece)[1] * _whole
		if was < end and _clock >= end:
			down.append(piece)
	if _clock >= _whole:
		lie()
	else:
		_pose()
	return down


func _turn(piece: int) -> Array:
	return WHEN[_order.size() - 1][maxi(0, _order.find(piece))]


## Every sign lies flat in the bottom of its seat until its turn, comes up out of it over its near edge and drops.
func _pose() -> void:
	for piece: int in _nodes:
		var turn := _turn(piece)
		var u := clampf((_clock / _whole - turn[0]) / (turn[1] - turn[0]), 0.0, 1.0)
		var up := minf(u / RISE, 1.0)
		var angle := sin(up * PI * 0.5) if u < RISE else 1.0 - pow((u - RISE) / (1.0 - RISE), 2.0)
		var node: MeshInstance3D = _nodes[piece]
		node.visible = u > 0.0
		var face := Basis(_hinges[piece][1], deg_to_rad(STEEP) * angle) * Vector3.BACK
		# (standing up it turns its face out of the light: it keeps its own colour all the same)
		node.material_override.set_shader_parameter("emission", OWN_COLOUR * (maxf(0.0, -face.y) + 0.35 * absf(face.x)))
		var hinge: Array = _hinges[piece]
		var at := Transform3D(Basis(hinge[1], deg_to_rad(STEEP) * angle), hinge[0])
		node.transform = at * Transform3D(Basis.from_scale(Vector3(1, 1, maxf(up, 0.02))), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -hinge[0])
