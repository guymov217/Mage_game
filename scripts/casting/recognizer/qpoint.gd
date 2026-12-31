class_name QPointRecognizer
extends RefCounted
## The $Q point-cloud recognizer (Vatavu, Anthony, Wobbrock, "$Q: A Super-Quick, Articulation-Invariant Stroke-Gesture
## Recognizer for Low-Resource Devices", MobileHCI 2018), as docs/DESIGN.md "איך מזהים סמל: החלטה טכנית" asks.
##
## A gesture is a cloud of N=32 points: resampled along its length, scaled by its larger side (uniform: the aspect ratio
## stays), translated to its centroid. Two clouds are compared by greedy one-to-one matching from several start points in
## both directions, with weights N..1 ($P/$Q), so the result does not depend on drawing direction or on where a closed
## shape starts: an M drawn from the left or from the right is the same cloud.
## Speed-ups from the paper: a look-up table (LUT) per template giving the nearest template point for any grid cell, used
## for a lower bound per start (LB1, the candidate looked up in the template's LUT) and early abandoning inside the
## matching. On top of the paper: a shortlist. Every label gets a union distance field (min over its templates); the
## candidate's mean squared distance to it ranks the labels in ~2 us each, and $Q runs only on the best few labels'
## templates (opts.shortlist, default SHORTLIST). opts.exhaustive scores every label exactly (tests, pair gaps).
##
## SCORE (the "accuracy", 0..1, 1 = identical clouds):
##   D = sum_k w_k |c_k - t_k|^2 / sum_k w_k      weighted mean squared distance of the best matching (unit = larger side)
##   r = sqrt(D)                                  RMS distance between matched points
##   score = clamp(1 - (r / r_zero)^2 ... see score_from_distance(): 1 at r = 0, falls smoothly, 0 at r >= r_zero
## r_zero is data/tuning.json "casting.qscore_zero_rms" (impl).

const N := 32
const LUT_M := 32            ## LUT grid cells per side
const LUT_HALF := 0.75       ## the LUT covers normalized coords [-LUT_HALF, LUT_HALF]; points outside clamp to the edge
const EPSILON := 0.5         ## $Q: start step = floor(N^(1 - EPSILON))
const SHORTLIST := 5         ## labels that go to full $Q matching
const ORDER_SUB := 2         ## templates of a label are ordered by the chamfer of every ORDER_SUB-th candidate point
const KNN := 4               ## nearest template points kept per LUT cell (greedy matching checks these before scanning)

const W_SUM := float(N * (N + 1)) / 2.0


class Cloud:
	extends RefCounted
	var label: String = ""
	var mirrored: bool = false
	var closed: bool = false
	var pts: PackedVector2Array = PackedVector2Array()   ## N normalized points, drawing order
	var cells: PackedInt32Array = PackedInt32Array()     ## LUT cell of every point
	var lut: PackedInt32Array = PackedInt32Array()       ## LUT_M^2: index of the nearest point (templates only)
	var df: PackedFloat32Array = PackedFloat32Array()    ## LUT_M^2: squared distance to the nearest point (templates only)
	var knn: PackedInt32Array = PackedInt32Array()       ## LUT_M^2 * KNN: the KNN nearest points of every cell, nearest first
	var df_lo: PackedFloat32Array = PackedFloat32Array() ## LUT_M^2: a true lower bound of the squared nearest distance of any point in the cell
	var sharp: float = -1.0                              ## corner signature (corner check), filled on first use
	var own: bool = false                                ## a player's calibration drawing (opts.penalty does not apply)


var templates: Array[Cloud] = []
var _by_label: Dictionary = {}       ## label -> PackedInt32Array of template indices
var _union_df: Dictionary = {}       ## label -> PackedFloat32Array
var _union_lo: Dictionary = {}       ## label -> PackedFloat32Array: min of the templates' df_lo (_bound)
var _own_labels: Dictionary = {}     ## label -> true when it has a player's calibration template (Cloud.own)
var _order_mat: Dictionary = {}      ## label -> PackedFloat32Array LUT_M^2 x its template count: every template's df per
                                     ## cell side by side (orders a label's templates in one pass; built on first use)
