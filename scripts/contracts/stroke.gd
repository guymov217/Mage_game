class_name Stroke
extends RefCounted
## CONTRACT: one wand stroke, as drawn (press, draw, release). Screen space, pixels, y grows downward.
## Produced by the input layer (mouse/gamepad) and by bots (bots draw through the same recognizer: "הבוט מצייר כמו שחקן").
## Consumed by Recognizer.recognize(stroke) -> RecognitionResult. Sent over the net as to_net() (~64 points, ~200 bytes).
## Changing this file is a contract change: only through Claude (docs/DESIGN.md, "חוזים לפני קוד").

enum Hand { LEFT = 0, RIGHT = 1 }

## The wire form's sampling (net_samples). Part of the contract: both sides must sample alike (Net.PROTOCOL).
const NET_STILL_S := 0.12          ## a rest: this long inside casting.twitch_max_frac

var points: PackedVector2Array = PackedVector2Array()   ## pen positions in screen pixels
var times: PackedFloat32Array = PackedFloat32Array()     ## seconds since the press, one per point, non-decreasing
var screen_size: Vector2 = Vector2(1600, 900)            ## the viewport at the time (sizes are fractions of its height)
var crosshair: Vector2 = Vector2(800, 450)               ## where the crosshair was (screen centre)
var caster_screen: Vector2 = Vector2(800, 760)           ## where the caster's body is on screen (the Imbue hook turns toward it)
var hand: int = Hand.RIGHT
var dominant_hand: int = Hand.RIGHT
var released_at: float = -1.0                            ## seconds since the press when the button came up (>= last time; the gap is a hold)


func add(p: Vector2, t: float) -> void:
	points.append(p)
	times.append(t)


func size() -> int:
	return points.size()


func duration() -> float:
	if released_at >= 0.0:
		return released_at
	return times[times.size() - 1] if times.size() > 0 else 0.0


## The hold between the last movement and the release (the Beam / charge-at-end window).
func end_hold() -> float:
	if times.is_empty() or released_at < 0.0:
		return 0.0
	return maxf(0.0, released_at - times[times.size() - 1])


func screen_height() -> float:
	return maxf(1.0, screen_size.y)


## Compressed form for the wire: up to n points (net_samples), quantized to 1/4096 of the screen height, times in ms.
func to_net(n: int = 64) -> Dictionary:
	var idx := net_samples(n)
	var q := PackedInt32Array()
	var h := screen_height()
	for k in idx:
		q.append(int(round(points[k].x / h * 4096.0)))
		q.append(int(round(points[k].y / h * 4096.0)))
		q.append(int(round(times[k] * 1000.0)))
	return {"q": q, "w": screen_size.x / h, "c": [crosshair.x / h, crosshair.y / h], "b": [caster_screen.x / h, caster_screen.y / h],
		"hand": hand, "dom": dominant_hand, "rel": int(round(released_at * 1000.0))}


