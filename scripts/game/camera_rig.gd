class_name CameraRig
extends Camera3D
## Third-person camera behind the fighter, turning with the mouse look (game.js updateCamera).

var pos := Vector3(0, 3, -9)   # where it wants to be (eased toward its place behind him)
var eye := pos                  # where it is: that, kept clear of the walls
var look := Vector3(0, 1, 0)
var jolt_v := Vector3.ZERO      # the view knocked aside by a blow taken, settling back
const FOV := 59.0                 # the view's height, degrees (it was 65)
const FOV_AIM := 46.0             # aiming a throw or a shot (it was 50)

## How far out from the middle of the arena the camera may stand (m): a hand's width inside its wall.
const WALL_IN := Arena.RADIUS - 0.25

## A blow taken jolts the view along `dir`, `k` 0..1 how hard (a few centimetres at most).
func jolt(dir: Vector3, k: float) -> void:
	var d := Vector3(dir.x, dir.y * 0.4, dir.z)
	if d.length() > 0.001:
		jolt_v += d.normalized() * 0.07 * clampf(k, 0.0, 1.0)

func _ready() -> void:
	# Moved every frame, after the bodies' interpolated positions: not by the physics.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fov = FOV
	near = 0.05
	current = true
	global_position = pos

## How far to turn so that the span [lo, hi] (angles from the middle of the view) lies within
## ±lim: nothing while it does, the least turn when it does not, its middle when it is too wide.
static func _shift(lo: float, hi: float, lim: float) -> float:
	if hi - lo > 2.0 * lim:
		return (lo + hi) * 0.5
	if hi > lim:
		return hi - lim
	if lo < -lim:
		return lo + lim
	return 0.0

## The camera kept on the fighter's side of the arena wall (and of the yard's walls and props):
## backed against the wall, it comes in toward him only as far as the wall makes it, at once,
## and lets out again slowly; what it gives up behind him it takes in height, rising over his
## head to look down past it (pulled in on the line to him it sat in the back of his head).
## (It used to be pulled in to the wall and then eased on from there toward the place behind
## the wall, through it and back every other frame: a quarter-metre shake.)
var wall_k := 1.0   # how much of its reach back from him the walls leave it (1: all of it)
func _clear_of_walls(from: Vector3, to: Vector3, S: float, dt: float) -> Vector3:
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	var k := _clear_k(from, from + flat)
	wall_k = k if k < wall_k else move_toward(wall_k, k, dt * 1.5)
	var e := from + flat * wall_k + Vector3(0.0, to.y - from.y + (1.0 - wall_k) * 1.1 * S, 0.0)
	# Nothing over him either (a beam, a stall's roof in the yard): there it stops short.
	return from + (e - from) * _clear_k(from, e)

## How far along from `from` to `to` the camera may go before the first wall, a hand's width
## short of it so the near plane never cuts into it (0..1).
func _clear_k(from: Vector3, to: Vector3) -> float:
	var len := from.distance_to(to)
	if not is_inside_tree() or len < 1e-4:
		return 1.0
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, VoxelPart.LAYER_WORLD))
	if hit.is_empty():
		return 1.0
	return clampf((from.distance_to(hit.position) - 0.25) / len, 0.02, 1.0)

## The camera's place `want` (behind the fighter at `base`) turned round him by `sp.x` and raised by `sp.y`.
static func _spot(base: Vector3, want: Vector3, sp: Vector2, S: float) -> Vector3:
	return base + Basis(Vector3.UP, sp.x) * (want - base) + Vector3(0, sp.y * S, 0)

## How much of the foe your own body hides from `eye`: his middle and head count one each, the
## spot just struck two (pts: middle, head, feet, then the blow and the blade's point, if any).
## Not the point of your own blade: it is at your own hand, behind your own arm half the time,
## and the camera bobbed up and down with every move of the weapon (user: it runs off as I aim).
static func _blocked(f, eye: Vector3, pts: Array, tip := -1) -> float:
	var n := 0.0
	for i in pts.size():
		if i == 2 or i == tip:
			continue   # (the feet: the sand at his feet is no matter)
		var to: Vector3 = pts[i]
		for p in f.parts:
			if not p.severed and _hides(p, eye, to):
				n += 2.0 if i >= 3 else 1.0
				break
	return n

## Whether the part stands on the line from `eye` to `to` (the segment against its box, a slab
## test), short of the point itself.
static func _hides(p, eye: Vector3, to: Vector3) -> bool:
	return _hides_in(p.global_transform.affine_inverse(), p.half_ext * 1.1, eye, to)

