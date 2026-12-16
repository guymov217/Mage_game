class_name Stone
extends RefCounted
## Turned to stone (the Basilisk's gaze, Medusa's): a limb of stone is grey, it hardly works
## (VoxelPart.function), it bleeds nothing, no blade bites it (a blow chips it, a heavy blunt one snaps it
## off, bloodless: `hit`), and fire does not take hold of it. A man whose trunk goes is a statue
## (Fighter.petrified): frozen where he stood, out of the bout (Fighter.is_beaten), nothing hurts him.
## It lets go when what turned him dies (`stone_src`: Match._on_death), or when the physician or the
## Elixir see to it (Body); what the Basilisk leaves on a man he carries to the next bout (Body.stone).
## The stone spreads over a part from where the gaze met it, a few thousand voxels a step (`tick`).
## Rules and drawing in one DOM-free file; a guest's copy follows the host's "stone" message (`apply_state`).

## The limbs that turn together (both parts of an arm or a leg), and the trunk and the head alone.
const GROUPS := {
	"armL": ["upperArmL", "forearmL"], "armR": ["upperArmR", "forearmR"],
	"legL": ["thighL", "shinL"], "legR": ["thighR", "shinR"],
	"torso": ["torso"], "head": ["head"],
}
const LIMBS := ["armL", "armR", "legL", "legR"]
## What a part of stone can still do (a limb broken right through: 0.04): next to nothing.
const FN := 0.01
## Voxels a step the stone spreads over (a whole man's, some 87 000, in about a third of a second).
const CREEP_PER_STEP := 2800
const SHELLS := 10
## The least blow (J) that chips it, and what a part of stone bears before it breaks: so much and so much a voxel of it (a forearm 70, a thigh
## 110, a trunk 310), the weight of the blows taken off it as they land (an edge does the stone EDGE_K of what a blunt blow of its weight does).
const CHIP_J := 4.0
const HP_BASE := 30.0
const HP_PER_VOXEL := 0.010
const EDGE_K := 0.4
const POINT_K := 0.5
## A blunt blow of this weight breaks a part of stone at once (a hammer's full swing, a giant's): a limb's, the head's, the trunk's.
const INSTANT_J := {"limb": 36.0, "head": 60.0, "torso": 90.0}
## How the broken stone falls: the lumps it breaks into (fewer for a small part), the least a lump is (voxels; less is dust), and how long
## they lie on the sand before they crumble away (s).
const LUMPS_SMALL := 4
const LUMPS_BIG := 9
const LUMP_MIN := 40
const RUBBLE_LIFE := 7.0
## The grey of a statue over each voxel's own light and dark (a face and a hand still read).
const TINT := Color(0.93, 0.95, 1.0)

static func group_of(part_name: String) -> String:
	for g in GROUPS:
		if (GROUPS[g] as Array).has(part_name):
			return String(g)
	return ""

static func parts_of(f, group: String) -> Array:
	var out := []
	for n in GROUPS.get(group, []):
		var p = f.by_name.get(n)
		if p != null and is_instance_valid(p):
			out.append(p)
	return out

## Whether this group is stone on him (every part of it still on him is, and there is one).
static func has(f, group: String) -> bool:
	var any := false
	for p in parts_of(f, group):
		if p.severed or p.missing:
			continue
		if not p.stone:
			return false
		any = true
	return any

## The groups that are stone on him, with what turned each (an entity id; -1: nothing that dies).
static func state_of(f) -> Dictionary:
	var out := {}
	if f.stone_n <= 0:
		return out
	for g in GROUPS:
		if has(f, g):
			var src := -1
			for p in parts_of(f, g):
				if p.stone:
					src = p.stone_src
					break
			out[g] = src
	return out

## Whether `p` can be turned: flesh on him (a prosthetic is wood or iron, not flesh), and some of it left.
static func can_turn(p) -> bool:
	return p != null and is_instance_valid(p) and not p.severed and not p.missing and p.prosthetic == "" and p.alive_count > 0

## Turns a group to stone, the stone spreading from `from` (a point in the world; null: the middle of each
## part). `quiet`: at once and with no dust (a man built with it). Returns whether any part of it turned.
static func petrify(f, group: String, src := -1, from = null, quiet := false) -> bool:
	var turned := false
	for p in parts_of(f, group):
		if not can_turn(p) or p.stone:
			continue
		_turn(f, p, src, from, quiet)
		turned = true
	if turned and group == "torso":
		# The stone has reached his heart: all of him goes.
		statue(f, src, from, quiet)
	return turned

