class_name ClothLayout
extends RefCounted
## Where a part's cloth is (docs/DESIGN.md "הגוף והבגדים"; docs/tech/clothes.md 2.1): the generator's "cl" int per drawn
## cell (tools/gen_wizard_body.py cloth_bits: class, region, angle bin, hang t, gap off the body) with the cell's place in
## the part's frame, a coarse bucket grid over the places, and each loose region's cells sorted by (bin, t) so "all of
## the region below a cut in these bins" is a slice, never a flood fill. Built once per build and part, lazily on the first
## cloth event (a whole robe costs nothing). Read only.

const NONE := 0
const TIGHT := 1
const LOOSE := 2
const BOOT := 3
const TRIM := 4
const SASH := 5
const HAT := 6            # (a hat's felt: WizardHat's cells, ClothLayout.of_hat)

const R_BELL_R := 1
const R_BELL_L := 2
const R_SKIRT_R := 3
const R_SKIRT_L := 4
const R_SKIRT_TOP := 5
const R_HEM := 6
const R_TAIL := 7
const R_COLLAR := 8
const R_CHEST := 9
const R_SHOULDER := 10
const R_ARM := 11
const R_SHAFT := 12
const R_FOOT := 13
const R_LEG := 14
const R_HAT_CROWN := 1    # (the hat's own regions)
const R_HAT_BRIM := 2
const R_HAT_TIP := 3
const R_HAT_BAND := 4
const BINS := 32
const SKIRT_FAMILY := [R_SKIRT_R, R_SKIRT_L, R_SKIRT_TOP, R_HEM]

static var _cache := {}

var key := ""
var n := 0
var cl := PackedInt32Array()
var pos := PackedVector3Array()      # each cell's middle, in the part's frame (as the layout lays it, unbent)
var par := PackedInt32Array()        # the body voxel each cell lies over (-1 none)
var fsz := 0.01                      # a cell's size
var bsz := 0.04                      # a bucket's
var buckets := {}                    # Vector3i -> PackedInt32Array
var loose := {}                      # region -> {"cells": PackedInt32Array sorted by (bin, t), "start": PackedInt32Array(BINS + 1)}
var region_bins := {}                # region -> how many bins it has cells in, on this part
var cloth_n := 0
var hat := false
const UNDERSIDE_GAP := 2
var _skirt_rest := PackedInt32Array()   # (lazy, rest_of_skirt; its first is -1)
var rooms: Array[PackedInt32Array] = []   # the buckets in a row, and the middle of each
var room_mid := PackedVector3Array()
var mask := PackedByteArray()        # 1 where a cell is cloth (the C++ search's)
var lo_at := Vector3.ONE * 1e9       # the box round all the cloth's cells
var hi_at := -Vector3.ONE * 1e9
var top_at := -1                     # (a hat's) its highest cell
var _by_par := {}                    # (lazy, cells_over) body voxel -> Array of the cells over it


static func cls(v: int) -> int:
	return v & 7


static func region(v: int) -> int:
	return (v >> 3) & 15


static func bin(v: int) -> int:
	return (v >> 7) & 31


static func tq(v: int) -> int:
	return (v >> 12) & 255


static func gap(v: int) -> int:
	return (v >> 20) & 31


static func pack(c: int, r: int, b: int, t: int, g: int) -> int:
	return (c & 7) | ((r & 15) << 3) | ((b & 31) << 7) | ((t & 255) << 12) | ((g & 31) << 20)


## The cloth layout of a fine-drawn part (a wizard's), or null (no cloth data: a gladiator, a beast, a head).
static func of_part(p: VoxelPart) -> ClothLayout:
	if p == null or p.fine.is_empty() or not p.fine.has("body") or not p.fine.has("d"):
		return null
	var d: Dictionary = p.fine.d
	var c: PackedInt32Array = d.get("cl", PackedInt32Array())
	var par_: PackedInt32Array = p.fine.par
	if c.is_empty() or c.size() != par_.size():
		return null
	var k := String(p.fine.build).get_slice("~", 0) + "|" + String(p.part_name) + "|" + str(snappedf(float(p.fine.fsz), 0.00001))
	if _cache.has(k):
		return _cache[k]
	var L := ClothLayout.new()
	L.key = k
	L.n = c.size()
	L.cl = c
	L.par = par_
	L.fsz = float(p.fine.fsz)
	var xf: Array = p.fine.xf
	L.pos.resize(L.n)
	for s in L.n:
		L.pos[s] = (xf[s] as Transform3D).origin
	L._index()
	_cache[k] = L
	return L


