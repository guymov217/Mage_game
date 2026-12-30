class_name StrokeFeatures
extends RefCounted
## Time and motion analysis of one Stroke (docs/DESIGN.md "פרמטרי התנועה ומה כל אחד קובע", "כיול לשחקן הממוצע").
## The raw samples are resampled uniformly in time (HZ), so a stroke reads the same whether the input layer sampled every
## frame (stationary samples while the pen is still) or only on motion (a time gap while still), and after
## Stroke.to_net() decimation. The pen speed is measured over a short window (+-WIN samples) in screen heights per
## second; below casting.pause_speed_px_frac the pen is "stopped". Runs of stopped samples are:
##   lead hold   at the very start (the press before drawing; ignored)
##   final hold  touching the end, plus Stroke.end_hold() (the gap before the release): charge or beam hold
##   stops       everything in between, with their duration (dots, commas, the charge before an ending)
## path(k0, k1) returns the moving samples of a range (positions, times, speeds, cumulative arc length): the geometry
## of glyphs and tails, without the jitter of a still pen.

const HZ := 100.0
const WIN := 3                 ## speed window: +-3 samples = 60 ms
const GAP_FRAMES := 3.0        ## a time gap longer than this many input intervals is a still pen, not slow motion

var stroke: Stroke
var h: float = 900.0
var dt: float = 1.0 / HZ
var t: PackedFloat32Array = PackedFloat32Array()
var p: PackedVector2Array = PackedVector2Array()
var v: PackedFloat32Array = PackedFloat32Array()      ## screen heights per second
var moving: PackedByteArray = PackedByteArray()
var stops: Array = []          ## interior stops: {k0, k1, dur} (k = uniform sample index, inclusive)
var first_k: int = 0           ## first moving sample
var last_k: int = -1           ## last moving sample (the final hold starts after it)
var lead_hold: float = 0.0
var final_hold: float = 0.0
var max_excursion: float = 0.0 ## the farthest the pen got from the press point, screen heights
var tremor: float = 0.0        ## RMS deviation from the 5-sample average of the moving path / glyph-scale (see tremor_of)
var empty: bool = true
var pause_speed: float = 0.04
var twitch_frac: float = 0.006
var pause_rel: float = 0.2
var _paths: Dictionary = {}    ## path() results by range
var _pace: float = 0.0         ## the stroke's median moving speed (screen heights per second)


func _init(s: Stroke, pause_speed_frac: float = -1.0) -> void:
	stroke = s
	pause_speed = pause_speed_frac if pause_speed_frac > 0.0 else Tuning.f("casting.pause_speed_px_frac")
	twitch_frac = Tuning.f("casting.twitch_max_frac")
	pause_rel = Tuning.f("casting.pause_speed_rel")
	_analyze()


## A diagonal flick may be followed by a continuous small tremor, or by
## one late correction just before release. There need not be a still
## sample between them. Anchor the hold to the last brisk arrival inside
## a compact tip, before looking for commas. Never move the stroke itself.
func _flick_tip() -> int:
	var last := stroke.size()-1
	if last < 3 or twitch_frac<=0.0:
		return last
	var points := stroke.points
	var times := stroke.times
	var low := points[last]
	var high := low
	var limit := h*twitch_frac*2.5
	var first := last
	while first>0:
		var sample := points[first-1]
		low = low.min(sample)
		high = high.max(sample)
		if (high-low).length()>limit:
			break
		first -= 1
	if first==last or first==0 or stroke.duration()-times[first]<0.075:
		return last
	# Approach from outside the box, not a long slow drift or a new
	# line. At high polling rates the final flick can span several samples.
	var tip := first
	while tip<last:
		var travel := points[tip].distance_to(points[tip+1])
		if travel < h*0.45*maxf(0.001,times[tip+1]-times[tip]):
			break
		tip += 1
	if tip==last or stroke.duration()-times[tip]<0.075:
		return last
	var i := first-1
	while i>0 and points[i].distance_to(points[tip])<h*0.032:
		i -= 1
	var approach := points[tip]-points[i]
	if approach.length()<h*0.028 or minf(absf(approach.x),absf(approach.y))<approach.length()*0.20:
		return last
	if approach.length()<h*0.35*(times[tip]-times[i]):
		return last
	return tip