var _other: Dictionary = {}          ## label -> Cloud: its other way (set_other_way), the same outline along another line
var _mirror_ok: Dictionary = {}      ## label -> true when its mirror image counts as the same symbol MIRRORED
var _base: QPointRecognizer = null   ## fork(): the shared recognizer this one extends
var _base_count: int = 0             ## fork(): base templates already taken over
var r_zero: float = 0.2
## speed knobs (see the header): $Q start step (0 = the paper's floor(N^(1-eps))), both matching directions, templates
## per label that reach $Q (by their chamfer), and the runner-up window: another label is matched exactly only while it
## can still come within runner_gap of the best score (it is only needed for mixtures, which need a gap <= 0.1)
var start_step: int = 0
var both_directions: bool = false
var per_label: int = 2
var shortlist: int = SHORTLIST
var max_starts: int = 0             ## > 0: match only this many start points per template (by their lower bound)
## > 0: a label that is not the best so far is matched from only this many starts (by their lower bound): it only
## competes for the runner-up and must beat a threshold the best label set (casting.runner_starts)
var runner_starts: int = 0
var runner_gap: float = 0.2
## A mirror image (labels with set_mirror_allowed) competes this much (score) below its raw match, so MIRRORED wins
## only when it is clearly better than the glyph itself (casting.mirror_margin).
var mirror_penalty: float = 0.0
## The corner check (corner_penalty): casting.corner_check_weight, casting.corner_check_tol_deg.
var corner_weight: float = 0.0
var corner_tol_deg: float = 30.0
var _taken := PackedByteArray()      ## _greedy_knn's scratch (template points already matched)
var _sat := PackedFloat32Array()     ## cloud_match's scratch: prefix sums of the LB1 terms
var _lbs := PackedFloat32Array()     ## cloud_match's scratch: the lower bound of every start
var _ord := PackedInt32Array()       ## cloud_match's scratch: the starts by their lower bound
var stats_cloud_calls: int = 0       ## CloudDistance calls since the last reset (profiling)
var stats_inner: int = 0             ## points matched inside CloudDistance (profiling)
var stats_matches: int = 0           ## cloud_match calls (profiling)
var stats_skipped: int = 0           ## (label, mirrored) entries skipped by their lower bound (profiling)


func _init(zero_rms: float = -1.0) -> void:
	r_zero = zero_rms if zero_rms > 0.0 else 0.2


# --- templates -------------------------------------------------------------------------------------------------------

func add_template(label: String, points: PackedVector2Array, closed: bool = false) -> Cloud:
	var c := make_cloud(points, true)
	c.label = label
	c.closed = closed
	_add_cloud(c)
	return c


func _add_cloud(c: Cloud) -> void:
	var label := c.label
	templates.append(c)
	var idx: PackedInt32Array = _by_label.get(label, PackedInt32Array())
	idx.append(templates.size() - 1)
	_by_label[label] = idx
	var u: PackedFloat32Array = _union_df.get(label, PackedFloat32Array())
	if u.is_empty():
		u = c.df.duplicate()
	else:
		for k in u.size():
			u[k] = minf(u[k], c.df[k])
	_union_df[label] = u
	var ul: PackedFloat32Array = _union_lo.get(label, PackedFloat32Array())
	if ul.is_empty():
		ul = c.df_lo.duplicate()
	else:
		for k in ul.size():
			ul[k] = minf(ul[k], c.df_lo[k])
	_union_lo[label] = ul
	_order_mat.erase(label)
	if c.own:
		_own_labels[label] = true


## A recognizer that shares this one's templates (the clouds and their LUTs are not copied) and can take templates of
## its own: a player's calibration drawings go into the fork, never into the shared bank (one player's calibration
## must not change another player's reading on the server). sync() picks up templates added to the base later.
func fork() -> QPointRecognizer:
	var f := QPointRecognizer.new(r_zero)
	f._other = _other
	f.start_step = start_step
	f.both_directions = both_directions
	f.per_label = per_label
	f.shortlist = shortlist
	f.max_starts = max_starts
	f.runner_starts = runner_starts
	f.runner_gap = runner_gap
	f.mirror_penalty = mirror_penalty
	f.corner_weight = corner_weight
	f.corner_tol_deg = corner_tol_deg
	f._base = self
	f._base_count = 0
	f.sync()
	return f


func sync() -> void:
	if _base == null:
		return
	for k in range(_base_count, _base.templates.size()):
		_add_cloud(_base.templates[k])
	_base_count = _base.templates.size()
	for label: String in _base._mirror_ok.keys():
		_mirror_ok[label] = _base._mirror_ok[label]


## `label` may also be drawn along `points`, whose cloud is that of its templates though the line runs another way through it
## (GlyphShapes.SAME_OUTLINE): it is matched by the templates it has, and only what reads the line itself knows both ways.
func set_other_way(label: String, points: PackedVector2Array) -> void:
	_other[label] = make_cloud(points, true)


func set_mirror_allowed(label: String, allowed: bool) -> void:
	_mirror_ok[label] = allowed


func labels() -> Array:
	return _by_label.keys()


func template_count(label: String = "") -> int:
	if label == "":
		return templates.size()
	return (_by_label.get(label, PackedInt32Array()) as PackedInt32Array).size()


# --- normalization ---------------------------------------------------------------------------------------------------