## The samples the wire keeps. A mouse reports as often as the hand moves it, a resting hand's tremor included, so keeping
## every k-th sample spends the points on the rest and drops the flick just before it. Kept instead:
##   the first and the last sample; the two ends of every still run (inside casting.twitch_max_frac for NET_STILL_S) and
##   of every gap in the reports as long as that: a pause keeps its length and nothing else;
##   the rest spread evenly over the reports of the moving hand (even by length was tried: it leaves a slow corner so
##   sparse in time that the reader takes it for a pause).
## A stroke that already fits is kept whole, so the wire form of a wire form is itself (client and host read the same).
func net_samples(n: int = 64) -> PackedInt32Array:
	var count := points.size()
	var out := PackedInt32Array()
	if count <= n:
		for k in count:
			out.append(k)
		return out
	var lim := Tuning.f("casting.twitch_max_frac") * screen_height()
	var still := PackedByteArray()     # still[k]: from sample k to k + 1 the pen rests
	still.resize(count)
	var ends: Array = []               # [duration, k0, k1] of every rest
	var i := 0
	while i < count - 1:
		var mn := points[i]
		var mx := points[i]
		var j := i
		while j < count - 1:
			var p := points[j + 1]
			var a := Vector2(minf(mn.x, p.x), minf(mn.y, p.y))
			var b := Vector2(maxf(mx.x, p.x), maxf(mx.y, p.y))
			if (b - a).length() > lim:
				break
			mn = a
			mx = b
			j += 1
		if j == i or times[j] - times[i] < NET_STILL_S:
			# not a rest; one long report gap that ends outside the box is one too (the pen moved at its end)
			if times[i + 1] - times[i] >= NET_STILL_S:
				ends.append([times[i + 1] - times[i], i, i + 1])
				still[i] = 1
			i += 1
			continue
		# the box also holds the last steps of the movement into the rest and the first ones out of it: the rest itself
		# is from the first to the last sample near its middle (weighed by time)
		var mid := Vector2.ZERO
		for k in range(i, j):
			mid += (points[k] + points[k + 1]) * 0.5 * (times[k + 1] - times[k])
		mid /= times[j] - times[i]
		var a0 := i
		while a0 < j and points[a0].distance_to(mid) > lim / 3.0:
			a0 += 1
		var b0 := j
		while b0 > a0 and points[b0].distance_to(mid) > lim / 3.0:
			b0 -= 1
		ends.append([times[b0] - times[a0], a0, b0])
		for k in range(a0, b0):
			still[k] = 1
		i = j
	# the longest rests first, should a stroke have more of them than the wire has room for
	ends.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var keep := PackedByteArray()
	keep.resize(count)
	var room := n
	for e: Array in ends:
		if room - 2 < n / 2:
			break
		for k: int in [e[1], e[2]]:
			room -= 1 - keep[k]
			keep[k] = 1
	# the moving line (the insides of the rests left out): one report in every so many, its first and last included
	var line := PackedInt32Array()
	for k in count:
		if keep[k] == 0 and (k == 0 or k == count - 1 or still[k] == 0 or still[k - 1] == 0):
			line.append(k)
	room = mini(room, line.size())
	for k in room:
		keep[line[int(round(float(k) * float(line.size() - 1) / float(maxi(room - 1, 1))))]] = 1
	for k in count:
		if keep[k] == 1:
			out.append(k)
	return out


static func from_net(d: Dictionary, height: float = 900.0) -> Stroke:
	var s := Stroke.new()
	var q: PackedInt32Array = PackedInt32Array(d.get("q", []))
	s.screen_size = Vector2(float(d.get("w", 16.0 / 9.0)) * height, height)
	var c: Array = d.get("c", [0.0, 0.0])
	var b: Array = d.get("b", [0.0, 0.0])
	s.crosshair = Vector2(float(c[0]), float(c[1])) * height
	s.caster_screen = Vector2(float(b[0]), float(b[1])) * height
	s.hand = int(d.get("hand", Hand.RIGHT))
	s.dominant_hand = int(d.get("dom", Hand.RIGHT))
	s.released_at = float(d.get("rel", -1000)) / 1000.0
	var k := 0
	while k + 2 < q.size():
		s.add(Vector2(q[k], q[k + 1]) / 4096.0 * height, float(q[k + 2]) / 1000.0)
		k += 3
	return s


func to_dict() -> Dictionary:
	var pts: Array = []
	for k in points.size():
		pts.append([snappedf(points[k].x, 0.01), snappedf(points[k].y, 0.01), snappedf(times[k], 0.0001)])
	return {"points": pts, "screen": [screen_size.x, screen_size.y], "crosshair": [crosshair.x, crosshair.y],
		"caster": [caster_screen.x, caster_screen.y], "hand": hand, "dominant": dominant_hand, "released_at": released_at}


static func from_dict(d: Dictionary) -> Stroke:
	var s := Stroke.new()
	var sc: Array = d.get("screen", [1600, 900])
	s.screen_size = Vector2(float(sc[0]), float(sc[1]))
	var c: Array = d.get("crosshair", [s.screen_size.x * 0.5, s.screen_size.y * 0.5])
	s.crosshair = Vector2(float(c[0]), float(c[1]))
	var b: Array = d.get("caster", [s.screen_size.x * 0.5, s.screen_size.y * 0.85])
	s.caster_screen = Vector2(float(b[0]), float(b[1]))
	s.hand = int(d.get("hand", Hand.RIGHT))
	s.dominant_hand = int(d.get("dominant", Hand.RIGHT))
	s.released_at = float(d.get("released_at", -1.0))
	for p: Array in d.get("points", []):
		s.add(Vector2(float(p[0]), float(p[1])), float(p[2]))
	return s