func _analyze() -> void:
	var n_raw := stroke.size()
	if n_raw == 0:
		return
	h = stroke.screen_height()
	n_raw = _flick_tip()+1
	var end_gap := maxf(0.0,stroke.duration()-stroke.times[n_raw-1])
	var pts := stroke.points
	var ts := stroke.times
	var o := pts[0]
	for k in n_raw:
		max_excursion = maxf(max_excursion, pts[k].distance_to(o))
	max_excursion /= h
	var t0 := ts[0]
	var t1 := ts[n_raw - 1]
	var n := int(ceil((t1 - t0) * HZ - 1e-6)) + 1
	t.resize(n)
	p.resize(n)
	# the input's own sampling interval (median); a longer gap means the pen was still (an input layer that only
	# reports motion): hold the position through the gap and move only in its last interval
	var gaps: Array = []
	for k in range(1, n_raw):
		gaps.append(ts[k] - ts[k - 1])
	gaps.sort()
	var dt_in: float = float(gaps[gaps.size() / 2]) if not gaps.is_empty() else dt
	var still_gap := maxf(GAP_FRAMES * dt_in, 2.0 * dt)
	var j := 0
	for k in n:
		var tk := minf(t0 + float(k) * dt, t1)
		while j < n_raw - 2 and ts[j + 1] < tk:
			j += 1
		if n_raw == 1:
			p[k] = pts[0]
		else:
			var ta := ts[j]
			var tb := ts[j + 1]
			if tb - ta > still_gap:
				ta = tb - dt_in
			var u := clampf((tk - ta) / (tb - ta), 0.0, 1.0) if tb > ta else 1.0
			p[k] = pts[j].lerp(pts[j + 1], u)
		t[k] = tk
	empty = false
	v.resize(n)
	moving.resize(n)
	var fast: Array = []
	for k in n:
		var a := maxi(0, k - WIN)
		var b := mini(n - 1, k + WIN)
		var span := t[b] - t[a]
		v[k] = p[b].distance_to(p[a]) / (span * h) if span > 0.0 else 0.0
		if v[k] >= pause_speed:
			fast.append(v[k])
	# a slow, careful drawer (accessibility: "מקל על הציור אבל לא מקצר אותו") slows down in every corner: below
	# casting.pause_speed_px_frac the pen counts as stopped only while that is also slow for THIS stroke (under
	# casting.pause_speed_rel x its median moving speed), so a 10-second glyph's corners are not commas
	fast.sort()
	_pace = float(fast[fast.size() / 2]) if not fast.is_empty() else 0.0
	if fast.size() >= 10:
		pause_speed = minf(pause_speed, pause_rel * _pace)
	for k in n:
		moving[k] = 1 if v[k] >= pause_speed else 0
	# a still hand is never perfectly still: a run of "moving" samples that never leaves a tiny box around where the pen
	# stopped (casting.twitch_max_frac x the height: a 1-px twitch, a mouse that settles) is part of the stop
	_absorb_twitches()
	# runs of stopped samples
	var k2 := 0
	first_k = 0
	last_k = n - 1
	var runs: Array = []
	while k2 < n:
		if moving[k2] == 0:
			var a2 := k2
			while k2 < n and moving[k2] == 0:
				k2 += 1
			runs.append([a2, k2 - 1])
		else:
			k2 += 1
	var any_moving := false
	for k in n:
		if moving[k] == 1:
			any_moving = true
			break
	if not any_moving:
		first_k = 0
		last_k = -1
		final_hold = (t[n - 1] - t[0]) + end_gap
		return
	for r: Array in runs:
		var a3: int = r[0]
		var b3: int = r[1]
		if a3 == 0:
			first_k = b3 + 1
			lead_hold = t[b3] - t[0] + float(WIN) * dt
		elif b3 == n - 1:
			last_k = a3 - 1
			final_hold = (t[n - 1] - t[a3]) + float(WIN) * dt
		else:
			stops.append({"k0": a3, "k1": b3, "dur": float(b3 - a3 + 2 * WIN) * dt})
	# Include both the clipped tip and the gap from the last event to release.
	# Settling a slower drift uses this same gap, exactly once.
	final_hold += end_gap
	_settle_end(end_gap)