## Resample to n points equally spaced along the path (zero-length steps, i.e. stops, are skipped).
static func resample(points: PackedVector2Array, n: int = N) -> PackedVector2Array:
	var out := PackedVector2Array()
	if points.is_empty():
		return out
	var total := 0.0
	for k in range(1, points.size()):
		total += points[k].distance_to(points[k - 1])
	if total < 1e-9:
		for k in n:
			out.append(points[0])
		return out
	var step := total / float(n - 1)
	var acc := 0.0
	out.append(points[0])
	var prev := points[0]
	var k2 := 1
	while k2 < points.size() and out.size() < n:
		var cur := points[k2]
		var d := prev.distance_to(cur)
		if d > 0.0 and acc + d >= step:
			var t := (step - acc) / d
			var q := prev.lerp(cur, t)
			out.append(q)
			prev = q
			acc = 0.0
		else:
			acc += d
			prev = cur
			k2 += 1
	while out.size() < n:
		out.append(points[points.size() - 1])
	return out


## Scale by the larger side (uniform) and translate to the centroid.
static func normalize(points: PackedVector2Array, n: int = N) -> PackedVector2Array:
	var pts := resample(points, n)
	var lx := INF
	var ly := INF
	var hx := -INF
	var hy := -INF
	var ctr := Vector2.ZERO
	for p in pts:
		if p.x < lx:
			lx = p.x
		if p.x > hx:
			hx = p.x
		if p.y < ly:
			ly = p.y
		if p.y > hy:
			hy = p.y
		ctr += p
	var side := maxf(maxf(hx - lx, hy - ly), 1e-9)
	ctr /= float(pts.size())
	var inv := 1.0 / side
	for k in pts.size():
		pts[k] = (pts[k] - ctr) * inv
	return pts


static func _cell_of(p: Vector2) -> int:
	var f := float(LUT_M - 1) / (2.0 * LUT_HALF)
	var x := clampi(int(round((p.x + LUT_HALF) * f)), 0, LUT_M - 1)
	var y := clampi(int(round((p.y + LUT_HALF) * f)), 0, LUT_M - 1)
	return y * LUT_M + x


static func _cell_center(cell: int) -> Vector2:
	var f := (2.0 * LUT_HALF) / float(LUT_M - 1)
	return Vector2(float(cell % LUT_M) * f - LUT_HALF, float(cell / LUT_M) * f - LUT_HALF)


## A cloud from raw points. with_lut builds the LUT and distance field (templates; ~3 ms each, done once).
static func make_cloud(points: PackedVector2Array, with_lut: bool = false) -> Cloud:
	var c := Cloud.new()
	c.pts = normalize(points)
	c.cells = _cells(c.pts)
	if with_lut:
		_build_lut(c)
	return c


## A cloud already normalized (e.g. mirrored).
static func cloud_from_normalized(pts: PackedVector2Array) -> Cloud:
	var c := Cloud.new()
	c.pts = pts
	c.cells = _cells(pts)
	return c


static func mirror_cloud(c: Cloud) -> Cloud:
	var m := PackedVector2Array()
	m.resize(c.pts.size())
	for k in c.pts.size():
		m[k] = Vector2(-c.pts[k].x, c.pts[k].y)
	var out := cloud_from_normalized(m)
	out.mirrored = not c.mirrored
	out.sharp = c.sharp
	return out


static func _cells(pts: PackedVector2Array) -> PackedInt32Array:
	var cells := PackedInt32Array()
	cells.resize(pts.size())
	var f := float(LUT_M - 1) / (2.0 * LUT_HALF)
	for k in pts.size():
		# _cell_of, inlined (round half away from zero = floor(v + 0.5) for v >= 0; negatives clamp to 0 either way)
		var x := int(floor((pts[k].x + LUT_HALF) * f + 0.5))
		var y := int(floor((pts[k].y + LUT_HALF) * f + 0.5))
		if x < 0:
			x = 0
		elif x > LUT_M - 1:
			x = LUT_M - 1
		if y < 0:
			y = 0
		elif y > LUT_M - 1:
			y = LUT_M - 1
		cells[k] = y * LUT_M + x
	return cells


static func _build_lut(c: Cloud) -> void:
	var cells := LUT_M * LUT_M
	c.lut.resize(cells)
	c.df.resize(cells)
	c.knn.resize(cells * KNN)
	c.df_lo.resize(cells)
	var f := (2.0 * LUT_HALF) / float(LUT_M - 1)
	var half_diag := f * 0.5 * sqrt(2.0)
	var pts := c.pts
	var n := pts.size()
	var bd := PackedFloat32Array()
	var bi := PackedInt32Array()
	bd.resize(KNN)
	bi.resize(KNN)
	for cy in LUT_M:
		var y := float(cy) * f - LUT_HALF
		for cx in LUT_M:
			var q := Vector2(float(cx) * f - LUT_HALF, y)
			for k in KNN:
				bd[k] = INF
				bi[k] = 0
			for j in n:
				var d := q.distance_squared_to(pts[j])
				if d < bd[KNN - 1]:
					var k2 := KNN - 1
					while k2 > 0 and bd[k2 - 1] > d:
						bd[k2] = bd[k2 - 1]
						bi[k2] = bi[k2 - 1]
						k2 -= 1
					bd[k2] = d
					bi[k2] = j
			var cell := cy * LUT_M + cx
			c.lut[cell] = bi[0]
			c.df[cell] = bd[0]
			var lo := maxf(0.0, sqrt(bd[0]) - half_diag)
			c.df_lo[cell] = lo * lo
			for k in KNN:
				c.knn[cell * KNN + k] = bi[k]


