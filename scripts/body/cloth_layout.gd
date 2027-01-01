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
	for s in n:
		var v := cl[s]
		if cls(v) == NONE:
			continue
		cloth_n += 1
		var b := Vector3i((pos[s] / bsz).floor())
		if not tmp.has(b):
			tmp[b] = []
		(tmp[b] as Array).append(s)
		if cls(v) == LOOSE or (hat and region(v) != R_HAT_CROWN):
			var r := region(v)
			if not lo_.has(r):
				lo_[r] = []
			(lo_[r] as Array).append(s)
	for b in tmp:
		buckets[b] = PackedInt32Array(tmp[b])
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
		loose[r] = {"cells": PackedInt32Array(arr), "start": start, "line": _strip_lines(arr, start)}
		region_bins[r] = seen


## Each bin's strip of a loose region as a short line down it: the middle of its cells in LINE_STEPS bands of t, and how
## far a cell of the band lies from it (a cut finds the bands its plane crosses without visiting every cell).
const LINE_STEPS := 16


func _strip_lines(arr: Array, start: PackedInt32Array) -> Array:
	var out := []
	for bi in BINS:
		var mids := PackedVector3Array()
		var spread := PackedFloat32Array()
		var cnt := PackedInt32Array()
		mids.resize(LINE_STEPS)
		spread.resize(LINE_STEPS)
		cnt.resize(LINE_STEPS)
		for k in range(start[bi], start[bi + 1]):
			var j := mini(LINE_STEPS - 1, tq(cl[arr[k]]) * LINE_STEPS / 256)
			mids[j] += pos[arr[k]]
			cnt[j] += 1
		for j in LINE_STEPS:
			if cnt[j] > 0:
				mids[j] /= float(cnt[j])
		var from := PackedInt32Array()   # (where each band starts in the strip: the strip is sorted by t)
		from.resize(LINE_STEPS + 1)
		var at := start[bi]
		for j in LINE_STEPS:
			from[j] = at
			at += cnt[j]
		from[LINE_STEPS] = at
		for k in range(start[bi], start[bi + 1]):
			var j := mini(LINE_STEPS - 1, tq(cl[arr[k]]) * LINE_STEPS / 256)
			spread[j] = maxf(spread[j], pos[arr[k]].distance_to(mids[j]))
		out.append([mids, spread, cnt, from])
	return out


## The cells of loose region `r` that may lie within `w` of the plane through `c` square to `n` (a superset: the caller
## keeps the ones it wants), by the bands of each bin's strip the plane comes near.
func near_plane(r: int, c: Vector3, n: Vector3, w: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	if not loose.has(r):
		return out
	var L: Dictionary = loose[r]
	var cells: PackedInt32Array = L.cells
	var start: PackedInt32Array = L.start
	var lines: Array = L.line
	for bi in BINS:
		if start[bi] == start[bi + 1]:
			continue
		var mids: PackedVector3Array = lines[bi][0]
		var spread: PackedFloat32Array = lines[bi][1]
		var cnt: PackedInt32Array = lines[bi][2]
		var want := PackedByteArray()
		want.resize(LINE_STEPS)
		var any := false
		var prev_d := 0.0
		var prev_j := -1
		for j in LINE_STEPS:
			if cnt[j] == 0:
				continue
			var d := (mids[j] - c).dot(n)
			if absf(d) <= w + spread[j]:
				want[j] = 1
				any = true
			if prev_j >= 0 and signf(d) != signf(prev_d):
				for q in range(prev_j, j + 1):
					want[q] = 1
				any = true
			prev_d = d
			prev_j = j
		if not any:
			continue
		var from: PackedInt32Array = lines[bi][3]
		for j in LINE_STEPS:
			if want[j] == 1:
				for k in range(from[j], from[j + 1]):
					out.append(cells[k])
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


## Cloth cells within `r` of the segment a..b (part frame), walked bucket by bucket along it.
func along_segment(a: Vector3, b: Vector3, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var seen := {}
	var ln := a.distance_to(b)
	var steps := maxi(1, ceili(ln / (bsz * 0.5)))
	var r2 := r * r
	for k in steps + 1:
		var c := a.lerp(b, float(k) / float(steps))
		var lo3 := Vector3i(((c - Vector3.ONE * (r + bsz * 0.5)) / bsz).floor())
		var hi3 := Vector3i(((c + Vector3.ONE * (r + bsz * 0.5)) / bsz).floor())
		for x in range(lo3.x, hi3.x + 1):
			for y in range(lo3.y, hi3.y + 1):
				for z in range(lo3.z, hi3.z + 1):
					var bk := Vector3i(x, y, z)
					if seen.has(bk) or not buckets.has(bk):
						continue
					seen[bk] = true
					for s in (buckets[bk] as PackedInt32Array):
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


func is_loose(s: int) -> bool:
	var v := cl[s]
	return cls(v) == LOOSE or (hat and region(v) != R_HAT_CROWN)