## The hold at the end as a real hand keeps it. A hand told to hold still drifts, trembles and slips; none of that ends
## the hold. Walking back from the release, these belong to it:
##   a movement inside casting.hold_box_frac x the height (a tremble, a mouse that settles),
##   a drift slower than casting.hold_drift_frac_s (and than casting.pause_speed_rel x 2 of this stroke's own pace: a
##   slow, careful line is not a drift),
##   one slip: at most casting.hold_slip_frac x the height and casting.hold_slip_max_s long, after a rest of
##   casting.hold_slip_still_s and before another one or the release (the button's own jerk).
## Each of them only while it is under half the shortest flick this drawing could have (ending.tail_min_frac x the size
## of what was drawn before it): a small deliberate flick after a stop stays a flick. Interior stops are not touched.
func _settle_end(end_gap: float) -> void:
	if last_k < first_k:
		return
	var n := p.size()
	var lim := maxf(pause_speed, minf(Tuning.f("casting.hold_drift_frac_s"), 2.0 * pause_rel * _pace))
	var still_s := Tuning.f("casting.hold_slip_still_s")
	var start := last_k + 1       # the first sample of the hold
	var slipped := false
	var rest := end_gap # how long the pen has rested after sample k
	var k := n - 1
	while true:
		# a rest, backwards
		var b := k
		while k > first_k and (moving[k] == 0 or v[k] < lim):
			k -= 1
		if k <= first_k:
			break
		if k < b:
			start = mini(start, k + 1)
			rest += float(b - k + 2 * WIN) * dt
		# the movement before it
		var mb := k
		while k > first_k and moving[k] == 1 and v[k] >= lim:
			k -= 1
		if k <= first_k:
			break
		var ma := k + 1
		# the rest before that
		var j := k
		while j > first_k and (moving[j] == 0 or v[j] < lim):
			j -= 1
		var before := float(k - j + 2 * WIN) * dt
		var ext := _extent(maxi(ma - 1, 0), mini(mb + 1, n - 1))
		var dur := float(mb - ma + 1 - 2 * WIN) * dt
		var most := 0.5 * Tuning.f("ending.tail_min_frac") * _extent(_part_start(j), j)
		if ext > most:
			break
		if ext > Tuning.f("casting.hold_box_frac") * h:
			if slipped or ext > Tuning.f("casting.hold_slip_frac") * h or dur > Tuning.f("casting.hold_slip_max_s") + 1e-6 \
					or before < still_s or (mb < n - 1 and rest < still_s):
				break
			slipped = true
		start = mini(start, ma)
		rest = 0.0
	if start > last_k or start <= first_k:
		return
	last_k = start - 1
	final_hold = (t[n - 1] - t[start]) + float(WIN) * dt + end_gap
	for q in range(start, n):
		moving[q] = 0
	while not stops.is_empty() and int((stops[stops.size() - 1] as Dictionary)["k1"]) >= last_k:
		stops.pop_back()


## Where the part drawn up to sample k starts: after the last stop of a comma's length before it.
func _part_start(k: int) -> int:
	var a := first_k
	for st: Dictionary in stops:
		if int(st["k1"]) < k and float(st["dur"]) >= Tuning.f("casting.comma_pause_s"):
			a = int(st["k1"]) + 1
	return a