## The same for a box given by its world-to-its-own transform and its half extents.
static func _hides_in(inv: Transform3D, e: Vector3, eye: Vector3, to: Vector3) -> bool:
	var a: Vector3 = inv * eye
	var d: Vector3 = inv * to - a
	var t0 := 0.0
	var t1 := 1.0
	for ax in 3:
		if absf(d[ax]) < 1e-6:
			if absf(a[ax]) > e[ax]:
				return false
		else:
			var ta := (-e[ax] - a[ax]) / d[ax]
			var tb := (e[ax] - a[ax]) / d[ax]
			t0 = maxf(t0, minf(ta, tb))
			t1 = minf(t1, maxf(ta, tb))
			if t0 > t1:
				return false
	return t1 < 0.97

## The camera in a fight (user: in every state the player must see where he hits the foe, in the third person and in a comfortable view, nothing silly). It is still the player's, turned by his
## mouse and by nothing else but a wall; only its place is let go a little. While a foe is within reach it sits a little further out over the shoulder it is on (`CLEAR_OUT`: about where it goes to
## aim a throw), where his own head and trunk screen less of the foe and of where blows land, and the character stands a little left of the middle of the picture with the foe in it; it goes there
## slowly, once, and stays while the fight does, and goes back when the foe is far off a good while (`_clear_scan`). Measured in bot duels (the view kept on the foe, ~100 blows a try): the blows
## in plain sight went from 43% (straight behind 0.0: the same camera) to 47, 53, 53, 58% at 0.1, 0.2, 0.3, 0.4 radians out; back across the other way 33%; a lift of a quarter of his height with it
## won one point in a hundred, so there is none. It once went by every move of the blade, round him and up and about (ORBIT), and ran off as he aimed: this is the one place, not the many.
const CLEAR_OUT := 0.35          # (radians round him, out along his shoulder)
const CLEAR_RATE := 1.5          # (of the way a second it goes to its place)
const CLEAR_LOOK := 0.1          # (s) between two looks
const CLEAR_REST := 1.5          # (s) a place is kept at least
const CLEAR_BACK := 1.0          # (s) the foe is far off before it goes back
const CLEAR_NEAR_IN := 3.6       # (body lengths) a foe nearer than this is one he is fighting
const CLEAR_NEAR_OUT := 5.2      # (and he is fought until he is further than this)
static var clear_on := true      # (the camera's place in a fight: this way unless the player has turned it off in Settings)
var clear_goal := Vector2.ZERO   # (turn out, up) it is going to
var _engaged := false            # a foe within reach
var _clear_ok := 0.0             # how long the foe has been far off
var _clear_hold := 0.0           # how long yet a place is kept

## One look at the fight: whether there is a foe within reach (and, once there is, until he is further off than `CLEAR_NEAR_OUT`), and so where the camera is to be.
func _clear_scan(base: Vector3, S: float, pts: Array) -> void:
	var mid: Vector3 = pts[0]
	var dist := Vector2(mid.x - base.x, mid.z - base.z).length()
	_engaged = dist < (CLEAR_NEAR_OUT if _engaged else CLEAR_NEAR_IN) * S
	if _engaged:
		_clear_ok = 0.0
		if clear_goal.x != CLEAR_OUT and _clear_hold <= 0.0:
			clear_goal = Vector2(CLEAR_OUT, 0.0)
			_clear_hold = CLEAR_REST
	elif clear_goal != Vector2.ZERO:
		_clear_ok += CLEAR_LOOK
		if _clear_ok >= CLEAR_BACK and _clear_hold <= 0.0:
			clear_goal = Vector2.ZERO
			_clear_hold = CLEAR_REST
			_clear_ok = 0.0
	else:
		_clear_ok = 0.0

## Your own body between the camera and the fight is seen through (user: my own body sometimes
## hides where my weapon lands on the foe), but only his head and his arms, the parts that come
## between the eye and the blow, and only as much as it takes: the trunk and the legs never (the
## whole man going see-through whenever the foe was low or on the sand, or near, was the trouble:
## user, sometimes the player turns transparent for no reason). Only what hides the foe's middle,
## his head or the spot just struck counts (not his feet, not your own blade's point, which is at
## your own hand); nothing below your own hips (a man on the sand, a beast's back: the line to it
## runs down past your own arms all the time); nothing when the camera is pressed into you (every
## line starts inside you then); and a part must be in the way two looks running (a fifth of a
## second) before it fades, so a swing passing through the line does not flicker it.
const SEE_THROUGH := 0.5
const FADES := ["head", "upperArmL", "upperArmR", "forearmL", "forearmR"]
var hiders := {}      # his parts on the line to the fight, two looks running
var seen := {}        # parts in the way at the last look (the first of two)
var faded := {}       # VoxelPart -> how far it is faded now
var fade_f = null     # whose parts those are