# --- matching --------------------------------------------------------------------------------------------------------

## $Q GreedyCloudMatch: the smallest weighted matching distance over the starts and both directions; >= min_so_far means
## "not better than min_so_far" (the exact value is then not computed).
func cloud_match(cand: Cloud, tmpl: Cloud, min_so_far: float = INF, starts_limit: int = 0) -> float:
	stats_matches += 1
	var n := cand.pts.size()
	var step := start_step if start_step > 0 else maxi(1, int(floor(pow(float(n), 1.0 - EPSILON))))
	# LB1 (paper's ComputeLowerBound): each candidate point looked up in the template's LUT, distance to that point
	if _sat.size() != n:
		_sat.resize(n)
	var sat := _sat
	var lb0 := 0.0
	var acc := 0.0
	var lut := tmpl.lut
	var tp := tmpl.pts
	var cpts := cand.pts
	var cells := cand.cells
	for i in n:
		var d: float = cpts[i].distance_squared_to(tp[lut[cells[i]]])
		acc += d
		sat[i] = acc
		lb0 += float(n - i) * d
	var ns := (n + step - 1) / step
	if _lbs.size() != ns:
		_lbs.resize(ns)
		_ord.resize(ns)
	var lbs := _lbs
	var order := _ord
	# starts in the order of their lower bounds (the most promising first: its full match tightens min_so_far for the
	# rest); start si is point si * step
	for si in ns:
		var i2 := si * step
		var lb := lb0 if i2 == 0 else lb0 + float(i2) * sat[n - 1] - float(n) * sat[i2 - 1]
		lbs[si] = lb
		var j3 := si
		while j3 > 0 and lbs[order[j3 - 1]] > lb:
			order[j3] = order[j3 - 1]
			j3 -= 1
		order[j3] = si
	if lbs[order[0]] >= min_so_far:
		return min_so_far
	# max_starts / starts_limit > 0 match only that many starts (the paper matches every start whose bound can still win)
	var lim_s := starts_limit if starts_limit > 0 else max_starts
	var limit := order.size() if lim_s <= 0 else mini(lim_s, order.size())
	for kk in limit:
		var oi := order[kk]
		if lbs[oi] >= min_so_far:
			break
		var s := oi * step
		min_so_far = minf(min_so_far, _greedy_knn(cand, tmpl, s, min_so_far))
		# reverse direction (template points into the candidate) at the starts the LB keeps; the paper's LB2
		# would need a LUT per candidate (~3 ms), more than all the matching it saves
		if both_directions:
			min_so_far = minf(min_so_far, _cloud_distance(tmpl.pts, cand.pts, s, min_so_far))
	return min_so_far


## Greedy matching of the candidate into the template ($Q CloudDistance with early abandoning): each candidate point
## (from `start`, weights n..1) takes the nearest still-unmatched template point. The KNN nearest template points of
## the candidate point's LUT cell are tried first; all template points are scanned only when those are all taken.
## Same result as the paper's full scan up to LUT-cell ties, at ~1/6 of the distance tests.
func _greedy_knn(cand: Cloud, tmpl: Cloud, start: int, min_so_far: float) -> float:
	stats_cloud_calls += 1
	var pts := cand.pts
	var cells := cand.cells
	var tp := tmpl.pts
	var knn := tmpl.knn
	var n := pts.size()
	if _taken.size() != n:
		_taken.resize(n)
	_taken.fill(0)
	var taken := _taken
	var i := start
	var weight := float(n)
	var total := 0.0
	for step in n:
		var p: Vector2 = pts[i]
		var o: int = cells[i] * KNN
		var best := INF
		var bi := -1
		# KNN == 4, unrolled
		var j: int = knn[o]
		var d: float
		if taken[j] == 0:
			best = p.distance_squared_to(tp[j])
			bi = j
		j = knn[o + 1]
		if taken[j] == 0:
			d = p.distance_squared_to(tp[j])
			if d < best:
				best = d
				bi = j
		j = knn[o + 2]
		if taken[j] == 0:
			d = p.distance_squared_to(tp[j])
			if d < best:
				best = d
				bi = j
		j = knn[o + 3]
		if taken[j] == 0:
			d = p.distance_squared_to(tp[j])
			if d < best:
				best = d
				bi = j
		if bi < 0:
			for j2 in n:
				if taken[j2] == 0:
					d = p.distance_squared_to(tp[j2])
					if d < best:
						best = d
						bi = j2
		taken[bi] = 1
		total += weight * best
		stats_inner += 1
		if total >= min_so_far:
			return total
		weight -= 1.0
		i += 1
		if i == n:
			i = 0
	return total