static func _turn(f, p, src: int, from, quiet: bool) -> void:
	p.stone_orig = p.colors.duplicate()
	p.stone_src = src
	p.stone_hp = HP_BASE + HP_PER_VOXEL * float(p.fx.size())
	p.stone_chips = PackedInt32Array()
	p.stone = true
	f.stone_n += 1
	# Nothing of it burns, bleeds or is frozen any more: what was on it goes out.
	p.bleed = 0.0
	p.artery = 0.0
	p.stump = false
	if not p.spots.is_empty():
		p.spots = []
		p.set_flames(false)
		p.set_poison(false)
		p.heat.clear()
	p.frozen_until = 0.0
	# The voxels in the order the stone reaches them: shells by their distance from where it began (a counting sort: one array, where each shell starts).
	var origin: Vector3 = p.global_transform.affine_inverse() * (from as Vector3) if from is Vector3 else Vector3.ZERO
	var live := PackedInt32Array()
	var ds := PackedFloat32Array()
	var far := 0.001
	for i in p.fx.size():
		if p.alive[i] == 0:
			continue
		var d: float = (p.local_of(i) as Vector3).distance_to(origin)
		live.append(i)
		ds.append(d)
		far = maxf(far, d)
	var which := PackedInt32Array()
	which.resize(live.size())
	var starts := PackedInt32Array()
	starts.resize(SHELLS + 1)
	for j in live.size():
		var k := mini(SHELLS - 1, int(ds[j] / far * float(SHELLS)))
		which[j] = k
		starts[k + 1] += 1
	for k in SHELLS:
		starts[k + 1] += starts[k]
	var cursor := starts.duplicate()
	var order := PackedInt32Array()
	order.resize(live.size())
	for j in live.size():
		var k := which[j]
		order[cursor[k]] = live[j]
		cursor[k] += 1
	p.stone_order = order
	p.stone_starts = starts
	p.stone_k = 0
	if quiet:
		_paint(p, order)
		p.stone_k = SHELLS
		p.stone_order = PackedInt32Array()
		p.stone_starts = PackedInt32Array()
	elif f.has_method("note_stone"):
		f.note_stone(p)

## Paints voxels grey, each keeping its own light and dark.
static func _paint(p, list) -> void:
	var live := []
	for i in list:
		if p.alive[i] == 0:
			continue   # (knocked off meanwhile)
		var c: Color = p.stone_orig[i] if i < p.stone_orig.size() else p.colors[i]
		var l := clampf(0.22 + 0.78 * (0.299 * c.r + 0.587 * c.g + 0.114 * c.b), 0.2, 0.88)
		l *= 0.94 + 0.12 * float((i * 2654435761) & 1023) / 1023.0   # (a little grain, so that it is not paint)
		p.colors[i] = Color(l * TINT.r, l * TINT.g, l * TINT.b, c.a)
		live.append(i)
	if not live.is_empty():
		p.refresh_colors(live)

## The stone spreads, a step's share of it (host and guests alike: this is drawing), and what has no
## blood in it holds at none. Called for a man with stone on him.
static func tick(f, _dt: float) -> void:
	var left := CREEP_PER_STEP
	for p in f.parts:
		if not p.stone:
			continue
		if p.bleed > 0.0:
			p.bleed = 0.0
		while p.stone_k < SHELLS and left > 0:
			var shell: PackedInt32Array = p.stone_order.slice(p.stone_starts[p.stone_k], p.stone_starts[p.stone_k + 1])
			_paint(p, shell)
			left -= shell.size()
			p.stone_k += 1
			if p.stone_k >= SHELLS:
				p.stone_order = PackedInt32Array()
				p.stone_starts = PackedInt32Array()
		if left <= 0:
			return

## A man all stone, frozen as he stands: out of the bout until it lets go.
static func statue(f, src := -1, from = null, quiet := false) -> void:
	for g in GROUPS:
		for p in parts_of(f, g):
			if can_turn(p) and not p.stone:
				_turn(f, p, src, from, quiet)
	if not f.petrified:
		f.petrified = true
		f.stone_hold()

## Lets a group go: the colours back, the part a part again (a limb that was snapped off stays off).
static func release(f, group: String, quiet := false) -> bool:
	var let := false
	for p in parts_of(f, group):
		if p.stone:
			_free(f, p)
			let = true
	if let and f.petrified:
		# (Any of him let go, he is no statue: he comes to himself, with what stone is left on him.)
		f.petrified = false
		f.stone_free()
	if let and not quiet and f.has_method("note_stone_off"):
		f.note_stone_off(group)
	return let