static func _hiders(f, eye: Vector3, pts: Array, tip := -1) -> Dictionary:
	var out := {}
	var hips: float = f.torso.global_position.y - 0.25 * float(f.S)
	var parts := []
	for n in FADES:
		var p = f.by_name.get(n)
		if p != null and is_instance_valid(p) and not p.severed:
			if _inside(p, eye):
				return {}
			parts.append(p)
	for i in pts.size():
		if i == 2 or i == tip or i > 3:
			continue
		var to: Vector3 = pts[i]
		if to.y < hips:
			continue
		for p in parts:
			if not out.has(p) and _hides(p, eye, to):
				out[p] = true
	return out

## Whether `eye` is in (or right up against) the part's box.
static func _inside(p, eye: Vector3) -> bool:
	var a: Vector3 = p.global_transform.affine_inverse() * eye
	var e: Vector3 = p.half_ext * 1.3
	return absf(a.x) < e.x and absf(a.y) < e.y and absf(a.z) < e.z

## The parts eased toward solid or seen through (quickly out of the way, slowly back).
func _fade(f, dt: float) -> void:
	if fade_f != f:
		_unfade()
		fade_f = f
	if f == null or not is_instance_valid(f):
		return
	for p in f.parts:
		if not is_instance_valid(p):
			continue
		var want := SEE_THROUGH if hiders.has(p) else 0.0
		var now := float(faded.get(p, 0.0))
		if now == want:
			continue
		now = move_toward(now, want, dt * (6.0 if want > now else 2.5))
		faded[p] = now
		p.set_see_through(now)
		var cap = f.joint_caps.get(p)
		if cap != null and is_instance_valid(cap):
			cap.transparency = now

## Every part solid again, and nothing in the way until the camera looks again (a kill cam).
func clear_fade() -> void:
	_unfade()
	hiders.clear()
	seen.clear()

## The parts faded so far solid again (a new fighter followed, the fight over).
func _unfade() -> void:
	for p in faded:
		if is_instance_valid(p):
			p.set_see_through(0.0)
			if fade_f != null and is_instance_valid(fade_f):
				var cap = fade_f.joint_caps.get(p)
				if cap != null and is_instance_valid(cap):
					cap.transparency = 0.0
	faded.clear()

## The menu's attract mode: a slow orbit around the action.
var orbit_a := 0.0
func orbit(center: Vector3, dt: float) -> void:
	orbit_a += dt * 0.09
	var want := center + Vector3(sin(orbit_a) * 6.5, 2.2, cos(orbit_a) * 6.5)
	pos = pos.lerp(want, minf(1.0, dt * 1.5))
	look = look.lerp(center + Vector3(0, 0.7, 0), minf(1.0, dt * 2.0))
	global_position = pos
	look_at(look, Vector3.UP)

## A spectator's view (a bout he is not in, a tournament's, a duel's): the camera keeps all of `points` (the fighters' middles) in the frame, from the side his mouse has turned it to
## (`yaw`, `pitch`), as far off as they are far apart, and never out past the arena's wall.
func watch(points: Array, yaw: float, pitch: float, dt: float) -> void:
	aim_k = move_toward(aim_k, 0.0, dt * 4.0)
	fov = lerpf(fov, FOV, minf(1.0, dt * 3.0))
	var c := Vector3(0, 0.9, 0)
	if not points.is_empty():
		c = Vector3.ZERO
		for p in points:
			c += p as Vector3
		c /= float(points.size())
	var spread := 0.0
	for p in points:
		spread = maxf(spread, Vector2((p as Vector3).x - c.x, (p as Vector3).z - c.z).length())
	var dist := clampf(5.0 + spread * 1.7, 5.0, 11.0)
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var rise := clampf(2.3 + dist * 0.3 - sin(pitch) * dist * 0.5, 1.0, dist * 0.95)
	var want := c - fwd * dist + Vector3(0, rise, 0)
	var kept := Arena.limit(want, Arena.RADIUS - WALL_IN)   # (a map's court is a rectangle: Arena.limit)
	want.x = kept.x
	want.z = kept.z
	pos = pos.lerp(want, minf(1.0, dt * 4.0))
	eye = pos
	look = look.lerp(c + Vector3(0, 0.8, 0), minf(1.0, dt * 6.0))
	_fade(null, dt)
	jolt_v = jolt_v.lerp(Vector3.ZERO, minf(1.0, dt * 14.0))
	global_position = eye + jolt_v
	if global_position.distance_to(look + jolt_v * 0.4) > 0.01:
		look_at(look + jolt_v * 0.4, Vector3.UP)