func _cloud_distance(pts: PackedVector2Array, tmpl: PackedVector2Array, start: int, min_so_far: float) -> float:
	stats_cloud_calls += 1
	var n := pts.size()
	var unmatched := PackedInt32Array()
	unmatched.resize(n)
	for k in n:
		unmatched[k] = k
	var cnt := n
	var i := start
	var weight := float(n)
	var total := 0.0
	while true:
		var p: Vector2 = pts[i]
		var best := INF
		var bi := 0
		for jj in cnt:
			var d: float = p.distance_squared_to(tmpl[unmatched[jj]])
			if d < best:
				best = d
				bi = jj
		cnt -= 1
		unmatched[bi] = unmatched[cnt]
		total += weight * best
		stats_inner += 1
		if total >= min_so_far:
			return total
		weight -= 1.0
		i += 1
		if i == n:
			i = 0
		if i == start:
			break
	return total


## The k entries ([key, ...]) with the smallest keys, ascending (selection; no lambdas in the hot path).
static func _smallest(entries: Array, k: int) -> Array:
	var out: Array = []
	var used := PackedByteArray()
	used.resize(entries.size())
	for r in mini(k, entries.size()):
		var bi := -1
		var bv := INF
		for i in entries.size():
			if used[i] == 0 and float(entries[i][0]) < bv:
				bv = float(entries[i][0])
				bi = i
		if bi < 0:
			break
		used[bi] = 1
		out.append(entries[bi])
	return out


## A true lower bound of cloud_match(cand, t) for every template t of a label, from the label's union df_lo (ul):
## each candidate point is at least that far from any template point, and $Q weights the points n..1 from one of
## cloud_match's starts, so the smallest weighted sum over those starts bounds the match (32 look-ups, no matching).
## recognize_cloud skips a label whose bound cannot reach its threshold; the result never changes.
func _bound(cand: Cloud, ul: PackedFloat32Array) -> float:
	var cells := cand.cells
	var n := cells.size()
	var step := start_step if start_step > 0 else maxi(1, int(floor(pow(float(n), 1.0 - EPSILON))))
	var lb0 := 0.0
	var acc := 0.0
	var best := INF
	var sats := PackedFloat32Array()
	sats.resize(n)
	for i in n:
		var u: float = ul[cells[i]]
		lb0 += float(n - i) * u
		acc += u
		sats[i] = acc
	var s := 0
	while s < n:
		var lb := lb0 if s == 0 else lb0 + float(s) * acc - float(n) * sats[s - 1]
		best = minf(best, lb)
		s += step
	return best


## The union chamfer (_chamfer) of the candidate for every label and, where allowed, its mirror image (key label + "~");
## "~cloud" holds the mirrored candidate. recognize_cloud ranks its shortlist by these (pass them as opts.chamfers to
## reuse them); score_from_distance(chamfer * W_SUM) estimates the best score a label can reach (one-sided, so in
## practice never below it).
func chamfers(cand: Cloud, labels: Array, use_mirror: bool) -> Dictionary:
	var out := {}
	var mcand: Cloud = null
	for label: String in labels:
		if not _union_df.has(label):
			continue
		var udf: PackedFloat32Array = _union_df[label]
		out[label] = _chamfer(cand, udf)
		if use_mirror and _mirror_ok.get(label, false):
			if mcand == null:
				mcand = mirror_cloud(cand)
			out[label + "~"] = _chamfer(mcand, udf)
	if mcand != null:
		out["~cloud"] = mcand
	return out


## The label's templates (indices) ordered by their chamfer on every ORDER_SUB-th candidate point, the best `count`
## (all when count <= 0).
func _ordered_templates(cc: Cloud, label: String, count: int) -> PackedInt32Array:
	var idxs: PackedInt32Array = _by_label[label]
	var t := idxs.size()
	if not _order_mat.has(label):
		var m := PackedFloat32Array()
		m.resize(LUT_M * LUT_M * t)
		for j in t:
			var df := templates[idxs[j]].df
			for cell in LUT_M * LUT_M:
				m[cell * t + j] = df[cell]
		_order_mat[label] = m
	var mat: PackedFloat32Array = _order_mat[label]
	var sums := PackedFloat32Array()
	sums.resize(t)
	var cells := cc.cells
	var k := 0
	while k < cells.size():
		var base := cells[k] * t
		for j in t:
			sums[j] += mat[base + j]
		k += ORDER_SUB
	var out := PackedInt32Array()
	for r in (mini(count, t) if count > 0 else t):
		var bj := 0
		var bv := INF
		for j in t:
			if sums[j] < bv:
				bv = sums[j]
				bj = j
		out.append(idxs[bj])
		sums[bj] = INF
	return out