static func _free(f, p) -> void:
	p.stone = false
	p.stone_src = -1
	f.stone_n = maxi(0, f.stone_n - 1)
	if p.stone_orig.size() == p.colors.size():
		p.colors = p.stone_orig.duplicate()
		p.refresh_colors()
	# What was chipped off it comes back with the flesh (the stone was grit, not a wound): he is whole, unless a part of him broke.
	if not p.stone_chips.is_empty() and not p.severed:
		p.restore_voxels(Array(p.stone_chips))
	p.stone_chips = PackedInt32Array()
	p.stone_orig = PackedColorArray()
	p.stone_order = PackedInt32Array()
	p.stone_starts = PackedInt32Array()
	p.stone_k = SHELLS

static func release_all(f, quiet := false) -> bool:
	var let := false
	for g in GROUPS:
		if release(f, g, quiet):
			let = true
	return let

## What turned them is dead: every group it turned lets go (`src`: an entity's id).
static func release_source(f, src: int) -> bool:
	if src < 0 or f.stone_n <= 0:
		return false
	var let := false
	var st := state_of(f)
	for g in st:
		if int(st[g]) == src and release(f, g):
			let = true
	return let

## What a guest is told: the groups (each with what turned it) as they are now, made so on his copy of the man.
static func apply_state(f, groups_: Dictionary, from = null) -> void:
	var groups := groups_.duplicate()
	if groups.has("torso"):
		# (His trunk stone is a statue, the whole of him: the host names every group, and one that names the trunk alone means the same.)
		for g in GROUPS:
			if not groups.has(g):
				groups[g] = groups["torso"]
	for g in GROUPS:
		var want: bool = groups.has(g)
		var have := has(f, g)
		if want and not have:
			petrify(f, String(g), int(groups[g]), from)
		elif have and not want:
			release(f, String(g))

## A blow on a part of stone (Fighter.apply_hit): it rings and chips, and the weight of it is taken off what the stone bears; a heavy blunt one,
## or enough of them, breaks the part (`break_part`). `res` is what Combat reads: it did nothing to the man himself.
static func hit(f, part, hit_: Dictionary, res: Dictionary) -> Dictionary:
	res.blocked = true
	res.stone = true
	var J := float(hit_.get("impulse", 0.0)) * Fighter.HIT_SCALE
	if J < CHIP_J or not (hit_.get("point") is Vector3):
		return res
	var type := String(hit_.get("type", "blunt"))
	var at: Vector3 = hit_.point
	var dir: Vector3 = hit_.get("dir", Vector3.DOWN) if hit_.get("dir") is Vector3 else Vector3.DOWN
	var lp: Vector3 = part.global_transform.affine_inverse() * at
	var cell: float = part.vf * part.part_scale
	# A chip: the harder the blow the more; a point or an edge only scratches it. (They are grit, and come back with the flesh.)
	var n := clampi(int(J * (0.9 if type == "blunt" else 0.35)), 1, 36)
	var idx := []
	for i in part.voxels_within(lp, cell * (2.0 + J * 0.05)):
		if part.alive[i] == 1 and idx.size() < n:
			idx.append(i)
	if not idx.is_empty():
		var gone: Array = part.remove_voxels(idx, false, false)
		part.stone_chips.append_array(PackedInt32Array(idx))
		res.removed.append({"part": part, "indices": idx, "voxels": gone})
		f.voxels_lost.emit(f, f.parts.find(part), idx, [])   # (the guests take the same voxels off: no organ is hurt by grit)
	part.stone_hp -= J * (1.0 if type == "blunt" else (EDGE_K if type == "edge" else POINT_K))
	var kind := "torso" if part == f.torso else ("head" if part == f.head else "limb")
	if part.stone_hp <= 0.0 or (type == "blunt" and J >= float(INSTANT_J[kind])):
		break_part(f, part, at, dir, res)
		res.stone_broke = true
	return res

## `part` and what hangs from it (an arm's forearm goes with its upper arm).
static func _subtree(part) -> Array:
	var out := [part]
	var i := 0
	while i < out.size():
		for c in out[i].child_parts:
			if is_instance_valid(c) and not out.has(c):
				out.append(c)
		i += 1
	return out