## While a throw is wound up the camera closes in over the right shoulder and narrows, so the
## mark sits under the crosshair and the arc is easy to judge.
var aim_k := 0.0
var shift := Vector2.ZERO   # (turn round him in radians, up in body heights): where the camera has gone to see past its own fighter
var scan_t := 0.0
## How fast the camera draws back as a foe comes close and forward as he goes (it drew back quicker
## once, and the view went in and out with every step he took while you aimed: user, it runs off).
const NEAR_RATE := 0.6
var near_k := 0.0    # 0..1: how far it has drawn back for a foe close in
var assist := Vector2.ZERO   # the turn (yaw, pitch) it adds to keep the foe in the frame
var base_y := NAN   # his height as the camera takes it: a stoop or a bob of the swing is let pass
var focus_s := -1.0  # how far ahead of him the view looks when turned round him (eased)
var reaim_k := 1.0   # how much the view is turned onto the place ahead of him (none while aiming)
## Over which shoulder it looks: 1 the right, -1 the left (a two-hander held from the left side:
## Match sets it); it goes across to the other in a moment, not at a jump.
var view_side := 1.0
var side_k := 1.0

## The look (yaw, pitch) that would have the view where it is now: given to the aim when a throw
## or a draw begins, so that the view, now along the aim, does not jump.
func view_angles() -> Vector2:
	var d := (look - eye).normalized()
	return Vector2(atan2(d.x, d.z), asin(clampf(d.y, -1.0, 1.0)) + 0.12 + 0.45 * (1.0 - wall_k))
