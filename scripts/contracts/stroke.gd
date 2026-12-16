class_name Stroke
extends RefCounted
## CONTRACT: one wand stroke, as drawn (press, draw, release). Screen space, pixels, y grows downward.
## Produced by the input layer (mouse/gamepad) and by bots (bots draw through the same recognizer: "הבוט מצייר כמו שחקן").
## Consumed by Recognizer.recognize(stroke) -> RecognitionResult. Sent over the net as to_net() (~64 points, ~200 bytes).
## Changing this file is a contract change: only through Claude (docs/DESIGN.md, "חוזים לפני קוד").

enum Hand { LEFT = 0, RIGHT = 1 }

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


## Compressed form for the wire: up to n points resampled by time, quantized to 1/4096 of the screen height, times in ms.
func to_net(n: int = 64) -> Dictionary:
	var idx: Array[int] = []
	var count := points.size()
	if count <= n:
		for k in count:
			idx.append(k)
	else:
		for k in n:
			idx.append(int(round(float(k) * float(count - 1) / float(n - 1))))
	var q := PackedInt32Array()
	var h := screen_height()
	for k in idx:
		q.append(int(round(points[k].x / h * 4096.0)))
		q.append(int(round(points[k].y / h * 4096.0)))
		q.append(int(round(times[k] * 1000.0)))
	return {"q": q, "w": screen_size.x / h, "c": [crosshair.x / h, crosshair.y / h], "b": [caster_screen.x / h, caster_screen.y / h],
		"hand": hand, "dom": dominant_hand, "rel": int(round(released_at * 1000.0))}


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
