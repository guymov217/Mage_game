extends Node
## What a whole blow costs and what it leaves, blow by blow (docs/tech/blow_cost.md):
##   godot --headless --fixed-fps 120 --path . -- --probe blow_speed [--plain] [--cold]
## (--plain: without the C++ core, as a player's own copy runs. --cold: nothing worked out ahead of the blows, BlowAhead: the worst there can be)
## (with a screen too: then the drawing's own buffers are hashed as well)
## Each line: the blow, what all of SpellHits.apply took (us; `own`: less what the machine took away for others meanwhile), and a hash of ALL it left: every
## voxel, its colour and shade, the colliders, the wounds' drawing, hp, blood, bones, the pieces that fell (mass, size, place, speed, cells),
## the blow's own report and where the shared random row stands. A change for speed alone leaves every hash as it was; the last line has
## them all in one. The rng is seeded before each blow.
const Kit := preload("res://tests/cloth_kit.gd")
const AHEAD := "res://scripts/fighter/blow_ahead.gd"

var c: Courtyard
var all := []
var took := []      # [us of the blow, its label]


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Anything as plain numbers and names, for hash(): nodes by what they are, never by their ids.
func _canon(v: Variant, deep := 0) -> Variant:
	if deep > 7:
		return 0
	match typeof(v):
		TYPE_OBJECT:
			if not is_instance_valid(v):
				return "gone"
			if v is VoxelPart:
				return "part " + String(v.part_name)
			if v is Chunk:
				return ["chunk", v.mass, v.half, v.boxes, v.cells]
			return (v as Object).get_class()
		TYPE_DICTIONARY:
			var ks: Array = (v as Dictionary).keys()
			var rows := []
			for k in ks:
				if str(k) in ["p", "node", "way_id", "cast"] and not (v[k] is Vector3):
					continue
				rows.append([str(_canon(k, deep + 1)), _canon(v[k], deep + 1)])
			rows.sort_custom(func(a, b): return a[0] < b[0])
			return rows
		TYPE_ARRAY:
			return (v as Array).map(func(x): return _canon(x, deep + 1))
		TYPE_CALLABLE, TYPE_RID, TYPE_SIGNAL:
			return 0
		TYPE_INT:
			return v if absi(v) < 1 << 24 else 0   # (an object's number: another one in every version of the game)
	return v


func _mm(m: Variant) -> int:
	if m == null or not is_instance_valid(m):
		return 0
	return hash([(m as MultiMesh).instance_count, (m as MultiMesh).visible_instance_count, (m as MultiMesh).buffer])


func _part_hash(p: VoxelPart) -> Array:
	var bx := []
	for cs: CollisionShape3D in p.boxes:
		bx.append([cs.position, (cs.shape as BoxShape3D).size])
	var fine := {}
	for k in p.fine:
		var v: Variant = p.fine[k]
		if v is PackedByteArray or v is PackedInt32Array or v is PackedFloat32Array or v is PackedColorArray:
			fine[k] = hash(v)
		elif k in ["wound", "fill", "bare", "slot"]:
			fine[k] = hash(_canon(v))
		elif v is MultiMesh:
			fine[k] = _mm(v)
	var drips := p.drips.map(func(d): return d.lp)
	return [String(p.part_name), hash(p.alive), p.alive_count, hash(p.colors), hash(p.ao), hash(p.bev), hash(p.kinds), p.hp, p.bleed, p.artery, p.fracture, p.hanging, p.severed,
		p.split, hash(bx), p.flinch_t, hash(_canon(fine)), hash(drips), p.runs.size(), p.spurts.size(), p.linear_velocity, p.angular_velocity, p.center_of_mass, p.mass, _mm(p.mm),
		hash(_canon(p.glowing)), hash(_canon(p.heat)), p.bo_alive, p.stuck.size(), p.sleeping]


func _state(f: Fighter) -> Array:
	var out := []
	for p: VoxelPart in f.parts:
		out.append(hash(_part_hash(p)))
	out.append([f.stagger, f.concussion, f.blood, f.pain, f.eye_hurt, f.eye_floor, f.alive, f.state, f.heart_t, f.cord_legs, f.cord_arms, _canon(f.organ_lost), _canon(f.organ_bruise), f.flaps.size(), f.brain_floor])
	out.append(ClothLayer.state_hash(f))
	return out


func _chunks() -> Array:
	var out := []
	for ch: Variant in Chunk.all:
		if is_instance_valid(ch):
			var cm: Variant = (ch as Chunk).get_node_or_null("cells")
			out.append([ch.mass, ch.half, ch.boxes, ch.cells, ch.global_transform, ch.linear_velocity, ch.angular_velocity, ch.get_meta("rgb", 0), _mm(cm.multimesh) if cm != null else 0])
	return out


## What this thread itself has run till now, us (Linux; 0 elsewhere): a busy machine takes the core away in the middle of a blow, and the
## clock on the wall counts that as the blow's. (The sleep makes the kernel write the sum down.)
func _own() -> int:
	OS.delay_usec(1)
	var f := FileAccess.open("/proc/thread-self/schedstat", FileAccess.READ)
	return int(f.get_line().get_slice(" ", 0)) / 1000 if f != null else 0