## A part of stone breaks. A limb snaps off at its joint, with no blood, and crumbles on the sand: the part and what hangs from it are
## gone (the man comes out of it a limb short: Body.missing). The head or the trunk of a statue breaks, and all of him with it: he is dead.
static func break_part(f, part, at: Vector3, dir: Vector3, res: Dictionary = {}) -> void:
	if part == f.torso or part == f.head:
		break_man(f, at, dir, res)
		return
	var pieces := _subtree(part)
	var idx := []
	for p in pieces:
		idx.append(f.parts.find(p))
	if not part.severed:
		var r: Dictionary = res if res.has("severed") else {"removed": [], "severed": []}
		var all := PackedInt32Array()
		for i in part.fx.size():
			if part.alive[i] == 1:
				all.append(i)
		f.sever(part, r, all, true)
	for p in pieces:
		crumble(p, at, dir)
		_forget(f, p)
	f.stone_broke.emit(f, idx, at, dir)

## A part that broke off and crumbled is no part of him, stone or not: the count of his stone parts forgets it.
static func _forget(f, p) -> void:
	if p.stone:
		p.stone = false
		f.stone_n = maxi(0, f.stone_n - 1)
	p.stone_src = -1
	p.stone_hp = 0.0
	p.stone_chips = PackedInt32Array()
	p.stone_orig = PackedColorArray()
	p.stone_order = PackedInt32Array()
	p.stone_starts = PackedInt32Array()
	p.stone_k = SHELLS

## A statue (or a man with stone in his heart) breaks to pieces, every part of him, and he is dead.
static func break_man(f, at: Vector3, dir: Vector3, res: Dictionary = {}) -> void:
	var idx := []
	for p in f.parts:
		idx.append(f.parts.find(p))
	for p in f.parts:
		if p.parent_part != null and p != f.head and not p.severed:
			var r: Dictionary = res if res.has("severed") else {"removed": [], "severed": []}
			var all := PackedInt32Array()
			for i in p.fx.size():
				if p.alive[i] == 1:
					all.append(i)
			f.sever(p, r, all, true)
	for p in f.parts:
		crumble(p, at, dir)
		_forget(f, p)
	f.stone_broke.emit(f, idx, at, dir)
	f.petrified = false
	f.die("shattered")

## A part of stone falls to pieces: its voxels in lumps that tumble off from the blow and lie on the sand a few seconds before they crumble away, the
## rest of it dust. (Drawing and a few bodies: on the host the lumps are real, and a guest makes his own the same way.)
static func crumble(p, at: Vector3, dir: Vector3) -> void:
	if not is_instance_valid(p):
		return
	var live := PackedInt32Array()
	for i in p.fx.size():
		if p.alive[i] == 1:
			live.append(i)
	if live.is_empty():
		return
	# The lumps: the voxels sorted into cubes of cells, the biggest few kept whole, the rest dust. (A big part breaks into more.)
	var cell := 6 if live.size() < 6000 else 9
	var groups := {}
	for i in live:
		var key := Vector3i(int(p.fx[i]) / cell, int(p.fy[i]) / cell, int(p.fz[i]) / cell)
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(i)
	var lumps: Array = groups.values()
	lumps.sort_custom(func(a, b): return a.size() > b.size())
	var keep := LUMPS_BIG if live.size() >= 6000 else LUMPS_SMALL
	var made := 0
	var rest := []
	for g in lumps:
		if made < keep and (g as Array).size() >= LUMP_MIN and not Engine.is_editor_hint():
			var vox: Array = p.remove_voxels(g, false, false)
			var out: Vector3 = ((vox[0].p as Vector3) - at).normalized() if not vox.is_empty() and ((vox[0].p as Vector3) - at).length() > 0.01 else dir
			var ch = Chunk.spawn(p, vox, (out * 2.2 + dir * 1.2 + Vector3(0, 1.5, 0)))
			if ch != null:
				ch.dusty = true
				ch.t = maxf(ch.t, Chunk.LIFE - RUBBLE_LIFE)
				made += 1
			continue
		rest.append_array(g)
	if not rest.is_empty():
		p.remove_voxels(rest, false, false)
	p.hp = 0.0
	dust_at(p, 22)

## What a guest does on the host's word that parts broke (Match.guest_message "shatter"): the same crumbling, drawn (his parts are held by the host's snapshots).
static func break_local(f, part_indices: Array, at: Vector3, dir: Vector3) -> void:
	for pi in part_indices:
		var i := int(pi)
		if i >= 0 and i < f.parts.size():
			var p: VoxelPart = f.parts[i]
			if p.parent_part != null and p != f.head:
				p.severed = true
			crumble(p, at, dir)
			_forget(f, p)

## Dust where stone is arriving, leaving or falling (drawing).
static func dust_at(p, n := 24) -> void:
	var fx_ = Fx.current
	if fx_ == null or fx_.headless or not is_instance_valid(p):
		return
	fx_.burst("dust", p.global_position, n, Vector3.UP, 0.7, Color(0.66, 0.64, 0.6, 0.35))