## Shortlist key (smaller = better): the score a mean squared chamfer distance stands for, less a penalty, negated.
func _rank_key(chamfer: float, penalty: float) -> float:
	return penalty - score_from_distance(chamfer * W_SUM) + chamfer * 1e-3   # (the chamfer breaks ties at score 0)


## Mean squared distance from the candidate's points to a distance field (cheap one-sided chamfer).
static func _chamfer(cand: Cloud, df: PackedFloat32Array) -> float:
	var s := 0.0
	for cell in cand.cells:
		s += df[cell]
	return s / float(cand.cells.size())


# --- the corner check -------------------------------------------------------------------------------------------------
## $Q compares point clouds and ignores how the line runs, so a spiral and an eye (a pointed lens with a ring inside)
## can make nearly the same cloud. The corner signature keeps one fact of the line: its sharpest turn in the middle 60%
## (turning between the chords to the points 2 back and 2 ahead, degrees; the ends are left out, where a stroke starts,
## stops and hooks). A spiral turns smoothly (~50-110 deg), an eye has its lens tips (~100-150 deg). Checked only for
## open templates: a closed shape may start anywhere, so its corners can fall anywhere. The (label, mirrored) whose
## matched template differs by more than corner_tol_deg loses corner_weight x the excess / 90 deg from its score.

static func corner_signature(c: Cloud) -> float:
	if c.sharp >= 0.0:
		return c.sharp
	var p := c.pts
	var n := p.size()
	var m := 0.0
	for k in range(maxi(2, int(n * 0.2)), mini(n - 2, int(n * 0.8))):
		var a := p[k] - p[k - 2]
		var b := p[k + 2] - p[k]
		if a.length_squared() > 1e-12 and b.length_squared() > 1e-12:
			m = maxf(m, absf(a.angle_to(b)))
	c.sharp = rad_to_deg(m)
	return c.sharp


func corner_penalty(cand: Cloud, template_index: int) -> float:
	if corner_weight <= 0.0 or template_index < 0 or template_index >= templates.size():
		return 0.0
	var t := templates[template_index]
	if t.closed:
		return 0.0
	var d := absf(corner_signature(cand) - corner_signature(t)) - corner_tol_deg
	if d > 0.0 and _other.has(t.label):
		d = minf(d, absf(corner_signature(cand) - corner_signature(_other[t.label])) - corner_tol_deg)
	return corner_weight * d / 90.0 if d > 0.0 else 0.0


# --- scores ----------------------------------------------------------------------------------------------------------

## Raw weighted distance -> RMS distance between matched points (unit = the larger side of the shape).
static func rms_from_distance(d: float) -> float:
	return sqrt(maxf(d, 0.0) / W_SUM)


## The 0..1 "accuracy": 1 for identical clouds, 0 at r >= r_zero. Smooth near 1 (tiny wobbles cost little), steeper
## in the middle where clean / mixture / crumble are decided: score = 1 - x^1.5 with x = r / r_zero.
func score_from_distance(d: float, strictness: float = 1.0) -> float:
	var x := rms_from_distance(d) * strictness / r_zero
	return clampf(1.0 - pow(x, 1.5), 0.0, 1.0)


func distance_for_score(s: float, strictness: float = 1.0) -> float:
	var x := pow(clampf(1.0 - s, 0.0, 1.0), 1.0 / 1.5)
	var r := x * r_zero / strictness
	return r * r * W_SUM


# --- recognition -----------------------------------------------------------------------------------------------------

