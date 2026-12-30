extends RefCounted
## How one person of the academy moves (docs/tech/academy_people.md, "Moving"). It is told nothing about walking: it sees how
## far the person was moved and plants the feet to match, so nobody ever slides. Over that lie the breath, the weight going
## from leg to leg, what the hands were asked to do, and small habits of everyone's own. Angles only: the shader bends the mesh.
const STANCE := 0.6                  # the share of a stride a foot is on the floor
const LEGS := [1.0, -1.0]
## Habits: name -> seconds. What each does is in _habit().
const HABITS := {"page": 2.2, "chin": 4.2, "look": 3.6, "nod": 1.6, "stretch": 3.4, "talk": 4.6, "laugh": 2.0, "hip": 5.0, "note": 3.8, "sky": 3.4}
const AT_BOOK := ["page", "chin", "look", "nod", "page", "note", "stretch"]
const IN_TALK := ["talk", "nod", "laugh", "chin", "hip", "look", "talk"]

static var still := false            # reduced motion: feet and hands do their work, the habits rest

var who: AcademyPerson
var seed_ := 0.0
var habits: Array = AT_BOOK
var carry := 0.0                     # 0 both hands at the book, 1 the arms hang and swing
var pace := 0.0                      # m/s, as it was moved
var amount := 0.0                    # 0 standing, 1 walking
var phase := 0.0                     # strides
var habit := ""
var habit_t := 0.0
var asked := [Vector3.ZERO, Vector3.ZERO]      # the free arm as the scene wants it (upper, fore), ZERO: nothing asked
var _t := 0.0
var _next := 0.0
var _n := 0
var _last := Vector3.INF
var _yaw := 0.0
var _turn := 0.0
var _q := [[Quaternion.IDENTITY, Quaternion.IDENTITY], [Quaternion.IDENTITY, Quaternion.IDENTITY]]
var _spine := Vector3.ZERO           # pitch, yaw, roll of the back over the hips
var _lean := 0.0


func _init(p: AcademyPerson, s: float) -> void:
	who = p
	seed_ = s
	_t = s * 37.0
	_next = _t + 1.0 + 5.0 * s


## One of their habits now, unless they are in the middle of one.
func play(id: String) -> void:
	if habit == "":
		habit = id
		habit_t = 0.0


func tick(dt: float) -> void:
	if dt <= 0.0:
		return
	_t += dt
	var tall: float = who.tall
	var at := who.position
	var yaw := who.rotation.y
	if not _last.is_finite() or _last.distance_to(at) > 1.0:
		_last = at
		_yaw = yaw
	var went := Vector2(at.x - _last.x, at.z - _last.z).length()
	var turned := absf(angle_difference(_yaw, yaw))
	_last = at
	pace = lerpf(pace, went / dt, 1.0 - exp(-10.0 * dt))
	_turn = lerpf(_turn, turned / dt, 1.0 - exp(-8.0 * dt))
	_yaw = yaw
	var stepping := clampf(pace / 0.55, 0.0, 1.0)
	var pivot := clampf(_turn / 1.4, 0.0, 1.0) * (1.0 - stepping)
	amount = move_toward(amount, maxf(stepping, pivot), dt * 4.0)
	# A stride covers what the planted foot goes back under him: the two always agree.
	var half := lerpf(0.09, 0.31, clampf(pace / 1.15, 0.0, 1.0)) * tall
	phase = fposmod(phase + went * STANCE / (2.0 * half) + pivot * dt * 0.95, 1.0)
	carry = move_toward(carry, stepping, dt * 2.0)
	var c := cos(TAU * phase)
	var breath := sin(_t * (1.35 + 0.3 * seed_))
	var weight := 0.0 if amount > 0.3 else sin(_t * 0.31 + seed_ * 9.0) + 0.5 * sin(_t * 0.17 + seed_ * 23.0)
	weight = clampf(weight * 1.6, -1.0, 1.0)
	var spine := Vector3(0.012 * breath + 0.055 * stepping, 0.15 * c * amount * stepping, 0.0)
	spine.z = -0.045 * weight + 0.018 * sin(TAU * (phase - STANCE * 0.5)) * amount
	# The arms: at the book, hanging with the opposite leg's swing, or as asked.
	var arms := [who.rest(0), who.rest(1)]
	var swing := 0.42 * stepping * c
	var hang := [_hang(0, swing), _hang(1, -swing)]
	for i in 2:
		for j in 2:
			var k: float = carry * (1.0 if i == 0 else 0.45)          # (the other hand keeps the book at his side)
			arms[i][j] = (arms[i][j] as Vector3).slerp(hang[i][j], k)
	arms[0][1] = (arms[0][1] as Vector3).rotated(Vector3.RIGHT, 0.03 * breath)
	arms[1][1] = (arms[1][1] as Vector3).rotated(Vector3.RIGHT, 0.03 * sin(_t * 1.1 + seed_ * 5.0))
	spine = _habit(dt, arms, spine)
	if asked[0] != Vector3.ZERO:
		arms[0] = asked
		spine.y -= 0.12 * clampf((asked[0] as Vector3).y + 0.4, 0.0, 1.0)
	var ease := 1.0 - exp(-9.0 * dt)
	_spine = _spine.lerp(spine, ease)
	_lean = lerpf(_lean, weight * (1.0 - amount), 1.0 - exp(-2.5 * dt))
	for i in 2:
		_aim(i, arms[i][0], arms[i][1], ease)
	_send(half, breath)


