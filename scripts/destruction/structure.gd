class_name Structure
extends Node
## A map's structure (docs/tech/destruction.md sections 6 and 7): every masonry block, floor tile, prop and hanging thing
## is a sleeping Breakable (a StaticBody3D: no solver cost) and a node of one support graph (StructureGraph). When one
## stops carrying (broken, burnt through, chipped below masonry.carry_frac, gone to fall), what it alone held up is
## found by the graph's local search and goes through the beats of a collapse:
##   CREAK   structure.creak_s (arches, lintels, slabs, joists: structure.creak_arch_s): it still holds what it holds; it
##           shifts down masonry.creak_shift_m and tilts masonry.creak_tilt_deg, dust trickles from its joints, it groans;
##   QUEUED  then, in order (creak end, the order it creaked in, node id), at most structure.wake_per_tick a step wake:
##   FALLING a block falls whole (Breakable.fall_whole -> FallingBlock); the drums of a column or the parts of a statue
##           above a lost one go over as ONE body (FallingShaft.fell_stack), one wake;
##   GONE    broken, burst, or fallen.
## Bursts share structure.burst_per_tick a step (a blow beyond it applies in full; its pieces come off a step later).
## Deterministic: ids, queues and orders are integers; timing is counted in physics steps, never the clock (section 6.5).
## One per map, after Matter (process_physics_priority 12). Also owns the map's Debris (the live and lying budgets).

const SLEEP := 0
const CREAK := 1
const QUEUED := 2
const FALLING := 3
const GONE := 5

const CAUSE_AWAY := 1
const CAUSE_CHIPPED := 2
const CAUSE_BROKEN := 3
const CAUSE_BURNT := 4
const CAUSE_FELL := 5

## Families that creak the longer while (what spans: the cascade reads from the break outward).
const SPANS := ["lintel", "voussoir", "keystone", "spandrel", "slab", "joist", "board_panel"]

static var current: Structure = null

var graph := StructureGraph.new()
var blocks: Array = []                  # node id -> Breakable (null once gone)
var family := PackedStringArray()
var stack_of := PackedInt32Array()
var state := PackedByteArray()
var creak_end := PackedInt32Array()      # the step its creak ends
var creak_len := PackedInt32Array()
var order := PackedInt32Array()          # the order it began to creak in
var stacks: Array = []                   # stack index -> PackedInt32Array, bottom first
var tick := 0
var events: Array = []                   # [step, what, node, n] in the order they happened (determinism tests)
var draw: MasonryDraw = null
var debris: Debris = null
var drawn := false
var wakes_max := 0                       # most wakes in one step (tests, the probe)
var bursts_max := 0
var wakes_total := 0
var falls_total := 0
var last_us := 0                         # this step's own script cost (wakes, deferred bursts, creaks)
var max_us := 0
var _creaking: Array[int] = []
var _queue: Array[int] = []
var _bursts := 0
var _deferred: Array = []                # [Breakable, at, dir, J]
var _order_n := 0
var _push := {}                          # node -> the way it is pushed over (from the blow that started its fall)
var _base := {}                          # node -> its transform before it creaked
var _weak: Array[int] = []               # chipped below carry_frac: still there, carrying nothing
var _groan_tick := -1


static func attach(holder: Node, drawn_: bool) -> Structure:
	var s := Structure.new()
	s.name = "Structure"
	s.drawn = drawn_
	holder.add_child(s)
	s.debris = Debris.attach(holder)
	if drawn_:
		s.draw = MasonryDraw.new()
		s.draw.name = "MasonryDraw"
		s.draw.block_of = func(m: int) -> Breakable:
			var b = s.blocks[m] if m >= 0 and m < s.blocks.size() else null
			return b if b is Breakable and is_instance_valid(b) else null
		holder.add_child(s.draw)
	return s


func _ready() -> void:
	current = self
	process_physics_priority = 12


func _exit_tree() -> void:
	if current == self:
		current = null


## `b` joins the graph (build order = node id). Returns its id.
func register(b: Breakable, rests: PackedInt32Array, need: int, group := -1, grounded := false, hangs := PackedInt32Array(), sides := PackedInt32Array(), fam := "", stack := -1) -> int:
	var id := graph.add(rests, need, group, grounded, hangs, sides)
	blocks.append(b)
	family.append(fam)
	stack_of.append(stack)
	state.append(SLEEP)
	creak_end.append(0)
	creak_len.append(0)
	order.append(0)
	if b != null:
		b.structure = self
		b.node = id
		b.hit.connect(_on_hit)
	return id


## The graph made whole (reverse links, groups): the nodes not held at build (empty for a valid map).
func finalize() -> PackedInt32Array:
	return graph.finalize()


func size() -> int:
	return blocks.size()


func _on_hit(b: Breakable, _at: Vector3, _J: float, dir: Vector3) -> void:
	if b.node >= 0 and dir.length() > 0.01:
		_push[b.node] = dir.normalized()