## Recognize a candidate cloud against the templates.
## opts: labels (Array, restrict), mirror (bool: also try the mirrored cloud for labels with set_mirror_allowed),
##       penalty ({label: score}: that label competes this much below its match: GlyphStructure's verdict),
##       chamfers (chamfers() of this candidate, to reuse), shortlist (int), per_label (int), exhaustive (bool: exact
##       best distance for every label),
##       strictness (float >= 1: less forgiving), min_score (only results above it count: label "" if none)
## Returns {label, score, distance, mirrored, template, runner_up, runner_up_score, scores: {label: score} (exhaustive),
##          cloud (the matched candidate cloud, mirrored if so); when no label reaches min_score: near_label, near_score
##          (the best one within runner_gap below it), if any}
func recognize_cloud(cand: Cloud, opts: Dictionary = {}) -> Dictionary:
	var allowed: Array = opts.get("labels", [])
	var use_mirror: bool = opts.get("mirror", true)
	var exhaustive: bool = opts.get("exhaustive", false)
	var k_short: int = int(opts.get("shortlist", shortlist))
	var strict: float = float(opts.get("strictness", 1.0))
	var n_per_label: int = int(opts.get("per_label", per_label))
	var pen: Dictionary = opts.get("penalty", {})
	var ch: Dictionary = opts.get("chamfers", {})
	if ch.is_empty():
		ch = chamfers(cand, allowed if not allowed.is_empty() else _by_label.keys(), use_mirror)
	var mcand: Cloud = ch.get("~cloud", null)
	# entries: [rank key, label, mirrored], ranked by the score the chamfer stands for (optimistic: one-sided) less the
	# label's penalty, so a label its structure contradicts makes room in the shortlist for one it does not
	var entries: Array = []
	for key0: String in ch.keys():
		if key0 == "~cloud":
			continue
		var mir0 := key0.ends_with("~")
		var lab0 := key0.trim_suffix("~") if mir0 else key0
		var lp0: float = 0.0 if _own_labels.has(lab0) else float(pen.get(lab0, 0.0))
		entries.append([_rank_key(ch[key0], lp0 + (mirror_penalty if mir0 else 0.0)), lab0, mir0])
	entries = _smallest(entries, entries.size() if exhaustive else k_short)
	# per (label, mirrored) best distance; thresholds keep the best two labels exact
	var best_by_key: Dictionary = {}
	var best_tmpl: Dictionary = {}
	var floor_d: float = distance_for_score(float(opts.get("min_score", 0.0)), strict) if float(opts.get("min_score", 0.0)) > 0.0 else INF
	# best and second-best distance among distinct labels (min_score: only better counts for the best; a runner-up
	# counts down to runner_gap below it, so the caller still sees how close the second symbol came)
	var floor_r: float = floor_d
	if floor_d < INF and runner_gap > 0.0:
		var ms: float = float(opts.get("min_score", 0.0)) - runner_gap
		floor_r = distance_for_score(ms, strict) if ms > 0.0 else INF
	var top := [floor_d, floor_r]
	var top_label := ["", ""]
	for e: Array in entries:
		var label: String = e[1]
		var mir: bool = e[2]
		var key := label + ("~" if mir else "")
		var cc: Cloud = mcand if mir else cand
		# a player's own calibration drawings of a symbol are that player's way of drawing it: the structure verdict
		# (opts.penalty) does not hold against them, only the mirror penalty
		var pen_m: float = mirror_penalty if mir else 0.0
		var pen_l: float = float(pen.get(label, 0.0)) + pen_m
		var pen_s: float = pen_m if _own_labels.has(label) else pen_l
		# a label whose lower bound (_bound) cannot reach the threshold is not matched at all
		if not exhaustive:
			var thr0: float = minf(minf(minf(best_by_key.get(label, INF), best_by_key.get(label + "~", INF)), floor_d), top[1])
			if runner_gap > 0.0 and label != top_label[0] and top[0] < INF:
				thr0 = minf(thr0, distance_for_score(score_from_distance(top[0]) - runner_gap))
			if thr0 < INF:
				var lbk: float = _bound(cc, _union_lo[label])
				if lbk >= (distance_for_score(score_from_distance(thr0) + pen_s) if pen_s > 0.0 else thr0):
					stats_skipped += 1
					continue
		# order this label's templates by their own chamfer (cheap) so the best comes first
		for ti: int in _ordered_templates(cc, label, 0 if (exhaustive or n_per_label <= 0) else n_per_label):
			pen_s = pen_m if templates[ti].own else pen_l
			var label_best: float = minf(minf(best_by_key.get(label, INF), best_by_key.get(label + "~", INF)), floor_d)
			# a template matters only if it improves its own label (exhaustive) or beats the current runner-up:
			# for a label in the top two min(label_best, top[1]) = label_best, for any other label it is top[1]
			var thr: float = label_best if exhaustive else minf(label_best, top[1])
			if not exhaustive and runner_gap > 0.0 and label != top_label[0] and top[0] < INF:
				thr = minf(thr, distance_for_score(score_from_distance(top[0]) - runner_gap))
			var d: float
			var lim := runner_starts if (not exhaustive and top_label[0] != "" and label != top_label[0]) else 0
			if pen_s > 0.0:
				# a mirror image competes mirror_penalty (score) below its raw match, a label whose line contradicts the
				# symbol's structure opts.penalty[label] below it (GlyphStructure)
				var thr_raw := distance_for_score(score_from_distance(thr) + pen_s) if thr < INF else INF
				var d_raw := cloud_match(cc, templates[ti], thr_raw, lim)
				d = distance_for_score(score_from_distance(d_raw) - pen_s) if d_raw < thr_raw else INF
				if score_from_distance(d_raw) - pen_s <= 0.0:
					d = INF
			else:
				d = cloud_match(cc, templates[ti], thr, lim)
			if d < thr and d < best_by_key.get(key, INF):   # below the threshold the value is exact
				best_by_key[key] = d
				best_tmpl[key] = ti
				# update the top two distinct labels
				if label == top_label[0]:
					top[0] = minf(top[0], d)
				elif d < top[0]:
					if top_label[0] != "":
						top[1] = top[0]
						top_label[1] = top_label[0]
					top[0] = d
					top_label[0] = label
				elif label == top_label[1]:
					top[1] = minf(top[1], d)
				elif d < top[1]:
					top[1] = d
					top_label[1] = label
	var res := {"label": "", "score": 0.0, "distance": INF, "mirrored": false, "template": -1, "runner_up": "",
		"runner_up_score": 0.0, "scores": {}, "cloud": cand}
	if top_label[0] == "":
		# nothing reached min_score: the closest label within runner_gap below it, for the caller's ambiguity checks
		if top_label[1] != "":
			res["near_label"] = top_label[1]
			res["near_score"] = score_from_distance(top[1], strict)
		return res
	# the corner check: every exactly matched (label, mirrored) loses corner_penalty() (see there)
	var comb: Dictionary = {}        # key -> score after the check
	var lab_best: Dictionary = {}    # label -> its key with the best score
	for key: String in best_by_key.keys():
		var sc2 := score_from_distance(best_by_key[key], strict) - corner_penalty(cand, int(best_tmpl[key]))
		comb[key] = sc2
		var lab := key.trim_suffix("~")
		if not lab_best.has(lab) or sc2 > float(comb[lab_best[lab]]):
			lab_best[lab] = key
	var l0 := ""
	var l1 := ""
	for lab: String in lab_best.keys():
		var v := float(comb[lab_best[lab]])
		if l0 == "" or v > float(comb[lab_best[l0]]):
			l1 = l0
			l0 = lab
		elif l1 == "" or v > float(comb[lab_best[l1]]):
			l1 = lab
	var k0: String = lab_best[l0]
	var s0 := maxf(0.0, float(comb[k0]))
	var min_s := float(opts.get("min_score", 0.0))
	if min_s > 0.0 and s0 < min_s:
		return res
	var mirrored := k0.ends_with("~")
	res["label"] = l0
	res["distance"] = distance_for_score(s0, strict)   # the distance the checked score stands for
	res["score"] = s0
	res["mirrored"] = mirrored
	res["template"] = best_tmpl.get(k0, -1)
	res["cloud"] = mcand if mirrored else cand
	res["plain_score"] = maxf(0.0, float(comb[l0])) if comb.has(l0) else 0.0
	res["mirror_score"] = maxf(0.0, float(comb[l0 + "~"])) if comb.has(l0 + "~") else -1.0
	if l1 != "":
		var s1 := maxf(0.0, float(comb[lab_best[l1]]))
		res["runner_up"] = l1
		res["runner_up_score"] = s1
		res["runner_up_distance"] = distance_for_score(s1, strict)
	if exhaustive:
		var sc: Dictionary = {}
		for lab2: String in lab_best.keys():
			sc[lab2] = maxf(0.0, float(comb[lab_best[lab2]]))
		res["scores"] = sc
	return res