## The hat's layout from WizardHat's own cells (head frame): its felt is all cloth with no flesh under it; region by
## where the cell is on the cone (brim: the low wide ring; tip: the top `cloth.hat_tip_t` of its height), t its height.
static func of_hat(h: WizardHat) -> ClothLayout:
	if h == null or h.mi == null or not is_instance_valid(h.mi):
		return null
	var mm := h.mi.multimesh
	var L := ClothLayout.new()
	L.hat = true
	L.key = "hat|" + str(h.get_instance_id())
	L.n = mm.instance_count
	L.pos.resize(L.n)
	L.cl.resize(L.n)
	L.par.resize(L.n)
	L.par.fill(-1)
	var lo := INF
	var hi := -INF
	var cx := 0.0
	var cz := 0.0
	for s in L.n:
		var o: Vector3 = (h.cell_xf[s] as Transform3D).origin if s < h.cell_xf.size() else mm.get_instance_transform(s).origin
		L.pos[s] = o
		lo = minf(lo, o.y)
		hi = maxf(hi, o.y)
		cx += o.x
		cz += o.z
	cx /= maxf(1.0, float(L.n))
	cz /= maxf(1.0, float(L.n))
	var vox := h.head.vf * h.head.part_scale
	L.fsz = vox / 3.0
	var tip_t := Tuning.f("cloth.hat_tip_t")
	var brim_t := Tuning.f("cloth.hat_brim_t")
	for s in L.n:
		var o := L.pos[s]
		var t := (o.y - lo) / maxf(1e-4, hi - lo)
		var a := atan2(o.z - cz, o.x - cx)
		var r := R_HAT_CROWN
		if t >= tip_t:
			r = R_HAT_TIP
		elif t <= brim_t:
			r = R_HAT_BRIM
		var b := clampi(floori((a + PI) / TAU * float(BINS)), 0, BINS - 1)
		L.cl[s] = pack(HAT, r, b, clampi(roundi(t * 255.0), 0, 255), 31)
	L._index()
	return L


func _index() -> void:
	bsz = fsz * 4.0
	var tmp := {}
	var lo_: Dictionary = {}
	mask.resize(n)
	var hi_y := -INF
	for s in n:
		if pos[s].y > hi_y:
			hi_y = pos[s].y
			top_at = s
		var v := cl[s]
		if cls(v) == NONE:
			continue
		cloth_n += 1
		mask[s] = 1
		lo_at = lo_at.min(pos[s])
		hi_at = hi_at.max(pos[s])
		var b := Vector3i((pos[s] / bsz).floor())
		if not tmp.has(b):
			tmp[b] = []
		(tmp[b] as Array).append(s)
		if cls(v) == LOOSE or (hat and region(v) != R_HAT_CROWN):
			var r := region(v)
			if not lo_.has(r):
				lo_[r] = []
			(lo_[r] as Array).append(s)
	for b: Vector3i in tmp:
		buckets[b] = PackedInt32Array(tmp[b])
		rooms.append(buckets[b])
		room_mid.append((Vector3(b) + Vector3.ONE * 0.5) * bsz)
	for r in lo_:
		var arr: Array = lo_[r]
		arr.sort_custom(func(a: int, b: int) -> bool:
			var ka := bin(cl[a]) * 256 + tq(cl[a])
			var kb := bin(cl[b]) * 256 + tq(cl[b])
			return ka < kb or (ka == kb and a < b))
		var start := PackedInt32Array()
		start.resize(BINS + 1)
		var k := 0
		var seen := 0
		for bi in BINS:
			start[bi] = k
			var had := false
			while k < arr.size() and bin(cl[arr[k]]) == bi:
				k += 1
				had = true
			if had:
				seen += 1
		start[BINS] = arr.size()
		loose[r] = {"cells": PackedInt32Array(arr), "start": start}
		region_bins[r] = seen


