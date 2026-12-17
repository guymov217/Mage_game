extends Node
## Destruction budget probe (docs/tech/destruction.md "Measured costs"). Headless, deterministic (seeded), one scenario per
## run. The headless courtyard (Courtyard.build(true)) with its two fine-look duellists standing, plus N sleeping masonry
## blocks of 0.5-1.0 m (each a real Breakable: a StaticBody3D with one box, no visual), laid as the map would lay them:
## the perimeter wall's courses first (8 courses of 0.5 m, blocks 0.5-1.0 m long), then the floor's top-layer tiles
## (1 m), then further rings of wall behind (the structure behind the outer wall).
##
##   G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64
##   $G --headless --fixed-fps 120 --path . --script res://tools/destruction_probe.gd -- scene=idle n=800
##   $G --headless --fixed-fps 120 --path . --script res://tools/destruction_probe.gd -- scene=wall n=800 wake=blocks
##   $G --headless --fixed-fps 120 --path . --script res://tools/destruction_probe.gd -- scene=wall n=800 wake=chunks [per_tick=4]
##   $G --headless --path . --script res://tools/destruction_probe.gd -- scene=graph n=2000
##
## scene=idle   N sleeping blocks; 120 warm-up ticks, then `ticks` (600) measured.
## scene=wall   N sleeping blocks + a wall of 60 blocks (10 x 6 courses, 0.6 x 0.5 x 0.45 m) at z = -6. At tick 120 it wakes:
##              wake=blocks  each block becomes one RigidBody3D box (the whole wall falls as blocks, pushed by a blast);
##              wake=chunks  60 Breakables of a chunked model (sp_wall_stone: 8 convex pieces each, solid_rubble) collapse
##                           (480 pieces asked, Breakable.CAP 220 holds); per_tick=K releases at most K Breakables a tick
##                           (the wake budget), the rest queued; live=K fixes the oldest moving pieces beyond K
##                           (the live-piece budget).
##              The 600 ticks from the wake are measured, and the wake tick itself.
## scene=graph  the cross-Breakable support graph alone (pure GDScript): N blocks in courses, `gap` (6) side by side
##              knocked out of the bottom course;
##              the cost of finding what is no longer held up (a full flood from the ground vs the local search).
## Each tick's cost is the wall time between two physics frames (with --fixed-fps 120 one frame is one physics step and
## nothing is drawn): the physics step + every script's _physics_process + the headless frame. Also printed:
## the first 60 and last 120 ticks' means (the debris moving, then fixed), the pieces at most, static memory and object count, the blocks' build time.

const WARM := 120
const WALL_Z := -6.0

var args := {}
var court: Courtyard
var t_prev := 0
var tick := 0
var samples: Array = []        # µs per tick (measured window)
var wake_us := 0
var wake_tick_us := 0
var wall: Array = []
var queue: Array = []          # Breakables waiting to be released (wake budget)
var scene := "idle"
var n := 0
var ticks := 600
var mem0 := 0
var obj0 := 0
var build_ms := 0.0
var peak_pieces := 0


func _ready() -> void:
	process_physics_priority = -1000   # (first of the step's scripts)
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	scene = String(args.get("scene", "idle"))
	n = int(args.get("n", "0"))
	ticks = int(args.get("ticks", "600"))
	seed(7)
	if scene == "graph":
		_graph()
		get_tree().quit(0)
		return
	court = Courtyard.new()
	add_child(court)
	court.build(true)
	court.spawn_duelists()
	mem0 = OS.get_static_memory_usage()
	obj0 = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var t0 := Time.get_ticks_usec()
	var made := _lay(n)
	build_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	if scene == "wall":
		_wall(String(args.get("wake", "blocks")))
	print("PROBE scene=%s n=%d made=%d wake=%s per_tick=%s build_ms=%.1f mem_mb=%.2f objects=+%d" % [scene, n, made, String(args.get("wake", "-")), String(args.get("per_tick", "all")), build_ms, float(OS.get_static_memory_usage() - mem0) / 1048576.0, int(Performance.get_monitor(Performance.OBJECT_COUNT)) - obj0])
	t_prev = Time.get_ticks_usec()


func _physics_process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	var us := now - t_prev
	t_prev = now
	tick += 1
	var start := WARM
	if tick > start and tick <= start + ticks:
		samples.append(us)
		peak_pieces = maxi(peak_pieces, Breakable.pieces.size())
	if tick == start + 1 and scene == "wall":
		wake_tick_us = us   # (the frame that carried the wake's script work and its first step: measured below too)
	if scene == "wall" and tick == start:
		var w0 := Time.get_ticks_usec()
		_wake(String(args.get("wake", "blocks")))
		wake_us = Time.get_ticks_usec() - w0
	if not queue.is_empty():
		_release_some()
	if args.has("live"):
		_hold_live(int(args["live"]))
	if tick >= start + ticks:
		_report()
		set_physics_process(false)
		get_tree().quit(0)


# ------------------------------------------------------------------------------------------------ the sleeping blocks