func follow(f, yaw: float, pitch: float, dt: float, aiming := false, foe = null, tip := -1) -> void:
	aim_k = move_toward(aim_k, 1.0 if aiming else 0.0, dt * 4.0)
	# (A little narrower than it was: the gladiators a tenth bigger on the screen and clearer, not
	# too much, user. Drawn in nearer instead, his own head and arms came between the camera and
	# the foe more often, and were seen through.)
	fov = lerpf(FOV, FOV_AIM, aim_k)
	if f == null or not is_instance_valid(f):
		var a := Time.get_ticks_msec() / 1000.0 * 0.15
		pos = pos.lerp(Vector3(sin(a) * 9.0, 3.5, cos(a) * 9.0), minf(1.0, dt * 2.0))
		eye = pos
		look = look.lerp(Vector3(0, 1.0, 0), minf(1.0, dt * 2.0))
	else:
		var S: float = f.S
		var base: Vector3 = (f.torso if f.alive else f.head).get_global_transform_interpolated().origin
		# The camera rises and sinks with him slowly: he stoops to a low blow and comes up again a
		# moment later (the view bobbed with every one), but a fall or a jump it follows.
		if is_nan(base_y) or absf(base.y - base_y) > 1.2 * S:
			base_y = base.y
		# His own jump it lets go up without it, nearly: he is seen to leave the sand (followed up
		# as fast as ever, the view rose with him and the jump hardly showed, user: he can barely
		# jump). Coming down it follows as before.
		var jumping: bool = float(f.get("jump_t")) > 0.0 if f.get("jump_t") != null else false
		base_y = lerpf(base_y, base.y, minf(1.0, dt * (0.4 if jumping and base.y > base_y else 2.5)))
		base.y = base_y
		var fwd := Vector3(sin(yaw), 0, cos(yaw))
		var right := Vector3(-cos(yaw), 0, sin(yaw))
		# The foe: a point to keep clear of your own head (his middle), and all the points to keep
		# in the frame (his head, middle, feet, where you just struck him).
		var pts: Array = foe if foe is Array else ([foe] if foe is Vector3 else [])
		var fc = pts[0] if not pts.is_empty() else null
		var close := 0.0
		if fc is Vector3:
			var dh := Vector2((fc as Vector3).x - base.x, (fc as Vector3).z - base.z).length()
			close = clampf((3.2 * S - dh) / (2.2 * S), 0.0, 1.0) * (1.0 - aim_k)
		near_k = move_toward(near_k, close, dt * NEAR_RATE)
		var back := lerpf(2.6, 2.0, aim_k) * S * cos(pitch * 0.6) + 0.8 * S * near_k
		side_k = move_toward(side_k, view_side, dt * 2.5)
		var want := base + Vector3(0, lerpf(0.75, 0.95, aim_k) * S - sin(pitch) * 1.6 * S + 0.35 * S * near_k, 0) - fwd * back + right * lerpf(0.55, 1.05, aim_k) * S * side_k
		want.y = maxf(0.3, want.y)
		# While a foe is within reach it sits a little further out over its shoulder (`_clear_scan`:
		# his own head and trunk then screen less of where blows land); otherwise it goes where the
		# player turns it, and only a wall moves it besides.
		var side := 1.0 if view_side >= 0.0 else -1.0
		if clear_on and f.alive and not pts.is_empty() and aim_k < 0.5:
			scan_t -= dt
			_clear_hold = maxf(0.0, _clear_hold - dt)
			if scan_t <= 0.0:
				scan_t = CLEAR_LOOK
				_clear_scan(base, S, pts)
				var now_in := _hiders(f, eye, pts, tip)
				hiders = {}
				for p in now_in:
					if seen.has(p):
						hiders[p] = true
				seen = now_in
		else:
			hiders.clear()
			seen.clear()
			clear_goal = Vector2.ZERO
			_engaged = false
			_clear_ok = 0.0
		var go := clear_goal * (1.0 - aim_k)
		shift = shift.lerp(Vector2(go.x * side, go.y), minf(1.0, dt * CLEAR_RATE))
		want = _spot(base, want, shift, S)
		pos = pos.lerp(want, minf(1.0, dt * 10.0))
		eye = _clear_of_walls(base + Vector3(0, 0.5 * S, 0), pos, S, dt)
		# Never out past the arena's wall: down at its foot, his chest a hand's width from it, the
		# way out to the camera started there and ended a finger past the wall, the fight seen
		# from outside it.
		var kept_eye := Arena.limit(eye, Arena.RADIUS - WALL_IN)
		eye.x = kept_eye.x
		eye.z = kept_eye.z
		# The view looks where the mouse points: all the way down at the sand at your feet,
		# or up at the stands (it used to look at a point two strides ahead, and looking down
		# hardly tilted it).
		# (Risen over his head off a wall at his back, it looks down past him a little more.)
		var vp := clampf(pitch - 0.12 - 0.45 * (1.0 - wall_k), -1.45, 1.4)
		# Turned round him, the view still looks where he faces: at the place a stride or so
		# ahead of him that it looked at from behind (the foe's distance), so the fight is in the
		# middle of the picture and the crosshair still lands on the foe, not off at the side.
		# (Taken from where the camera is meant to be off him, not where it has got to, and to a
		# place that moves only as the foe comes and goes: from where it trailed his sway, at a
		# place as far off as the foe was that instant, the view swung with every stroke of his
		# weapon, seven degrees a second of a turn nobody asked for: user, it runs off as I aim.)
		var focus := 4.0 * S
		if fc is Vector3:
			focus = clampf(Vector2((fc as Vector3).x - base.x, (fc as Vector3).z - base.z).length(), 1.5 * S, 5.0 * S)
		focus_s = focus if focus_s < 0.0 else lerpf(focus_s, focus, minf(1.0, dt * 1.5))
		var to_f: Vector3 = fwd * focus_s - (want - base)
		# A throw or a draw being aimed looks along the aim itself from its first moment (and
		# comes back to this slowly after): the view easing off a turn round him, or off keeping
		# the foe in frame, through the wind-up, a quick throw and a slow one at the same mark
		# went at different angles (user).
		reaim_k = 0.0 if aiming else move_toward(reaim_k, 1.0, dt * 2.0)
		var yv := yaw
		if absf(shift.x) > 1e-3 and Vector2(to_f.x, to_f.z).length() > 0.3:
			yv = yaw + wrapf(atan2(to_f.x, to_f.z) - yaw, -PI, PI) * reaim_k
		var fwd_v := Vector3(sin(yv), 0, cos(yv))
		assist = Vector2.ZERO
		var vy := yv - assist.x
		var vpp := clampf(vp + assist.y, -1.5, 1.45)
		look = eye + Vector3(sin(vy) * cos(vpp), sin(vpp), cos(vy) * cos(vpp)) * 6.0 * S
	_fade(f if f != null and is_instance_valid(f) else null, dt)
	# A blow taken (a fist, a kick) jolts the view a little the way it came, and it settles back
	# at once (user: every punch must be felt). Small and short: no hit-stop, no zoom.
	jolt_v = jolt_v.lerp(Vector3.ZERO, minf(1.0, dt * 14.0))
	global_position = eye + jolt_v
	if global_position.distance_to(look + jolt_v * 0.4) > 0.01:
		look_at(look + jolt_v * 0.4, Vector3.UP)