## The blow is done (`us` took, `own` of them this thread's): the hash of all it left, its line.
func _done(label: String, us: int, own: int, res: Variant, f: Fighter) -> void:
	var rn := randi()
	var parts := [hash(_state(f)), hash(_chunks()), hash(_canon(res)), rn]
	all.append(hash(parts))
	var n := Kit.removed_n(res) if res is Dictionary else 0
	took.append([us, label, n, own])
	var sev := []
	if res is Dictionary:
		for s: Variant in (res as Dictionary).get("severed", []):
			sev.append(String(s.part_name))
	print("BS %-30s %6d us, took %3d, own %6d us, off %s, hash %d %s" % [label, us, n, own, sev, all[-1], parts])


func _blow(label: String, f: Fighter, p: VoxelPart, src: Vector3, kind: String, school: String, J: float, up: float) -> void:
	if p == null or not is_instance_valid(p):
		return
	seed(hash(label))
	var o0 := _own()
	var t0 := Time.get_ticks_usec()
	var res := Kit.strike(f, p, src, kind, school, J, up)
	var us := Time.get_ticks_usec() - t0
	_done(label, us, _own() - o0, res, f)


func _ready() -> void:
	RenderingServer.render_loop_enabled = false   # (with a screen too no picture is made, only what the pictures would be made of: the blow is measured, not the card)
	c = Courtyard.open(self, true)
	await _steps(480)   # (four seconds, as a duel has them before its first blow)
	Grammar.element("air")   # (read from its file once, 20 ms: a duel has read it long before its first blow)
	var args := OS.get_cmdline_user_args()
	if args.has("--plain"):
		Greedy.use_native = false
	# (Loaded by its path: the same probe is run on a game without it, for what a blow cost before.)
	var ahead: Variant = load(AHEAD) if ResourceLoader.exists(AHEAD) else null
	if ahead != null:
		if args.has("--cold"):
			ahead._todo.clear()
		print("BS left to work out ahead of the blows: %d parts" % ahead._todo.size())
	for side in 2:
		var f: Fighter = (c.wizards[side] as Wizard).f
		var src: Vector3 = (c.wizards[1 - side] as Wizard).f.torso.global_position
		var n := "%d " % side
		var rows := Kit.matrix(f)
		for up in [0.18, 0.06, -0.06, -0.18]:
			rows.append(["light cut %.2f" % up, f.torso, "cut", "air", 18.0, up])
		for nm in ["thighL", "thighR", "shinL", "upperR", "forearmR", "head"]:
			rows.append(["cut " + nm, Kit.part_named(f, nm), "cut", "air", 18.0, 0.05])
			rows.append(["stab " + nm, Kit.part_named(f, nm), "stab", "ice", 25.0, -0.02])
		rows.append(["burn", f.torso, "burn", "fire", 0.0, 0.1])
		rows.append(["burn thigh", Kit.part_named(f, "thighL"), "burn", "fire", 0.0, -0.1])
		rows.append(["frost", f.torso, "blunt", "ice", 0.0, -0.15])
		rows.append(["shatter", f.torso, "blunt", "earth", 12.0, -0.15])
		rows.append(["soak", f.torso, "blunt", "water", 4.0, 0.0])
		for nm in ["torso", "head", "upperL", "thighR", "shinR"]:
			rows.append(["hard stone " + nm, Kit.part_named(f, nm), "blunt", "earth", 45.0, 0.04])
			rows.append(["lightning " + nm, Kit.part_named(f, nm), "stab", "lightning", 14.0, 0.0])
			rows.append(["fire " + nm, Kit.part_named(f, nm), "blunt", "fire", 16.0, 0.03])
			rows.append(["shard " + nm, Kit.part_named(f, nm), "stab", "ice", 40.0, 0.06])
		for r: Array in rows:
			_blow(n + String(r[0]), f, r[1], src, r[2], r[3], r[4], r[5])
		for nm in ["torso", "forearmR", "shinL"]:
			var bp := Kit.part_named(f, nm)
			if bp == null:
				continue
			var e := Kit.ev("blunt", "fire", Kit.face(bp, src, 0.05), (bp.global_position - src).normalized() * 12.0, 3.0)
			e.radius_m = 1.6
			seed(hash(nm))
			var o0 := _own()
			var t0 := Time.get_ticks_usec()
			var res := SpellHits.apply(e, f, bp, 36.0)
			var us := Time.get_ticks_usec() - t0
			_done(n + "blast " + nm, us, _own() - o0, res, f)
		# (What takes limbs, head and trunk off: two or three great cuts at one place each.)
		for nm in ["forearmL", "upperR", "shinR", "thighL", "head", "torso"]:
			for k in 3:
				_blow("%sgreat cut %s %d" % [n, nm, k], f, Kit.part_named(f, nm), src, "cut", "blades", 60.0, -0.1 if nm == "head" else 0.02)
		await _steps(2)
	for k in 4:
		await _steps(60)
		for w in c.wizards:
			all.append(hash(_state((w as Wizard).f)))
		all.append(hash(_chunks()))
		print("BS settled %d %d" % [k, hash(all)])
	_sum("all blows", took)
	_sum("wounds", took.filter(func(t): return t[2] > 0))
	_sum("wounds, this thread's own", took.filter(func(t): return t[2] > 0).map(func(t): return [t[3]]))
	print("BS ALL %d of %d" % [hash(all), all.size()])
	get_tree().quit(0)


func _sum(what: String, rows: Array) -> void:
	var us := rows.map(func(t): return t[0])
	us.sort()
	print("BS %s: median %d p90 %d worst %d mean %d us of %d" % [what, us[us.size() / 2], us[int(us.size() * 0.9)], us[-1], us.reduce(func(a, b): return a + b) / us.size(), us.size()])