## Node `n` stops carrying (Breakable._lost). What only it held creaks.
func lost(n: int, cause: int) -> void:
	if n < 0 or n >= blocks.size():
		return
	events.append([tick, "lost", n, cause])
	if cause == CAUSE_CHIPPED:
		_weak.append(n)
	elif state[n] < FALLING:
		state[n] = GONE
	var dir: Vector3 = _push.get(n, Vector3.ZERO)
	var fall := graph.lose(n)
	for f in fall:
		if not _push.has(f):
			_push[f] = dir
		_creak(f)
	_check_weak()


## A chipped block (carrying nothing) with nothing left under it creaks too.
func _check_weak() -> void:
	for w in _weak.duplicate():
		if state[w] != SLEEP:
			_weak.erase(w)
			continue
		if graph.grounded[w] == 1:
			continue
		var ok := false
		for r in graph.rests_on[w]:
			if graph.alive[r] == 1 and graph.held[r] == 1:
				ok = true
		for h in graph.hangs[w]:
			if graph.alive[h] == 1 and graph.held[h] == 1:
				ok = true
		if not ok:
			_weak.erase(w)
			_creak(w)


func _creak(f: int) -> void:
	if state[f] != SLEEP:
		return
	var b: Breakable = blocks[f]
	if b == null or not is_instance_valid(b) or b.broken:
		state[f] = GONE
		return
	var hz := Engine.physics_ticks_per_second
	var secs := Tuning.f("structure.creak_arch_s") if SPANS.has(family[f]) or graph.group[f] >= 0 else Tuning.f("structure.creak_s")
	state[f] = CREAK
	creak_end[f] = tick + maxi(1, int(ceil(secs * hz)))
	# What rests on (or hangs from) a creaking block waits for it: the cascade goes from the break outward, never the
	# top first. (lose() gives supports before what they carry, so theirs are set.)
	for r in graph.rests_on[f]:
		if state[r] == CREAK or state[r] == QUEUED:
			creak_end[f] = maxi(creak_end[f], creak_end[r])
	for r in graph.hangs[f]:
		if state[r] == CREAK or state[r] == QUEUED:
			creak_end[f] = maxi(creak_end[f], creak_end[r])
	creak_len[f] = creak_end[f] - tick
	order[f] = _order_n
	_order_n += 1
	_creaking.append(f)
	events.append([tick, "creak", f, 0])
	_base[f] = b.global_transform
	if drawn:
		unbatch(f)
		var info: Dictionary = Breakable.KINDS.get(b.kind, Breakable.KINDS.stone)
		DustFx.trickle(_box_of(b), info.dust, secs)
		if _groan_tick != tick:
			_groan_tick = tick
			ChunkSound.groan(String(info.get("chunk", "stone")), b.global_position, secs, 0.7)


## The block's solid box, in the world.
func _box_of(b: Breakable) -> AABB:
	return b.global_transform * b.local_box