## The cloth cells nearer than `w` to the plane through `c` square to `n`, bucket by bucket (nothing of a bucket the plane stays clear of is looked at).
func near_plane(c: Vector3, n: Vector3, w: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var reach := w + bsz * 0.8661
	for k in room_mid.size():
		if absf((room_mid[k] - c).dot(n)) >= reach:
			continue
		for s in rooms[k]:
			if absf((pos[s] - c).dot(n)) < w:
				out.append(s)
	return out


## Cloth cells within `r` of `lp` (part frame).
func near(lp: Vector3, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var a := Vector3i(((lp - Vector3.ONE * r) / bsz).floor())
	var b := Vector3i(((lp + Vector3.ONE * r) / bsz).floor())
	var r2 := r * r
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				var k := Vector3i(x, y, z)
				if not buckets.has(k):
					continue
				for s in (buckets[k] as PackedInt32Array):
					if pos[s].distance_squared_to(lp) <= r2:
						out.append(s)
	return out


const WIDER := 1.00001   # (the C++ search measures a hair apart from here: it is asked a hair wider, and each cell it finds is measured here)

static var _core: Object = null
static var _core_asked := false

static func _native() -> Object:
	if not _core_asked:
		_core_asked = true
		var c := Greedy.core()
		if c != null and c.has_method("points_near"):
			_core = c
	return _core


## `near`'s cells in the order of their numbers, without those marked in `skip` (the C++ core's search over them all, where there is one:
## for a reach of more than a few cells many times as fast as the buckets here).
func near_set(lp: Vector3, r: float, skip := PackedByteArray()) -> PackedInt32Array:
	var out := PackedInt32Array()
	var nc := _native()
	if nc == null:
		for s in near(lp, r):
			if s >= skip.size() or skip[s] == 0:
				out.append(s)
		out.sort()
		return out
	var r2 := r * r
	for s: int in nc.points_near(pos, mask, skip, lp, r * WIDER):
		if pos[s].distance_squared_to(lp) <= r2:
			out.append(s)
	return out


## Every cloth cell within `r` of any of the points `at`, each once, in the order of their numbers, without those marked in `skip`.
## The points are taken in clumps: the cells round a clump are picked out once, and each of its points measured against those few.
## `from`, where it is given, gets the number of the point each was found by, in the same order (and then they come as they were found).
func near_any(at: PackedVector3Array, r: float, skip := PackedByteArray(), from: Variant = null) -> PackedInt32Array:
	var out := PackedInt32Array()
	var by := PackedInt32Array()
	var seen := skip.duplicate()
	seen.resize(n)
	var nc := _native()
	if nc == null:
		for i in at.size():
			for s in near(at[i], r):
				if seen[s] == 0:
					seen[s] = 1
					out.append(s)
					by.append(i)
		if from != null:
			(from as Array).append(by)
		else:
			out.sort()
		return out
	var r2 := r * r
	var wide := r * WIDER
	var size := fsz * 8.0
	var clumps := {}
	for i in at.size():
		var k := Vector3i((at[i] / size).floor())
		if clumps.has(k):
			(clumps[k] as Array).append(i)
		else:
			clumps[k] = [i]
	for k: Vector3i in clumps:
		var row: Array = clumps[k]
		var lo := at[row[0]]
		var hi := lo
		for i: int in row:
			lo = lo.min(at[i])
			hi = hi.max(at[i])
		var few: PackedInt32Array = nc.points_near(pos, mask, seen, (lo + hi) * 0.5, (lo.distance_to(hi) * 0.5 + r) * WIDER)
		if few.is_empty():
			continue
		var m := few.size()
		if from == null and m < row.size():
			# (Fewer cells than points: each cell asks whether a point is near it.)
			var pts := PackedVector3Array()
			pts.resize(row.size())
			for i in row.size():
				pts[i] = at[row[i]]
			var all := PackedByteArray()
			all.resize(row.size())
			all.fill(1)
			for s in few:
				var c := pos[s]
				for i: int in nc.points_near(pts, all, PackedByteArray(), c, wide):
					if c.distance_squared_to(pts[i]) <= r2:
						seen[s] = 1
						out.append(s)
						break
			continue
		var sub := PackedVector3Array()
		sub.resize(m)
		for q in m:
			sub[q] = pos[few[q]]
		var ones := PackedByteArray()
		ones.resize(m)
		ones.fill(1)
		var got := PackedByteArray()
		got.resize(m)
		for i: int in row:
			var c := at[i]
			for q: int in nc.points_near(sub, ones, got, c, wide):
				if sub[q].distance_squared_to(c) <= r2:
					got[q] = 1
					seen[few[q]] = 1
					out.append(few[q])
					by.append(i)
	if from != null:
		(from as Array).append(by)
	else:
		out.sort()
	return out


## The cloth cell nearest `lp` within `r` (-1 none).
func nearest(lp: Vector3, r: float) -> int:
	var best := -1
	var bd := INF
	for s in near(lp, r):
		var d := pos[s].distance_squared_to(lp)
		if d < bd or (d == bd and s < best):
			bd = d
			best = s
	return best


## Cloth cells within `r` of the segment a..b (part frame), in the order of their numbers: walked slab by slab of buckets along the
## way the segment runs most, and only where it is in the cloth's own box.
func along_segment(a: Vector3, b: Vector3, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	# The stretch of it inside the box round the cloth, `r` wider.
	var t0 := 0.0
	var t1 := 1.0
	var ab := b - a
	var wide := r * WIDER + 1e-6
	for x in 3:
		var lo := lo_at[x] - wide - a[x]
		var hi := hi_at[x] + wide - a[x]
		if absf(ab[x]) < 1e-9:
			if lo > 0.0 or hi < 0.0:
				return out
			continue
		var u := lo / ab[x]
		var v := hi / ab[x]
		t0 = maxf(t0, minf(u, v))
		t1 = minf(t1, maxf(u, v))
	if t0 > t1:
		return out
	var p := a + ab * t0
	var q := a + ab * t1
	var run := (q - p).abs()
	var m := 0 if run.x >= run.y and run.x >= run.z else (1 if run.y >= run.z else 2)
	if p[m] > q[m]:
		var swap := p
		p = q
		q = swap
	var r2 := r * r
	var rr := Vector3.ONE * wide
	var along := q[m] - p[m]
	for k in range(floori((p[m] - wide) / bsz), floori((q[m] + wide) / bsz) + 1):
		# (The piece of it whose neighbourhood reaches this slab of buckets.)
		var u := 0.0
		var v := 1.0
		if along > 1e-9:
			u = clampf((float(k) * bsz - wide - p[m]) / along, 0.0, 1.0)
			v = clampf((float(k + 1) * bsz + wide - p[m]) / along, 0.0, 1.0)
		var c := p + (q - p) * u
		var d := p + (q - p) * v
		var lo3 := Vector3i(((c.min(d) - rr) / bsz).floor())
		var hi3 := Vector3i(((c.max(d) + rr) / bsz).floor())
		lo3[m] = k
		hi3[m] = k
		for x in range(lo3.x, hi3.x + 1):
			for y in range(lo3.y, hi3.y + 1):
				for z in range(lo3.z, hi3.z + 1):
					var cells = buckets.get(Vector3i(x, y, z))
					if cells == null:
						continue
					for s: int in (cells as PackedInt32Array):
						if _seg_d2(pos[s], a, b) <= r2:
							out.append(s)
	out.sort()
	return out


static func _seg_d2(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-12), 0.0, 1.0)
	return p.distance_squared_to(a + ab * t)


## The cells of loose region `r` in bin `b` from hang `t0` (0..255) on: a slice of the sorted region.
func slice_below(r: int, b: int, t0: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if not loose.has(r):
		return out
	var L: Dictionary = loose[r]
	var cells: PackedInt32Array = L.cells
	var start: PackedInt32Array = L.start
	for k in range(start[b], start[b + 1]):
		if tq(cl[cells[k]]) >= t0:
			out.append(cells[k])
	return out


## The skirt's cells that are not loose: lying on his leg, or its flat underside (told by how far off the leg they are).
func rest_of_skirt() -> PackedInt32Array:
	if _skirt_rest.is_empty():
		_skirt_rest.append(-1)
		for s in n:
			var r := region(cl[s])
			if (SKIRT_FAMILY.has(r) and cls(cl[s]) in [TIGHT, TRIM]) or (r in [R_LEG, R_SHAFT] and gap(cl[s]) >= UNDERSIDE_GAP):
				_skirt_rest.append(s)
	return _skirt_rest.slice(1)


## How hard the cloth of cell `s` is to open, against the robe's (trim, sash, leather, felt).
func material_k(s: int) -> float:
	match cls(cl[s]):
		TRIM, SASH:
			return Tuning.f("cloth.trim_k")
		BOOT:
			return Tuning.f("cloth.leather_k")
		HAT:
			return Tuning.f("cloth.felt_k")
	return 1.0


## The cells that lie over body voxel `j` (par), loose ones included however far they hang from it (built once per layout).
func cells_over(j: int) -> Array:
	if _by_par.is_empty():
		for s in n:
			var q := par[s]
			if q >= 0:
				if not _by_par.has(q):
					_by_par[q] = []
				(_by_par[q] as Array).append(s)
	return _by_par.get(j, [])


## What a first blow would otherwise stop to work out (ClothLayer._prewarm).
func ready_lists() -> void:
	cells_over(-1)
	if not loose.is_empty():
		rest_of_skirt()


func is_loose(s: int) -> bool:
	var v := cl[s]
	return cls(v) == LOOSE or (hat and region(v) != R_HAT_CROWN)