## The diagonal of the box around samples [a, b], px.
func _extent(a: int, b: int) -> float:
	var mn := p[a]
	var mx := p[a]
	for q in range(a + 1, b + 1):
		mn = Vector2(minf(mn.x, p[q].x), minf(mn.y, p[q].y))
		mx = Vector2(maxf(mx.x, p[q].x), maxf(mx.y, p[q].y))
	return (mx - mn).length()


## Moving runs that stay inside a box of casting.twitch_max_frac x the height (together with the still sample next to
## them) are reclassified as stopped. A run that starts the stroke (the first move) is kept unless the stroke never
## moves farther, and runs that join two real movements without a stop on either side are not twitches.
func _absorb_twitches() -> void:
	var n := moving.size()
	var lim := twitch_frac * h
	if lim <= 0.0:
		return
	var k := 0
	while k < n:
		if moving[k] == 0:
			k += 1
			continue
		var a := k
		while k < n and moving[k] == 1:
			k += 1
		var b := k - 1
		var still_before := a > 0
		var still_after := b < n - 1
		if not still_before and not still_after:
			continue
		if not still_before:
			continue   # the stroke's first movement: the lead hold is not a stop, nothing to merge
		var mn := p[a - 1]
		var mx := p[a - 1]
		for j in range(a, mini(n, b + 2)):
			mn = Vector2(minf(mn.x, p[j].x), minf(mn.y, p[j].y))
			mx = Vector2(maxf(mx.x, p[j].x), maxf(mx.y, p[j].y))
		if (mx - mn).length() <= lim:
			for j in range(a, b + 1):
				moving[j] = 0


## The moving samples of [k0, k1]: {pts, ts, vs, ks, cum (arc length px), len}. Kept per range: the recognizer asks
## for the same range several times; callers must not change the arrays.
func path(k0: int, k1: int) -> Dictionary:
	var key := k0 * 1048576 + k1
	if _paths.has(key):
		return _paths[key]
	var pts := PackedVector2Array()
	var ts := PackedFloat32Array()
	var vs := PackedFloat32Array()
	var ks := PackedInt32Array()
	var cum := PackedFloat32Array()
	var acc := 0.0
	for k in range(maxi(0, k0), mini(p.size() - 1, k1) + 1):
		if moving[k] == 0 and not (k == k0 or k == k1):
			continue
		if pts.size() > 0:
			acc += p[k].distance_to(pts[pts.size() - 1])
		pts.append(p[k])
		ts.append(t[k])
		vs.append(v[k])
		ks.append(k)
		cum.append(acc)
	var out := {"pts": pts, "ts": ts, "vs": vs, "ks": ks, "cum": cum, "len": acc}
	_paths[key] = out
	return out


## Mean speed over the moving samples of [k0, k1], screen heights per second.
func mean_speed(k0: int, k1: int) -> float:
	var length := 0.0
	var count := 0
	for k in range(maxi(1, k0), mini(p.size() - 1, k1) + 1):
		if moving[k] == 1:
			length += p[k].distance_to(p[k - 1])
			count += 1
	return (length / h) / (float(count) * dt) if count > 0 else 0.0


## Jitter of the moving pen: RMS distance of each sample from the mean of its +-2 neighbours, as a fraction of `scale`
## (the glyph's bbox diagonal). A plotter or macro draws ~0; a mouse hand ~0.002..0.01; a broken arm more.
func tremor_of(k0: int, k1: int, scale_px: float) -> float:
	var s := 0.0
	var c := 0
	for k in range(maxi(2, k0), mini(p.size() - 3, k1) + 1):
		if moving[k] == 0:
			continue
		var avg := (p[k - 2] + p[k - 1] + p[k + 1] + p[k + 2]) * 0.25
		s += p[k].distance_squared_to(avg)
		c += 1
	return sqrt(s / float(c)) / maxf(scale_px, 1.0) if c > 0 else 0.0


## Interior stops whose samples lie inside [k0, k1].
func stops_in(k0: int, k1: int) -> Array:
	var out: Array = []
	for st: Dictionary in stops:
		if int(st["k0"]) > k0 and int(st["k1"]) < k1:
			out.append(st)
	return out