## Everything at once where it is going, for a still picture or a test.
func settle() -> void:
	for i in 2:
		var want: Array = asked if i == 0 and asked[0] != Vector3.ZERO else who.rest(i)
		_aim(i, want[0], want[1], 1.0)
	_send(0.2, 0.0)


func _aim(i: int, upper: Vector3, fore: Vector3, k: float) -> void:
	var rest := who.rest(i)
	var a := Quaternion(rest[0], upper.normalized())
	var b := Quaternion(rest[1], (a.inverse() * fore.normalized()).normalized())
	_q[i][0] = (_q[i][0] as Quaternion).slerp(a, k)
	_q[i][1] = (_q[i][1] as Quaternion).slerp(b, k)


func _send(half: float, breath: float) -> void:
	who.pose_arm(0, _q[0][0], _q[0][1])
	who.pose_arm(1, _q[1][0], _q[1][1])
	who.pose_body(Vector4(phase, amount, half, breath), Vector4(_spine.x, _spine.y, _spine.z, _lean))


## An arm hanging, `swing` forward of straight down (rad).
func _hang(i: int, swing: float) -> Array:
	var out: float = LEGS[i] * 0.2
	return [Vector3(out, -1.0, 0.02).rotated(Vector3.RIGHT, -swing).normalized(),
		Vector3(-0.1 * LEGS[i], -1.0, 0.2).rotated(Vector3.RIGHT, -swing * 1.15 - 0.1 * absf(swing)).normalized()]


## Where a hand is now, in the person's own space.
func hand(i: int) -> Vector3:
	var s: Vector3 = who.shoulder if i == 0 else who.shoulder2
	var e: Vector3 = who.elbow if i == 0 else who.elbow2
	var w: Vector3 = who.wrist if i == 0 else who.wrist2
	return bent(s + (_q[i][0] as Quaternion) * (e - s + (_q[i][1] as Quaternion) * (w - e)), 1.0)


## A point that goes with the back (`k`: how far up the back it hangs), as the shader bends it.
func bent(p: Vector3, k: float) -> Vector3:
	var hip := Vector3(0.0, 0.95 * who.tall, 0.0)
	return hip + Quaternion.from_euler(_spine * k) * (p - hip) + Vector3(_lean * 0.035 * who.tall, 0.0, 0.0)


