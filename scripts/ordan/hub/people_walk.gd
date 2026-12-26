extends RefCounted
## One of the academy's people going to and fro between two places (docs/tech/academy_people.md, "Walking"): along a way that
## feet can go (hub_walk.gd) and round its corners, at a pace of their own, slowing down before they stop, turning on the spot,
## and resting a while at each end. They keep to the right, wait for whoever stands in the way, and after a moment turn back.
const Walk := preload("res://scripts/ordan/hub/hub_walk.gd")
const RIGHT := 0.26                  # they pass each other on this side of the way (m)
const BODY := 0.27                   # and only where so much floor is left beside them
const SPEED_UP := 1.5                # m/s2
const TURN := 3.2                    # rad/s
const ROOM := 1.15                   # someone nearer than this ahead: he stops (m)
const PATIENCE := 2.6                # and turns back after this long (s)

var at := Vector2.ZERO               # plan
var yaw := 0.0                       # the person's own turn
var speed := 0.0
var line := PackedVector2Array()
var resting := 0.0
var _walk: RefCounted
var _long := 0.0
var _s := 0.0
var _way := 1.0
var _pace := 1.0
var _rest := 6.0
var _wait := 0.0
var _n := 0


static func between(walk: RefCounted, a: Vector2, b: Vector2, own: float) -> RefCounted:
	var w: RefCounted = load("res://scripts/ordan/hub/people_walk.gd").new()
	var way: PackedVector2Array = walk.route(a, b) if walk != null else PackedVector2Array()
	w.line = _rounded(way if way.size() > 1 else PackedVector2Array([a, a]))
	w._walk = walk
	w._long = Walk.length(w.line)
	w._pace = 0.82 + 0.42 * own
	w._rest = 4.0 + 6.0 * fposmod(own * 5.7, 1.0)
	w._s = w._long * fposmod(own * 3.1, 1.0)
	w._way = 1.0 if fposmod(own * 11.3, 1.0) < 0.5 else -1.0
	w.at = w._place(w._s)
	w.yaw = w._heading()
	return w


## Corners cut twice: nobody turns on a point in the middle of a walk.
static func _rounded(way: PackedVector2Array) -> PackedVector2Array:
	for turn in 2:
		var out := PackedVector2Array([way[0]])
		for i in way.size() - 1:
			var leg := way[i].distance_to(way[i + 1])
			var cut := minf(0.25, 0.5 / maxf(leg, 0.01))
			if i > 0:
				out.append(way[i].lerp(way[i + 1], cut))
			if i < way.size() - 2:
				out.append(way[i + 1].lerp(way[i], cut))
		out.append(way[-1])
		way = out
	return way


func _on(s: float) -> Vector2:
	for i in line.size() - 1:
		var leg := line[i].distance_to(line[i + 1])
		if s <= leg or i == line.size() - 2:
			return line[i].lerp(line[i + 1], clampf(s / maxf(leg, 0.001), 0.0, 1.0))
		s -= leg
	return line[0]


func _dir(s: float) -> Vector2:
	var d := _on(minf(s + 0.3, _long)) - _on(maxf(s - 0.3, 0.0))
	return d.normalized() * _way if d.length_squared() > 1e-6 else Vector2.DOWN


func _place(s: float) -> Vector2:
	# (right of the way he goes; at the ends he comes to the middle, where he turns)
	var ends := smoothstep(0.0, 1.6, minf(s, _long - s))
	var side := -_dir(s).orthogonal() * RIGHT * ends
	var mid := _on(s)
	for k: float in [1.0, 0.5]:          # less of it beside a lamp post or a wall
		if _fits(mid + side * k):
			return mid + side * k
	return mid


func _fits(p: Vector2) -> bool:
	if _walk == null:
		return true
	for off: Vector2 in [Vector2(BODY, 0), Vector2(-BODY, 0), Vector2(0, BODY), Vector2(0, -BODY)]:
		if not _walk.floor_at(_walk.cell(p + off)):
			return false
	return true


func _heading() -> float:
	var d := _dir(_s)
	return atan2(d.x, -d.y)


func tick(dt: float, others: Array[Vector2]) -> void:
	if _long < 0.5 or dt <= 0.0:
		return
	resting = maxf(0.0, resting - dt)
	var facing := _heading()
	var off := absf(angle_difference(yaw, facing))
	var left := _long - _s if _way > 0.0 else _s
	var ahead := Vector2(sin(yaw), -cos(yaw))
	var blocked := false
	for o in others:
		var to := o - at
		var gap := to.length()
		if gap > 0.01 and gap < ROOM and to.dot(ahead) > gap * 0.45:
			blocked = true
			break
	_wait = _wait + dt if blocked else 0.0
	if _wait > PATIENCE:
		_wait = 0.0
		_way = -_way
		return
	var want := _pace
	if resting > 0.0 or blocked or off > 0.9:
		want = 0.0
	want = minf(want, sqrt(2.0 * SPEED_UP * maxf(left - 0.02, 0.0)))
	speed = move_toward(speed, want, dt * SPEED_UP * (2.5 if want < speed else 1.0))
	_s = clampf(_s + _way * speed * dt, 0.0, _long)
	if resting <= 0.0:
		yaw = rotate_toward(yaw, facing, TURN * dt * clampf(off * 2.0, 0.15, 1.0))
	if left < 0.06 and resting <= 0.0 and speed < 0.35:
		_n += 1
		_way = -_way
		resting = _rest * (0.7 + 0.6 * fposmod(_n * 0.618 + _pace * 7.0, 1.0))
		speed = 0.0
	# He changes sides of the way in a few steps, never at once.
	at = at.move_toward(_place(_s), (speed + 0.35) * dt)