func _physics_process(_dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	tick += 1
	_bursts = 0
	# The bursts the last step's budget held over.
	var burst_max := Tuning.i("structure.burst_per_tick")
	while not _deferred.is_empty() and _bursts < burst_max:
		var d: Array = _deferred.pop_front()
		_bursts += 1
		if is_instance_valid(d[0]):
			(d[0] as Breakable).burst_now(d[1], d[2], d[3])
	# Creaks that are over join the queue; the others lean on.
	var still: Array[int] = []
	var ended: Array[int] = []
	for f in _creaking:
		if state[f] != CREAK:
			continue
		if tick >= creak_end[f]:
			state[f] = QUEUED
			ended.append(f)
		else:
			still.append(f)
			_lean(f)
	_creaking = still
	if not ended.is_empty():
		_queue.append_array(ended)
		_queue.sort_custom(func(a: int, b: int) -> bool:
			if creak_end[a] != creak_end[b]:
				return creak_end[a] < creak_end[b]
			if order[a] != order[b]:
				return order[a] < order[b]
			return a < b)
	var w := 0
	var wake_max := Tuning.i("structure.wake_per_tick")
	while w < wake_max and not _queue.is_empty():
		var f: int = _queue.pop_front()
		if state[f] != QUEUED:
			continue
		if _wake(f):
			w += 1
	wakes_total += w
	wakes_max = maxi(wakes_max, w)
	bursts_max = maxi(bursts_max, _bursts)
	last_us = Time.get_ticks_usec() - t0
	max_us = maxi(max_us, last_us)


## The creak's look: it settles masonry.creak_shift_m and tilts masonry.creak_tilt_deg away from the push, eased in.
func _lean(f: int) -> void:
	if not drawn:
		return
	var b: Breakable = blocks[f]
	if b == null or not is_instance_valid(b) or not _base.has(f):
		return
	var t := 1.0 - float(creak_end[f] - tick) / float(maxi(1, creak_len[f]))
	t = t * t * (3.0 - 2.0 * t)
	var dir: Vector3 = _push.get(f, Vector3.ZERO)
	dir.y = 0.0
	var axis := Vector3.UP.cross(dir.normalized()) if dir.length() > 0.01 else Vector3.RIGHT
	var base: Transform3D = _base[f]
	var tilt := Basis(axis.normalized(), deg_to_rad(Tuning.f("masonry.creak_tilt_deg")) * t)
	b.global_transform = Transform3D(tilt * base.basis, base.origin - Vector3(0, Tuning.f("masonry.creak_shift_m") * t, 0))


## A queued node falls: a stack goes over as one, a block falls whole. False when it is already gone.
func _wake(f: int) -> bool:
	var b: Breakable = blocks[f]
	if b == null or not is_instance_valid(b) or b.broken:
		state[f] = GONE
		return false
	if _base.has(f):
		b.global_transform = _base[f]   # (from where it stood: the creak's lean was a look)
	var dir: Vector3 = _push.get(f, Vector3.ZERO)
	if stack_of[f] >= 0:
		var ids := PackedInt32Array()
		var on := false
		for m in (stacks[stack_of[f]] as PackedInt32Array):
			if m == f:
				on = true
			if on and (state[m] == CREAK or state[m] == QUEUED):
				ids.append(m)
		var bs := []
		for m in ids:
			state[m] = FALLING
			graph.alive[m] = 0
			if _base.has(m) and is_instance_valid(blocks[m]):
				(blocks[m] as Breakable).global_transform = _base[m]
			bs.append(blocks[m])
		if dir.length() < 0.01:
			dir = _fallback_dir(f)
		events.append([tick, "stack", f, ids.size()])
		falls_total += ids.size()
		_release_fx(b)
		FallingShaft.fell_stack(bs, b.global_position, dir, Tuning.f("cover.strong_hit_J"))
		return true
	state[f] = FALLING
	graph.alive[f] = 0
	events.append([tick, "fall", f, 0])
	falls_total += 1
	_release_fx(b)
	var fb := b.fall_whole(CAUSE_FELL)
	if fb != null and dir.length() > 0.01:
		fb.linear_velocity = Vector3(dir.x, 0.0, dir.z).normalized() * Tuning.f("masonry.fall_push_mps") if Vector3(dir.x, 0.0, dir.z).length() > 0.01 else Vector3.ZERO
	return true


## A stack pushed by nothing (its loss had no blow: a burn, a far blast) goes over away from the map's middle.
func _fallback_dir(f: int) -> Vector3:
	var b: Breakable = blocks[f]
	var d := b.global_position
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else Vector3(1, 0, 0)


## The release: a dust curtain from the gap and a sharp crack tick.
func _release_fx(b: Breakable) -> void:
	if not drawn:
		return
	var info: Dictionary = Breakable.KINDS.get(b.kind, Breakable.KINDS.stone)
	DustFx.curtain(_box_of(b), info.dust)
	ChunkSound.grain(String(info.get("chunk", "stone")), "s", b.global_position, 0.6, 1 + b.node % 4)


## A burst may come off this step (structure.burst_per_tick).
func take_burst() -> bool:
	if _bursts < Tuning.i("structure.burst_per_tick"):
		_bursts += 1
		bursts_max = maxi(bursts_max, _bursts)
		return true
	return false


func defer_burst(b: Breakable, at: Vector3, dir: Vector3, J: float) -> void:
	_deferred.append([b, at, dir, J])
	events.append([tick, "defer", b.node, 0])


func note_burst(b: Breakable) -> void:
	events.append([tick, "burst", b.node, 0])


## Node `n` is drawn by itself from now (its batch instance hidden): it is chipped, creaking or going.
func unbatch(n: int) -> void:
	if draw == null or n < 0 or n >= blocks.size():
		return
	var b: Breakable = blocks[n]
	if b == null or not is_instance_valid(b):
		return
	draw.unbatch(n, b)


## Node `n`'s Breakable is gone (burst, fallen, away): its batch instance hidden, its riders dropped.
func gone(n: int) -> void:
	if n < 0 or n >= blocks.size():
		return
	if state[n] < FALLING:
		state[n] = GONE
	var b: Breakable = blocks[n]
	if draw != null:
		draw.hide_block(n)
	if b != null and is_instance_valid(b):
		Riders.drop(b)
	blocks[n] = null


## How many nodes are in each state (tests, the probe).
func counts() -> Dictionary:
	var c := {"sleep": 0, "creak": 0, "queued": 0, "falling": 0, "gone": 0}
	for s in state:
		match s:
			SLEEP: c.sleep += 1
			CREAK: c.creak += 1
			QUEUED: c.queued += 1
			FALLING: c.falling += 1
			_: c.gone += 1
	return c


## Nothing waits: no creak, no queue, no deferred burst.
func settled() -> bool:
	return _creaking.is_empty() and _queue.is_empty() and _deferred.is_empty()