## The small things people do. Changes the arms in place and returns the back.
func _habit(dt: float, arms: Array, spine: Vector3) -> Vector3:
	if habit == "":
		if _t > _next and amount < 0.05 and not still:
			habit = habits[(_n * 3 + int(seed_ * 7.0)) % habits.size()]
			habit_t = 0.0
			_n += 1
		who.glance = who.glance.lerp(Vector2.ZERO, 1.0 - exp(-4.0 * dt))
		return spine
	habit_t += dt
	var long: float = HABITS[habit]
	if habit_t >= long or amount > 0.5 or still:
		habit = ""
		_next = _t + 2.5 + 7.0 * fposmod(seed_ * 7.3 + _n * 0.618, 1.0)
		return spine
	var t := habit_t
	var k := smoothstep(0.0, 0.5, minf(t, long - t))
	var glance := Vector2.ZERO
	match habit:
		"page":                       # a hand over the page, and across
			var over := smoothstep(0.5, 1.3, t)
			_mix(arms, 0, Vector3(0.28, -0.86, 0.42), Vector3(lerpf(0.05, -0.85, over), 0.3 + 0.25 * sin(PI * over), 0.6), k)
			glance = Vector2(-0.12 + 0.24 * over, 0.05)
		"chin":
			_mix(arms, 0, Vector3(0.12, -0.72, 0.68), Vector3(-0.55, 0.82, 0.05), k)
			glance = Vector2(0.3 * sin(t * 0.9), -0.12)
			spine.z += 0.05 * k
		"look":
			glance = Vector2(0.75 * sin(TAU * t / long), -0.08)
			spine.y += 0.22 * k * sin(TAU * t / long)
		"nod":
			glance = Vector2(0.0, 0.17 * maxf(0.0, sin(TAU * t / 0.8)))
		"stretch":                    # both arms up, the back arched, and down
			var up := k * k
			_mix(arms, 0, Vector3(0.5, 0.82, 0.05), Vector3(-0.32, 0.94, -0.1), up)
			_mix(arms, 1, Vector3(-0.55, 0.8, 0.05), Vector3(0.36, 0.92, -0.1), up)
			spine.x -= 0.17 * up
			glance = Vector2(0.0, -0.3)
		"talk":                       # both hands say it too
			var beat := sin(t * 4.3) + 0.5 * sin(t * 7.1 + 1.0)
			_mix(arms, 0, Vector3(0.36, -0.86, 0.3), Vector3(0.42 + 0.15 * beat, 0.18 + 0.24 * beat, 0.85), k)
			_mix(arms, 1, Vector3(-0.3, -0.9, 0.25), Vector3(-0.3 + 0.1 * beat, 0.1 - 0.18 * beat, 0.9), k * 0.8)
			glance = Vector2(0.14 * sin(t * 2.1), 0.07 * sin(t * 4.3))
			spine.x += 0.03 * k
		"laugh":
			spine.x += k * (-0.09 + 0.028 * sin(t * 21.0))
			glance = Vector2(0.0, -0.22)
		"hip":
			_mix(arms, 0, Vector3(0.74, -0.65, -0.16), Vector3(-0.8, -0.52, 0.3), k)
			spine.z -= 0.05 * k
		"note":                       # a quill on the page
			_mix(arms, 0, Vector3(0.24, -0.88, 0.4), Vector3(-0.55 + 0.06 * sin(t * 13.0) + 0.2 * smoothstep(0.6, 3.2, t), 0.22 + 0.04 * sin(t * 19.0), 0.8), k)
			spine.x += 0.05 * k
			glance = Vector2(0.0, 0.14)
		"sky":
			_mix(arms, 0, Vector3(0.3, 0.55, 0.78), Vector3(0.18, 0.7, 0.68), k)
			spine.x -= 0.1 * k
			glance = Vector2(0.25 * sin(t), -0.38)
	who.glance = who.glance.lerp(glance * k, 1.0 - exp(-8.0 * dt))
	return spine


func _mix(arms: Array, i: int, upper: Vector3, fore: Vector3, k: float) -> void:
	arms[i][0] = (arms[i][0] as Vector3).slerp(upper.normalized(), k)
	arms[i][1] = (arms[i][1] as Vector3).slerp(fore.normalized(), k)