## N blocks in the order a map lays them; returns how many were made.
func _lay(count: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var made := 0
	var ring := 0
	var sx := Tuning.f("court.size_x_m") * 0.5
	var sz := Tuning.f("court.size_z_m") * 0.5
	while made < count:
		if ring == 1:
			# The floor's top layer: 1 m tiles over the courtyard (0.15 m thick, top at y = 0; the bedrock box stays below).
			for ix in int(sx * 2.0):
				for iz in int(sz * 2.0):
					if made >= count:
						return made
					var at := Vector3(-sx + 0.5 + ix, -0.075, -sz + 0.5 + iz)
					_block(at, Vector3(1.0, 0.15, 1.0), 0.0)
					made += 1
		else:
			# A ring of wall (8 courses of 0.5 m), 0.6 m further out for each ring after the first.
			var off := 0.3 + 0.6 * float(maxi(0, ring - 1))
			var hx := sx + off
			var hz := sz + off
			var sides := [[Vector3(-hx, 0, -hz), Vector3(1, 0, 0), hx * 2.0], [Vector3(hx, 0, -hz), Vector3(0, 0, 1), hz * 2.0],
				[Vector3(hx, 0, hz), Vector3(-1, 0, 0), hx * 2.0], [Vector3(-hx, 0, hz), Vector3(0, 0, -1), hz * 2.0]]
			for course in 8:
				for s in sides:
					var along := 0.0
					var length: float = s[2]
					while along < length - 0.01:
						if made >= count:
							return made
						var bl := minf(rng.randf_range(0.5, 1.0), length - along)
						var dirv: Vector3 = s[1]
						var at: Vector3 = (s[0] as Vector3) + dirv * (along + bl * 0.5) + Vector3(0, 0.25 + 0.5 * course, 0)
						_block(at, Vector3(bl, 0.5, 0.5), atan2(dirv.z, -dirv.x) if absf(dirv.z) > 0.5 else 0.0)
						made += 1
						along += bl
		ring += 1
	return made


func _block(at: Vector3, size: Vector3, yaw: float) -> Breakable:
	var bs := BoxShape3D.new()
	bs.size = size
	var b := Breakable.make(court, "sp_wall_stone", "stone", at, yaw, bs, Vector3.ZERO, [], {}, false)
	b.solid_rubble = false
	return b


# ------------------------------------------------------------------------------------------------ the wall that wakes

func _wall(wake: String) -> void:
	if wake == "chunks":
		Breakable.warm("sp_wall_stone", true)
		# 60 Breakables of a chunked model (8 convex pieces each): 6 rows of 10 segments, 0.6 m apart.
		for row in 6:
			for k in 10:
				var b := Breakable.make(court, "sp_wall_stone", "stone", Vector3(-3.0 + 0.6 * k, 0, WALL_Z - 0.5 * row), 0.0, Courtyard._box(Vector3(0.6, 2.4, 0.45)), Vector3(0, 1.2, 0), [], {}, false)
				b.solid_rubble = true
				wall.append(b)
	else:
		for course in 6:
			for k in 10:
				var x := -3.0 + 0.6 * k + (0.3 if course % 2 == 1 else 0.0)
				var b := _block(Vector3(x, 0.25 + 0.5 * course, WALL_Z), Vector3(0.6, 0.5, 0.45), 0.0)
				wall.append(b)


func _wake(wake: String) -> void:
	var blast := Vector3(0.0, 1.5, WALL_Z + 1.0)
	if wake == "chunks":
		queue = wall.duplicate()
		_release_some()
		return
	for b: Breakable in wall:
		var cs: CollisionShape3D = b.whole_shape
		var size: Vector3 = (cs.shape as BoxShape3D).size
		var xf := b.global_transform
		var rb := RigidBody3D.new()
		rb.collision_layer = Breakable.LAYER_RUBBLE
		rb.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY
		rb.mass = size.x * size.y * size.z * 2500.0
		var c2 := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		c2.shape = bs
		rb.add_child(c2)
		court.add_child(rb)
		rb.global_transform = xf
		var away := (xf.origin - blast)
		rb.linear_velocity = away.normalized() * 3.0
		b.away()


func _release_some() -> void:
	var k := int(args.get("per_tick", "100000"))
	var blast := Vector3(0.0, 1.5, WALL_Z + 1.0)
	while k > 0 and not queue.is_empty():
		var b: Breakable = queue.pop_front()
		if is_instance_valid(b) and not b.broken:
			b.collapse(blast, (b.global_position - blast).normalized(), 120.0)
		k -= 1


## The live-piece budget: at most `k` pieces move at once; beyond it the oldest moving ones are fixed where they are now
## (as Breakable.Piece fixes itself after a second at rest), so the solver never carries more than `k`.
func _hold_live(k: int) -> void:
	var moving := 0
	for i in range(Breakable.pieces.size() - 1, -1, -1):
		var p = Breakable.pieces[i]
		if not is_instance_valid(p) or not (p is RigidBody3D) or (p as RigidBody3D).freeze:
			continue
		moving += 1
		if moving > k:
			(p as RigidBody3D).freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			(p as RigidBody3D).freeze = true
			(p as Node).set_physics_process(false)


# ------------------------------------------------------------------------------------------------ the support graph alone

## Courses of blocks over the ground (each block rests on the one or two under it, running bond); remove one at the foot
## and find what is no longer held: (a) a flood from every grounded block over the whole graph, (b) a local search from
## the removed block's dependants only (each asks: is there still a path down?), memoised.
func _graph() -> void:
	var w := maxi(1, int(sqrt(float(n) / 8.0)) * 8)
	var h := maxi(1, n / w)
	var nodes := w * h
	var under := []    # per block: the blocks it rests on
	var over := []     # per block: the blocks resting on it
	for i in nodes:
		under.append([])
		over.append([])
	for c in range(1, h):
		for x in w:
			var i := c * w + x
			var shift := c % 2
			for dx in [0, 1]:
				var xs: int = x - shift + dx
				if xs >= 0 and xs < w:
					var j := (c - 1) * w + xs
					(under[i] as Array).append(j)
					(over[j] as Array).append(i)
	var alive := PackedByteArray()
	alive.resize(nodes)
	alive.fill(1)
	# `gap` blocks knocked out of the bottom course side by side (a breach): what rested only on them must fall.
	var gap := int(args.get("gap", "6"))
	var gone := w / 2
	for g in gap:
		alive[gone + g] = 0
	# (a) the full flood
	var t0 := Time.get_ticks_usec()
	var held := PackedByteArray()
	held.resize(nodes)
	var stack: Array[int] = []
	for x in w:
		if alive[x] == 1:
			held[x] = 1
			stack.append(x)
	while not stack.is_empty():
		var i: int = stack.pop_back()
		for j: int in over[i]:
			if alive[j] == 1 and held[j] == 0:
				held[j] = 1
				stack.append(j)
	var fall_a := 0
	for i in nodes:
		if alive[i] == 1 and held[i] == 0:
			fall_a += 1
	var full_us := Time.get_ticks_usec() - t0
	# (b) local: only the dependants of the removed block, each checked for a path down (depth-first, memoised).
	t0 = Time.get_ticks_usec()
	var memo := {}
	var fall_b := 0
	var front: Array = []
	for g in gap:
		front.append_array(over[gone + g] as Array)
	var seen := {}
	while not front.is_empty():
		var i: int = front.pop_back()
		if seen.has(i):
			continue
		seen[i] = true
		if not _down(i, under, alive, memo, {}):
			fall_b += 1
			alive[i] = 0
			for j in over[i]:
				front.append(j)
	var local_us := Time.get_ticks_usec() - t0
	print("PROBE scene=graph n=%d blocks=%d (w %d x h %d) gap=%d full_flood_us=%d falls=%d local_us=%d falls=%d" % [n, nodes, w, h, gap, full_us, fall_a, local_us, fall_b])


static func _down(i: int, under: Array, alive: PackedByteArray, memo: Dictionary, path: Dictionary) -> bool:
	if memo.has(i):
		return memo[i]
	if (under[i] as Array).is_empty():
		memo[i] = alive[i] == 1
		return memo[i]
	path[i] = true
	var ok := false
	for j: int in under[i]:
		if alive[j] == 1 and not path.has(j) and _down(j, under, alive, memo, path):
			ok = true
			break
	path.erase(i)
	memo[i] = ok
	return ok


# ------------------------------------------------------------------------------------------------ the numbers

func _report() -> void:
	var s := samples.duplicate()
	s.sort()
	var mean := 0.0
	for v in s:
		mean += float(v)
	mean /= maxf(1.0, float(s.size()))
	# The last 120 ticks: what is left once the debris is still and fixed (Breakable.Piece freezes after 1 s at rest, 7 s at most).
	var late := 0.0
	var tail: Array = samples.slice(maxi(0, samples.size() - 120))
	for v in tail:
		late += float(v)
	late /= maxf(1.0, float(tail.size()))
	var first60 := 0.0
	var head: Array = samples.slice(0, mini(60, samples.size()))
	for v in head:
		first60 += float(v)
	first60 /= maxf(1.0, float(head.size()))
	var p99: int = s[int(s.size() * 0.99) - 1] if s.size() > 1 else 0
	var p50: int = s[s.size() / 2] if s.size() > 0 else 0
	print("RESULT scene=%s n=%d wake=%s per_tick=%s tick_mean_ms=%.3f p50_ms=%.3f p99_ms=%.3f max_ms=%.3f first60_mean_ms=%.3f last120_mean_ms=%.3f wake_script_ms=%.2f first_tick_ms=%.2f peak_pieces=%d mem_mb=%.2f objects=+%d build_ms=%.1f" % [
		scene, n, String(args.get("wake", "-")), String(args.get("per_tick", "all")), mean / 1000.0, float(p50) / 1000.0, float(p99) / 1000.0, float(s[s.size() - 1]) / 1000.0,
		first60 / 1000.0, late / 1000.0, float(wake_us) / 1000.0, float(wake_tick_us) / 1000.0, peak_pieces,
		float(OS.get_static_memory_usage() - mem0) / 1048576.0, int(Performance.get_monitor(Performance.OBJECT_COUNT)) - obj0, build_ms])
	Physique.forced = ""