func recognize(points: PackedVector2Array, opts: Dictionary = {}) -> Dictionary:
	return recognize_cloud(make_cloud(points), opts)


## Exact best score of the candidate against one label (mirrored: match the mirror image).
func score_label(cand: Cloud, label: String, mirrored: bool = false, min_score: float = 0.0, strictness: float = 1.0, penalty: float = 0.0) -> Dictionary:
	var cc := mirror_cloud(cand) if mirrored else cand
	var best := distance_for_score(min_score) if min_score > 0.0 else INF
	var found := false
	var bt := -1
	for ti in _by_label.get(label, PackedInt32Array()):
		var d := cloud_match(cc, templates[ti], best)
		if d < best:
			best = d
			bt = ti
			found = true
	var sc := maxf(0.0, score_from_distance(best, strictness) - corner_penalty(cc, bt) - penalty) if found else 0.0
	return {"score": sc, "distance": best if found else INF, "template": bt, "cloud": cc}


## Drawing order of the candidate relative to the template's canonical order: +1 same, -1 reversed, 0 unknown.
## Each candidate point (in drawing order) is looked up in the template's LUT; the signed steps between the indices of
## consecutive points are summed (wrapped for closed templates; jumps across a crossing are ignored).
func order_sign(cand: Cloud, template_index: int) -> int:
	if template_index < 0 or template_index >= templates.size():
		return 0
	var t := templates[template_index]
	var sum := _order_sum(cand, t)
	if _other.has(t.label):   # (whichever of the two ways the line follows further, from either end, says it)
		var way := _order_sum(cand, _other[t.label])
		if absi(way) > absi(sum):
			sum = way
	return signi(sum)


func _order_sum(cand: Cloud, t: Cloud) -> int:
	var n := t.pts.size()
	var sum := 0
	var prev := t.lut[cand.cells[0]]
	for k in range(1, cand.cells.size()):
		var cur := t.lut[cand.cells[k]]
		var dlt := cur - prev
		if t.closed:
			if dlt > n / 2:
				dlt -= n
			elif dlt < -n / 2:
				dlt += n
		if absi(dlt) <= n / 4:
			sum += dlt
		prev = cur
	return sum
