extends "res://scripts/ordan/maps/map_thing.gd"
## The old cactus, the pride of the greenhouse. Whoever is thrown into it sticks; the two of them lean back together, further and
## further; a moment when nothing moves; and it springs up and sends him home, full of needles, often to the one who threw him.
## It whips through to the other side, too far, and its top half snaps off; the last of its stump slides after it. Its red flower
## takes its time and comes down on somebody's head. Look: cactus_view.gd. Page: docs/tech/map_things.md.
##   answers   he: jump or a direction key while it leans. She: a step off the line, a dash, a raised Ward. Fire: the needles go up
##             like matches and it wilts, nobody is thrown. The far side: out of its shadow, the top comes down there.
const View := preload("res://scripts/ordan/maps/things/cactus_view.gd")
const AIMS := 15                                   # `extra` carries: how far off the line he came he is sent (0..14, 3 degrees each, 7: none)
const AIM_DEG := 3.0
const BACK := 16                                   #   + this: he stuck to it with his back
const BURNT := 32                                  #   + this: fire set it off
const FLOWER := 64                                 #   + 64 x (who wears the flower + 1), 0: nobody yet, 15: nobody
const PRICKED := 1024                              #   + 1024 x (a bit for each seat that is full of needles)
const H := 3.5                                     # its height; its foot in the tub's earth, where it breaks, where the stump's last round slides off
const FOOT := 0.55
const CUT := 1.85
const PLOP := 1.2
const STICK_Y := 1.42                              # the middle of a man who hangs on it
const GIRTH := 0.42
const LINKS := 24                                  # the stem's curve is laid in so many pieces
const ARMS := [[0.74, 2.10, 2.92], [-0.78, 1.70, 2.58]]      # across, its elbow's height, its tip's
## The rounds it breaks into: [foot, tip] up the stem.
const ROUNDS := [[PLOP, CUT], [CUT, 2.27], [2.27, 2.69], [2.69, 3.10], [3.10, H]]
## Where the parts of a man go who hugs it, by his own left and right: round the stem (degrees), up from his middle, out from the bark.
const HUG := {"head": [0.0, 0.52, 0.20], "torso": [0.0, 0.13, 0.15], "upperArmL": [38.0, 0.30, 0.13], "forearmL": [78.0, 0.38, 0.08], "upperArmR": [-38.0, 0.16, 0.13],
	"forearmR": [-78.0, 0.06, 0.08], "thighL": [20.0, -0.36, 0.15], "shinL": [34.0, -0.70, 0.16], "thighR": [-16.0, -0.38, 0.15], "shinR": [-14.0, -0.77, 0.20]}
## Which way each limb's near end lies from its far one (round the stem, up).
const LIMBS := {"upperArmL": [-0.95, 0.1], "forearmL": [-0.98, -0.1], "upperArmR": [0.9, 0.35], "forearmR": [0.95, 0.3], "thighL": [-0.3, 0.95], "shinL": [-0.2, 0.97],
	"thighR": [0.2, 0.97], "shinR": [-0.05, 1.0]}

var view: Node3D
var _spines := {}                                  # age -> the stem's curve then, for this row
var _spine_key := Vector4.INF
var _last := -1.0                                  # (host) the age of the step before
var _gone := {}                                    # (host) debris that stands: shell -> true
var _spared := {}             # whom it has just struck -> [his spine as it was, so many steps more]
var _flying := {}                                  # (host) him it sent home: {f, t, spin, met}
var _clear: Array = []                             # (host) who is being moved out from under it: [f, way, seconds more]
var _out := {}                                     # (host) who has a part of him where a round comes to lie: fighter id -> [place he goes to, look again in so many steps, is let through, looks he was half in it or on his way]
var _lying: Array = []                             # (host) those places: [the other way round its frame, half its height, its radius]
var _warned := false                               # (host) the round is over, and who stood under the top has been sent aside


static func num(key: String) -> float:
	return float(Tuning.value("party.cactus")[key])


func build() -> void:
	extra_most = float(PRICKED * 256 - 1)
	room = Vector3(1.5, 2.4, 1.5)
	tail_s = 6.0
	marks = false                                  # (no line on the floor: its lean and its own shadow say where; `danger` is for the bots)
	add_shell(drum(0.55, 0.6), Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0)), "clay")
	for part: Array in [[0.6, PLOP], [PLOP, 2.2], [2.2, H - 0.05]]:
		add_shell(drum(GIRTH, part[1] - part[0]), Transform3D(Basis.IDENTITY, Vector3(0, (part[0] + part[1]) * 0.5, 0)), "wood")
	for arm: Array in ARMS:
		add_shell(box(Vector3(0.38, arm[2] - arm[1] + 0.15, 0.38)), Transform3D(turned(), turned() * Vector3(arm[0], (arm[1] + arm[2]) * 0.5, 0)), "wood")
	for i in ROUNDS.size():
		add_shell(drum(0.37, ROUNDS[i][1] - ROUNDS[i][0]), Transform3D.IDENTITY, "wood")
	if drawn:
		view = View.new()
		add_child(view)
		view.setup(self)


## Its arms: across the line from seat to seat, so that they are seen from there, and nobody thrown from there flies into one.
static func turned() -> Basis:
	return Basis(Vector3.UP, PI * 0.5)


# ----------------------------------------------------------------------------------------------------- its row, read

func burnt() -> bool:
	return int(extra) & BURNT != 0


func by_back() -> bool:
	return int(extra) & BACK != 0


func wearer() -> int:
	var w := int(extra) / FLOWER % 16
	return w - 1 if w < 15 else -1


func pricked(slot: int) -> bool:
	return int(extra) / PRICKED & (1 << slot) != 0


## The way he is sent: back along the line he came, a little towards her if she still stands near it.
func home_way() -> Vector3:
	return -way().rotated(Vector3.UP, deg_to_rad((int(extra) % (AIMS + 1) - 7) * AIM_DEG))


func play_s() -> float:
	return num("wilt_s") + 0.6 if burnt() else num("flower_s") + 0.3


func lean_deg() -> float:
	var a: Array = Tuning.value("party.cactus").lean_deg
	return clampf(float(a[0]) + float(a[1]) * strength(), float(a[2]), float(a[3]))


func spring_end() -> float:
	return num("still_s") + num("spring_s")


func release_s() -> float:
	return num("still_s") + num("spring_s") * 0.5


# ------------------------------------------------------------------------------------------------ how it bends (thing's frame)

## The stem's bend from foot to tip, degrees, towards `way`.
func bend_deg(age: float) -> float:
	if state == READY:
		return 0.0
	if state == LOOSE or burnt():
		return 5.0 * (1.0 if state == LOOSE else smoothstep(0.0, 0.3, age))
	var a := lean_deg()
	var lean := num("lean_s")
	var still := num("still_s")
	var over := -num("over_deg")
	var snap := num("snap_s")
	if age < lean:
		return a * 0.95 * (1.0 - pow(1.0 - age / lean, 2.3))
	if age < still:
		var u := (age - lean) / (still - lean)
		return a * (0.95 + 0.05 * sqrt(u)) + 0.22 * u * sin(age * 66.0)
	if age < spring_end():
		return lerpf(a, over, 0.5 - 0.5 * cos(PI * (age - still) / num("spring_s")))
	var whip := num("whip_deg")
	if age < snap:
		return lerpf(over, whip, 1.0 - cos(PI * 0.5 * (age - spring_end()) / (snap - spring_end())))
	var s := age - snap
	return whip * exp(-5.5 * s) * cos(15.0 * s) + 6.0 * (1.0 - exp(-3.0 * s))


## Its tip comes late to everything.
func _lag(age: float) -> float:
	if state != ACTIVE and age <= 0.0 or burnt():
		return 0.0
	return clampf((bend_deg(maxf(0.0, age - 0.05)) - bend_deg(age)) / 0.05 * 0.035, -34.0, 34.0) * (1.0 if age > 0.03 else age / 0.03)


func wilt(age: float) -> float:
	return smoothstep(0.55, num("wilt_s"), age) if burnt() else 0.0


## The tub on its edge, degrees.
func tilt_deg(age: float) -> float:
	if state in [READY, LOOSE] or burnt():
		return 0.0
	var t := num("tilt_deg") * lean_deg() / 60.0
	var still := num("still_s")
	if age < still:
		var u := clampf(age / num("lean_s"), 0.0, 1.0)
		return t * (1.0 - pow(1.0 - u, 1.7)) + 0.12 * sin(age * 71.0) * u
	var s := (age - still) / (num("spring_s") * 0.75)
	if s < 1.0:
		return t * (1.0 - s * s)
	var snap := num("snap_s")
	if age < snap:
		return 7.0 * pow(clampf((age - spring_end()) / (snap - spring_end()), 0.0, 1.0), 2.0)
	return 7.0 * exp(-5.0 * (age - snap)) * absf(cos(9.0 * (age - snap)))


func base(age: float) -> Transform3D:
	var deg := tilt_deg(age)
	if absf(deg) < 0.001:
		return Transform3D.IDENTITY
	var edge := way() * 0.45
	return Transform3D(Basis.IDENTITY, edge) * Transform3D(Basis(Vector3.UP.cross(way()), deg_to_rad(deg)), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -edge)


## The stem's middle line: for LINKS + 1 heights from FOOT to H, how far along `way`, how high, and turned how far (rad).
func spine(age: float) -> PackedVector3Array:
	var key := Vector4(state, extra, blow.x, blow.z)
	if key != _spine_key or _spines.size() > 12:
		_spine_key = key
		_spines.clear()
	if _spines.has(age):
		return _spines[age]
	var bend := deg_to_rad(bend_deg(age))
	var late := deg_to_rad(_lag(age))
	var limp := deg_to_rad(165.0) * wilt(age)
	_spines[age] = lay_curve(FOOT, func(u: float) -> float: return bend * (1.0 - pow(1.0 - u, 1.9)) + late * u * u + limp * pow(u, 1.5))
	return _spines[age]


static func lay_curve(from: float, angle: Callable) -> PackedVector3Array:
	var out := PackedVector3Array()
	var p := Vector2(0.0, from)
	var step := (H - from) / LINKS
	out.append(Vector3(p.x, p.y, angle.call(0.0)))
	for i in LINKS:
		var a: float = angle.call((i + 0.5) / LINKS)
		p += Vector2(sin(a), cos(a)) * step
		out.append(Vector3(p.x, p.y, angle.call((i + 1.0) / LINKS)))
	return out


static func on_curve(curve: PackedVector3Array, from: float, y: float) -> Vector3:
	if y <= from:
		return Vector3(0.0, y, curve[0].z)
	var f := clampf((y - from) / (H - from), 0.0, 1.0) * LINKS
	var i := mini(int(f), LINKS - 1)
	return curve[i].lerp(curve[i + 1], f - i)


## The frame of the stem at the height `y`: its origin on the middle line.
func at(y: float, age: float) -> Transform3D:
	var c := on_curve(spine(age), FOOT, y)
	return base(age) * Transform3D(Basis(Vector3.UP.cross(way()), c.z), way() * c.x + Vector3.UP * c.y)


# ------------------------------------------------------------------------------------------------------ what comes off it

## The top half from the snap to the floor: the frame of its broken end.
func top(age: float) -> Transform3D:
	var snap := num("snap_s")
	var fall := num("land_s") - snap
	var s := clampf(age - snap, 0.0, fall)
	var f0 := at(CUT, snap)
	var from := f0.basis.y.angle_to(Vector3.UP)
	var deg := lerpf(from, deg_to_rad(97.0), pow(s / fall, 1.25))
	var up := (0.38 - f0.origin.y + 4.9 * fall * fall) / fall
	return Transform3D(Basis(Vector3.UP.cross(way()), deg), f0.origin + way() * num("top_mps") * s + Vector3.UP * (up * s - 4.9 * s * s))


## How the top is bent in itself as it flies: it was bent, and it shakes like a jelly.
func top_curve(age: float) -> PackedVector3Array:
	var snap := num("snap_s")
	var s := maxf(0.0, age - snap)
	var k := exp(-5.0 * s) * cos(17.0 * s)
	var was := spine(snap)
	var foot := on_curve(was, FOOT, CUT).z
	return lay_curve(CUT, func(u: float) -> float: return (on_curve(was, FOOT, lerpf(CUT, H, u)).z - foot) * k)


static func _about(mid: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, -mid)


## Along the fall, up, and to its left.
func _spot(along: float, up: float, left: float) -> Vector3:
	return way() * along + Vector3.UP * up + Vector3.UP.cross(way()) * left


## Round `i` (ROUNDS; 5 and 6: the arms) once it is off, in the thing's frame, for what stands at its own place on the whole
## cactus. Nothing here is thrown by chance: each has its own way to go and its own place to lie.
func piece(i: int, age: float) -> Transform3D:
	var land := num("land_s")
	var plop := num("plop_s")
	var across := Vector3.UP.cross(way())
	if i == 0 or i == 6:
		# The last round of the stump: it looks as if it would stay. Then it slides off; its arm goes the other way.
		var mid0 := Vector3(0, (PLOP + CUT) * 0.5, 0) if i == 0 else turned() * Vector3(ARMS[1][0], (ARMS[1][1] + ARMS[1][2]) * 0.5, 0)
		var s := age - plop
		var from := at(PLOP, minf(age, plop)) * Transform3D(Basis.IDENTITY, mid0 - Vector3(0, PLOP, 0))
		if s <= 0.0:
			return from * _about(mid0)
		var to := Transform3D(Basis(way(), PI * 0.5) * Basis(Vector3.UP, 0.9), _spot(-0.35, 0.37, -1.02)) if i == 0 \
			else Transform3D(Basis(across, -1.45) * Basis(way(), 0.5), _spot(-0.98, 0.19, -0.30))
		var k := clampf(s / 0.62, 0.0, 1.0)
		var p := from.origin.lerp(to.origin, smoothstep(0.0, 1.0, k) if i == 0 else k)
		p.y = lerpf(from.origin.y, to.origin.y, k * k * k if i == 0 else k * k)
		var after := maxf(0.0, s - 0.62)
		p.y += 0.07 * exp(-7.0 * after) * absf(sin(15.0 * after))
		return Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k * k * (3.0 - 2.0 * k))), p) * _about(mid0)
	var mid := Vector3(0, (ROUNDS[i][0] + ROUNDS[i][1]) * 0.5, 0) if i < 5 else turned() * Vector3(ARMS[0][0], (ARMS[0][1] + ARMS[0][2]) * 0.5, 0)
	var start := top(land) * Transform3D(Basis.IDENTITY, mid - Vector3(0, CUT, 0))
	start.basis = start.basis.orthonormalized()
	start.origin.y = maxf(start.origin.y, 0.2)
	var t := maxf(0.0, age - land)
	if i == 2:
		# This one is a wheel: it rolls off on its edge, slower and slower, and lies down as a coin does.
		var r := 0.38
		var far := 0.85
		var roll := 1.0
		var u := clampf(t / roll, 0.0, 1.0)
		var gone := far * (1.0 - pow(1.0 - u, 2.2))
		var tip := clampf((t - roll * 0.72) / 0.62, 0.0, 1.0)
		tip = tip * tip
		var ring := 0.16 * exp(-4.0 * maxf(0.0, t - roll * 0.72 - 0.62)) * sin(17.0 * maxf(0.0, t - roll * 0.72 - 0.62))
		var a := PI * 0.5 * tip - absf(ring)
		var level := Basis(Vector3.UP.cross(way()), deg_to_rad(90.0) - start.basis.y.angle_to(Vector3.UP)) * start.basis
		var h: float = ROUNDS[2][1] - ROUNDS[2][0]
		return Transform3D(Basis(Vector3.UP.cross(way()), -a) * Basis(way(), -gone / r) * level,
			start.origin + _spot(0.16 * tip, 0, gone) * Vector3(1, 0, 1) + Vector3.UP * (r * cos(a) + h * 0.5 * sin(a) - start.origin.y)) * _about(mid)
	var ends := {
		1: Transform3D(Basis(Vector3.UP, 0.7), _spot(1.28, 0.21, -0.42)),
		3: Transform3D(Basis(Vector3.UP, 0.75) * Basis(across, PI * 0.5) * Basis(Vector3.UP, 0.4), _spot(1.86, 0.36, -0.62)),
		4: Transform3D(Basis(Vector3.UP, -0.45) * Basis(across, PI * 0.52) * Basis(Vector3.UP, 1.7), _spot(2.16, 0.34, 0.2)),
		5: Transform3D(Basis(Vector3.UP, -1.1) * Basis(across, PI * 0.5), _spot(0.72, 0.19, 0.86)),
	}
	var end: Transform3D = ends[i]
	var s_k := {1: 0.55, 3: 0.75, 4: 0.9, 5: 0.7}
	var hop := {1: 0.26, 3: 0.34, 4: 0.20, 5: 0.55}
	var v := clampf(t / float(s_k[i]), 0.0, 1.0)
	var q := start.basis.get_rotation_quaternion().slerp(end.basis.get_rotation_quaternion(), 1.0 - pow(1.0 - v, 1.8))
	var o := start.origin.lerp(end.origin, 1.0 - pow(1.0 - v, 1.9))
	o.y += float(hop[i]) * absf(sin(v * TAU * 0.999)) * (1.0 - v)
	return Transform3D(Basis(q), o) * _about(mid)


## The flower, from the whip that flings it off until it lies on the floor, if nobody gets it. It is light: it takes its time.
func flower(age: float) -> Transform3D:
	var off := spring_end() + 0.04
	if burnt() or age < off:
		return at(H, age)
	var back := home_way()
	var from := at(H, off)
	var s := age - off
	var rise := 0.5
	var high := from.origin + back * 1.0 + Vector3.UP * 0.75
	if s < rise:
		var u := s / rise
		return Transform3D(from.basis * Basis(Vector3.RIGHT, 3.0 * u), from.origin.lerp(high, 1.0 - pow(1.0 - u, 2.0)))
	s -= rise
	var down := minf(s, (high.y - 0.05) / num("flower_mps"))
	var k := smoothstep(0.0, 2.4, down)
	var goal := back * num("flower_back_m")
	var sway := sin(down * 3.1)
	var side := back.cross(Vector3.UP)
	var lying := clampf((high.y - num("flower_mps") * down) / 0.3, 0.0, 1.0)
	return Transform3D(Basis(back, 0.42 * sway * lying) * Basis(Vector3.UP, 1.1 * down), Vector3(lerpf(high.x, goal.x, k), high.y - num("flower_mps") * down, lerpf(high.z, goal.z, k))
		+ side * 0.30 * sway * lying + Vector3.UP * 0.10 * absf(sway) * lying)


# ------------------------------------------------------------------------------------------------------------- its solids

func pose(age: float) -> void:
	var on := state in [ACTIVE, SPENT]
	var snapped := on and not burnt() and age >= num("snap_s")
	var swings := on and not burnt() and age >= num("still_s")
	for i in shells.size():
		var b: Breakable = shells[i]
		if not is_instance_valid(b):
			continue
		var home: Transform3D = b.get_meta(&"home")
		var here := true
		if i == 0:
			b.global_transform = global_transform * base(age) * home
		elif i < 6:
			# (From the moment it springs until it has broken nobody is pressed by a wall that moves: whom it meets it strikes, in `step`.)
			here = not swings or (i == 1 and age >= num("snap_s")) or (i == 2 and age >= num("snap_s") + 0.2 and age < num("plop_s"))
			if burnt():
				here = i == 1 or age < num("wilt_s") * 0.6
			if here:
				var y := home.origin.y
				b.global_transform = global_transform * at(y, age) * Transform3D(home.basis, Vector3(home.origin.x, 0, home.origin.z))
		else:
			here = snapped and _lies(i, age)
			if here:
				var r: Array = ROUNDS[i - 6]
				b.global_transform = global_transform * piece(i - 6, age) * Transform3D(Basis.IDENTITY, Vector3(0, (r[0] + r[1]) * 0.5, 0))
		if b.standing() != here:
			b.stand(here)


## A round is solid where it lies, as soon as nobody is in it.
func _lies(i: int, age: float) -> bool:
	if age < (num("plop_s") + 0.9 if i == 6 else num("land_s") + 1.9):
		return false
	if board._replica or _gone.has(i):
		return true
	var r: Array = ROUNDS[i - 6]
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = drum(0.42, r[1] - r[0] + 0.1)
	q.transform = global_transform * piece(i - 6, age) * Transform3D(Basis.IDENTITY, Vector3(0, (r[0] + r[1]) * 0.5, 0))
	q.collision_mask = VoxelPart.LAYER_BODY
	if Engine.get_physics_frames() % 6 == 0 and get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		_gone[i] = true
		return true
	return false


func carrier(age: float) -> Transform3D:
	return global_transform * at(STICK_Y, age)


func danger(age: float) -> Array:
	if burnt():
		return []
	var out := []
	if age < release_s() + 0.5:
		out.append({"from": global_position + home_way() * 0.7, "to": global_position + home_way() * num("line_m"), "r": num("line_r")})
	if age < num("land_s"):
		out.append({"from": global_position + way() * 0.9, "to": global_position + way() * num("fall_to_m"), "r": num("fall_r")})
	return out


# ------------------------------------------------------------------------------------------------------- the host's

func armed(hit: Dictionary) -> void:
	_last = -1.0
	_gone.clear()
	_flying = {}
	_clear.clear()
	_out.clear()
	_lying.clear()
	_warned = false
	extra = 7.0
	if hit.by == "fire":
		extra += BURNT
		return
	if hit.by == "spell" or not hit.has("f"):
		return
	# It leans the way he flew, and a little away from where he sticks to it, if that was not its middle.
	var f: Fighter = hit.f
	var came := way()
	var out := (Knockback.com(f) - global_position).slide(Vector3.UP).normalized()
	if out.dot(-came) < 0.99:
		came = (came * num("came_k") - out).normalized()
	blow = came * blow.length()
	if f.torso.global_basis.z.dot(-came) >= 0.0:
		extra += BACK
	var w: Wizard = board._match.wizard(int(hit.get("thrower", -1))) if int(hit.get("thrower", -1)) >= 0 else null
	if w != null and w.f.alive and w.f.torso != null and w.f != f:
		var to := (w.f.torso.global_position - global_position).slide(Vector3.UP)
		var off := rad_to_deg((-came).signed_angle_to(to.normalized(), Vector3.UP))
		if to.length() < num("aim_m") and absf(off) < num("aim_deg"):
			extra += clampi(roundi(off / AIM_DEG), -7, 7)
	_prick(f.slot)


func _prick(slot: int) -> void:
	if slot >= 0 and slot < 8 and not pricked(slot):
		extra += PRICKED * (1 << slot)


## He hangs on it by his needles: round the stem, his chest or his back to it as he came, his head up or down as it was.
func took(f: Fighter, _hit: Dictionary) -> void:
	if not board.hold(self, f, 0.7):
		return
	var rel: Dictionary = board.holds[f.get_instance_id()].rel
	var out := -way()
	# (Where one of its arms is he sticks beside it, not in it.)
	for arm: Array in ARMS:
		var off := (turned() * Vector3(arm[0], 0, 0)).signed_angle_to(out, Vector3.UP)
		if absf(off) < 0.75:
			out = out.rotated(Vector3.UP, (0.75 if off >= 0.0 else -0.75) - off)
	var face := 1.0 if by_back() else -1.0
	var v := 1.0 if f.torso.global_basis.y.y > -0.55 else -1.0        # (head down only if he really came so)
	var mid := clampf(Knockback.com(f).y - f.ground_level + 0.1, 1.2, 1.5) - STICK_Y
	var arm: VoxelPart = f.by_name.get("upperArmL")
	var hand := v * face * (1.0 if arm == null or not is_instance_valid(arm) or f.torso.to_local(arm.global_position).x >= 0.0 else -1.0)
	for q: VoxelPart in rel:
		var spot: Variant = HUG.get(String(q.part_name))
		if spot == null:
			continue
		var a := deg_to_rad(float(spot[0])) * hand
		var away := out.rotated(Vector3.UP, a)
		var round_ := Vector3.UP.cross(away)
		var place := away * (GIRTH - 0.03 + float(spot[2])) + Vector3.UP * (mid + float(spot[1]) * v)
		var up := Vector3.UP * v
		if LIMBS.has(String(q.part_name)):
			var near: Array = LIMBS[String(q.part_name)]
			up = (round_ * float(near[0]) * hand + Vector3.UP * float(near[1]) * v).normalized()
		rel[q] = Transform3D(Basis(up.cross(away * face), up, away * face).orthonormalized(), place)
	_stab(f, 5, num("needle_J"))


## Needles where he touched it: a few shallow holes in him, each once; never near his spine, never deep.
func _stab(f: Fighter, n: int, J: float) -> void:
	if HitQueue.current == null or not is_instance_valid(HitQueue.current) or not f.alive:
		return
	_spare(f)
	var names := ["torso", "upperArmR", "thighL", "forearmL", "thighR", "upperArmL"]
	for i in mini(n, names.size()):
		var q: VoxelPart = f.by_name.get(names[i])
		if q == null or not is_instance_valid(q) or q.severed or q.missing:
			continue
		var face := -1.0 if by_back() and f.slot == seat else 1.0
		var ev := HitEvent.new()
		ev.kind = "stab"
		ev.part = String(q.part_name)
		ev.can_sever = false
		ev.point = q.global_transform * (Vector3(q.half_ext.x * (0.5 if i == 0 else 0.15), q.half_ext.y * (0.35 - 0.2 * i), q.half_ext.z * face * 0.95))
		ev.velocity = -(q.global_basis.z.normalized() * face) * 6.0
		ev.normal = -ev.velocity.normalized()
		ev.mass_kg = J / 6.0
		ev.set_meta(&"wreck", true)
		HitQueue.current.push(ev, f, q, J, ev.point)


## Its own blows never take his legs: what they tore of his spine in the next steps does not count (Fighter.cord_back).
func _spare(f: Fighter) -> void:
	if not _spared.has(f):
		_spared[f] = [f.cord_mark(), 0]
	_spared[f][1] = 8


func _keep_spines() -> void:
	for f: Variant in _spared.keys():
		if not is_instance_valid(f) or not (f as Fighter).alive or (f as Fighter).torso == null:
			_spared.erase(f)
			continue
		var was: Vector3 = _spared[f][0]
		if f.cord_mark() != was:
			f.cord_back(was)
			_spared[f][0] = f.cord_mark()
		_spared[f][1] -= 1
		if _spared[f][1] <= 0:
			_spared.erase(f)


func _past(at_s: float, age: float) -> bool:
	return age >= at_s and _last < at_s


func step(age: float, dt: float) -> void:
	_keep_spines()
	for h: Dictionary in board.holds.values():
		if h.thing == self:
			_stuck(h, age, dt)
	if not burnt():
		if _past(release_s(), age):
			for h: Dictionary in board.holds.values():
				if h.thing == self:
					_send_home(h.f, age)
			_swing(home_way())
		if _past(num("snap_s") - 0.06, age):
			_swing(way())
		if _past(num("land_s"), age):
			_land()
		if _past(num("flower_pick_s"), age):
			var who := _who_gets_it()
			extra += FLOWER * (who if who >= 0 else 15)
	_fly_on(age, dt)
	_move_away(dt)
	_out_of_it(age, dt)
	_last = age


## The board brings every part of him to its place; this brings it fast, and turns it there: he sticks, he does not slide.
func _stuck(h: Dictionary, age: float, dt: float) -> void:
	var here := carrier(age)
	var next := carrier(age + dt)
	for q: Variant in h.rel:
		if not is_instance_valid(q) or q.severed:
			continue
		var rel: Transform3D = h.rel[q]
		var to := Quaternion((here.basis * rel.basis * (q as VoxelPart).global_basis.inverse()).orthonormalized())
		if to.w < 0.0:
			to = -to
		if to.get_angle() > 0.02:
			q.angular_velocity = q.angular_velocity.lerp((to.get_axis() * to.get_angle() * 14.0).limit_length(18.0), minf(1.0, dt * 24.0))
		var goal := (next * rel.origin - here * rel.origin) / dt + ((here * rel.origin - (q as VoxelPart).global_position) * 20.0).limit_length(num("slam_mps"))
		q.linear_velocity = q.linear_velocity.lerp(goal, minf(1.0, dt * 60.0))


## Home: along the line, a little slower than he came; and once round, so that he comes with his face and his needles first.
func _send_home(f: Fighter, age: float) -> void:
	var c: Array = Tuning.value("party.cactus").home_mps
	var speed := clampf(strength() * float(c[0]), float(c[1]), float(c[2]))
	var v := home_way() * speed + Vector3.UP * float(c[3])
	board.release(f, v - Knockback.com_velocity(f), true)
	for q: VoxelPart in f.parts:                  # (it is not one more push on top of the throw that brought him: exactly this fast)
		if is_instance_valid(q) and not q.severed:
			q.linear_velocity = v
	var far := 3.2
	for w: Wizard in board.court.wizards:
		if w.f == f or not w.f.alive or w.f.torso == null:
			continue
		var to := (w.f.torso.global_position - global_position).slide(Vector3.UP)
		if to.dot(home_way()) > 1.0 and to.length() < far + 2.5 and to.slide(home_way()).length() < 0.8:
			far = clampf(to.length() - 1.0, 1.0, 4.0)
	_flying = {"f": f, "t": age, "spin": 0.0 if by_back() else PI / (far / speed) * (1.0 if f.slot % 2 == 0 else -1.0), "turn": far / speed}


## He flies as he stuck to it, stiff as a board with his arms out, until he meets somebody or the floor.
func _fly_on(age: float, _dt: float) -> void:
	if _flying.is_empty():
		return
	var f: Variant = _flying.f
	if not is_instance_valid(f) or not (f as Fighter).alive or not board.court.knock.flights.has((f as Fighter).get_instance_id()):
		_flying = {}
		return
	var fl: Dictionary = board.court.knock.flights[f.get_instance_id()]
	for w: Wizard in board.court.wizards:
		if fl.struck.has(w.f.get_instance_id()) and not _flying.has("met"):
			_flying.met = true
			_meets(f, w.f)
	var t := age - float(_flying.t)
	if _flying.has("met") or fl.has("landed") or fl.has("slammed") or t > num("stiff_s"):
		if t > num("stiff_s") + 0.6 or _flying.has("met"):
			_flying = {}
		return
	var mid := Knockback.com(f)
	var v := Knockback.com_velocity(f)
	for w: Wizard in board.court.wizards:
		if w.f == f or not w.f.alive or w.f.torso == null or fl.struck.has(w.f.get_instance_id()):
			continue
		if (w.f.torso.global_position - mid).slide(Vector3.UP).length() < num("ward_m") and DuelWard.area_take(w.f, mid, 1.0, 1.0, "earth"):
			# Her Ward: there he stops, and slides down it.
			fl.struck[w.f.get_instance_id()] = true
			_flying = {}
			for q: VoxelPart in (f as Fighter).parts:
				if is_instance_valid(q) and not q.severed:
					q.linear_velocity = -home_way() * 1.2
			return
	var spin := Vector3.UP * float(_flying.spin) if t < float(_flying.turn) else Vector3.ZERO
	for q: VoxelPart in (f as Fighter).parts:
		if is_instance_valid(q) and not q.severed:
			q.linear_velocity = q.linear_velocity.lerp(v + spin.cross(q.global_position - mid), 0.35)
			q.angular_velocity = q.angular_velocity.lerp(spin, 0.35)


## Chest to chest: she goes down with him, her time counts from here, and his needles are hers too.
func _meets(f: Fighter, of: Fighter) -> void:
	board.log_.append({"what": "met", "slot": of.slot, "t": board._match.clock, "kind": kind})
	board._match._log("cactus_met", {"slot": of.slot, "by": f.slot})
	_prick(of.slot)
	if of.state in ["down", "rising"] and not board.lost.has(of.get_instance_id()):
		board._lose(of, kind)
	_stab(of, 3, num("needle_J") * 0.7)


## Who stands right at it where it swings through.
func _swing(to: Vector3) -> void:
	for w: Wizard in board.court.wizards:
		if w.f.torso == null or board.lost.has(w.f.get_instance_id()):
			continue
		var d := (w.f.torso.global_position - global_position).slide(Vector3.UP)
		if d.dot(to) > 0.0 and d.length() < num("swing_m") and d.slide(to).length() < 0.7:
			if board.push(w.f, to * num("swing_mps") + Vector3.UP * 0.8, global_position + Vector3.UP) == "push":
				_prick(w.slot)
				_stab(w.f, 2, num("needle_J") * 0.7)


## How far into the ground its top comes down on he stands: zero, or the way out of it to the nearer side.
func _under_it(f: Fighter) -> Vector3:
	var d := (f.torso.global_position - global_position).slide(Vector3.UP)
	var along := d.dot(way())
	var side := d.slide(way())
	if along < 0.55 or along > num("fall_to_m") + 0.15 or side.length() > num("fall_r") - 0.15:
		return Vector3.ZERO
	return side.normalized() if side.length() > 0.04 else Vector3.UP.cross(way())


func _land() -> void:
	var c: Array = Tuning.value("party.cactus").fell_mps
	for w: Wizard in board.court.wizards:
		var f := w.f
		if not f.alive or f.torso == null:
			continue
		var out := _under_it(f)
		if out == Vector3.ZERO:
			continue
		var how: String = board.push(f, out * float(c[0]) + way() * float(c[1]) + Vector3.UP * float(c[2]), f.torso.global_position - way() * 0.5 + Vector3.UP * 1.5, true)
		if how == "fell":
			_prick(f.slot)
			_strike(f)
			_stab(f, 2, num("needle_J") * 0.7)
		if how != "ward":
			_clear.append([f, out, 0.9])


## Half a hundredweight of cactus on his shoulder: blunt, never a limb.
func _strike(f: Fighter) -> void:
	if HitQueue.current == null or not is_instance_valid(HitQueue.current):
		return
	_spare(f)
	var q: VoxelPart = f.by_name.get("upperArmL")
	if q == null or not is_instance_valid(q) or q.severed:
		q = f.torso
	var ev := HitEvent.new()
	ev.kind = "blunt"
	ev.part = String(q.part_name)
	ev.can_sever = false
	ev.point = q.global_position + Vector3.UP * q.half_ext.y * 0.7
	ev.velocity = (Vector3.DOWN + way() * 0.4).normalized() * 5.0
	ev.mass_kg = num("fell_J") / 5.0
	ev.normal = Vector3.UP
	ev.set_meta(&"wreck", true)
	HitQueue.current.push(ev, f, q, num("fell_J"), ev.point)


## Out from under the rounds, by the shoulders.
func _move_away(dt: float) -> void:
	for i in range(_clear.size() - 1, -1, -1):
		var f: Variant = _clear[i][0]
		_clear[i][2] = float(_clear[i][2]) - dt
		if not is_instance_valid(f) or (f as Fighter).torso == null or float(_clear[i][2]) <= 0.0 or _under_it(f) == Vector3.ZERO:
			_clear.remove_at(i)
			continue
		for q: VoxelPart in (f as Fighter).parts:
			if is_instance_valid(q) and not q.severed:
				q.apply_central_impulse((_clear[i][1] as Vector3) * maxf(0.0, 2.4 - q.linear_velocity.dot(_clear[i][1])) * minf(1.0, dt * 12.0) * q.mass)


## Where the tub, the stump and the rounds are once all of it lies still. The arms are light: they lie against a shin, no more.
func _places() -> Array:
	if _lying.is_empty():
		for part: Array in [[0.0, 0.6, 0.55], [0.6, PLOP, GIRTH]]:
			_lying.append([(global_transform * Transform3D(Basis.IDENTITY, Vector3(0, (part[0] + part[1]) * 0.5, 0))).affine_inverse(), (part[1] - part[0]) * 0.5, part[2]])
		for i in ROUNDS.size():
			var mid: float = (ROUNDS[i][0] + ROUNDS[i][1]) * 0.5
			_lying.append([(global_transform * piece(i, 99.0) * Transform3D(Basis.IDENTITY, Vector3(0, mid, 0))).affine_inverse(), (ROUNDS[i][1] - ROUNDS[i][0]) * 0.5, 0.37])
	return _lying


## Whether any part of him, as thick as it is, `by` further along the floor, is in one of those or nearer than `room_`. `core`: only
## the middle of a part counts, he may touch it. `trunk`: of what is solid only his trunk does (a walking man's shins go a hand's
## breadth into anything solid, this cactus standing whole as well).
func _in_it(f: Fighter, by: Vector3, room_: float, core := false, trunk := false) -> bool:
	for i in _places().size():
		var place: Array = _lying[i]
		var to: Transform3D = place[0]
		var b: Variant = shells[i if i < 2 else 4 + i]      # (the tub, the stump, the rounds)
		for q: VoxelPart in ([f.torso] if trunk and is_instance_valid(b) and b.standing() else f.parts):
			if not is_instance_valid(q) or q.severed:
				continue
			var l: Vector3 = to * (q.global_position + by)
			var thick := room_ + (0.0 if core else 0.9 * minf(q.half_ext.x, q.half_ext.z))
			var r: float = float(place[2]) + thick
			if absf(l.y) < float(place[1]) + thick and l.x * l.x + l.z * l.z < r * r:
				return true
	return false


## Nobody stays in what fell off it. From the landing on whoever has a part of him where a round comes to lie (or in the tub: he was
## let go in it) goes out of it by the nearest way: standing with a few quick steps of his own, lying along the floor.
func _out_of_it(age: float, dt: float) -> void:
	if burnt() or age < num("land_s"):
		return
	for w: Wizard in board.court.wizards:
		var f := w.f
		var id := f.get_instance_id()
		if f.torso == null or not f.alive or board.held(f) or (f.torso.global_position - global_position).slide(Vector3.UP).length() > num("fall_to_m") + 1.0:
			if _out.has(id) and _out[id][2]:
				_solid_to(f, true)
			_out.erase(id)
			continue
		var row: Array = _out.get(id, [Vector3.INF, (w.slot * 3) % 8, false, 0])
		row[1] -= 1
		if int(row[1]) < 0:
			row[1] = 8
			if not _caught(w, row):
				row[0] = Vector3.INF
			else:
				row[0] = _way_out(f, row[0])
				if row[0] != Vector3.INF:
					row[2] = true
					_solid_to(f, false)
				if row[0] != Vector3.INF and f.state == "stand":
					var go := ((row[0] as Vector3) - f.torso.global_position).slide(Vector3.UP)
					f.reel(go.normalized() * clampf(go.length() * 5.0, num("out_mps") * 0.5, num("out_mps")), 0.2)
					row[3] += 1
			if row[2] and row[0] == Vector3.INF:
				row[2] = false
				row[3] = 0
				_solid_to(f, true)
		_out[id] = row
		if row[0] == Vector3.INF or (f.state == "stand" and int(row[3]) < 12):
			continue                                       # (his steps do not take him out: astride it he has no foot down to push off with)
		var way_ := ((row[0] as Vector3) - f.torso.global_position).slide(Vector3.UP).normalized()
		for q: VoxelPart in f.parts:
			if is_instance_valid(q) and not q.severed:
				q.apply_central_impulse(way_ * maxf(0.0, num("out_mps") - q.linear_velocity.dot(way_)) * minf(1.0, dt * 12.0) * q.mass)


## Whether he is in any of it. Who lies, is bent right over it or is on his way out: as long as he touches it. Who is on his feet: with
## his trunk, or with the middle of any part in a round that is not solid yet. A leg in a solid one, or a back that leans on it,
## counts only if it stays so while he stands still: who walks against it stops at it or steps up on it, as on anything solid.
func _caught(w: Wizard, row: Array) -> bool:
	var f := w.f
	var lean := f.torso.global_basis.y.angle_to(Vector3.UP)
	if row[2] or f.state != "stand" or lean > 0.9:
		return _in_it(f, Vector3.ZERO, num("out_m") * 0.2)
	if _in_it(f, Vector3.ZERO, -0.01, true, true):
		return true
	if w.move_world.length() > 0.3 or not (_in_it(f, Vector3.ZERO, -0.01, true) or (lean > 0.5 and _in_it(f, Vector3.ZERO, num("out_m") * 0.2))):
		row[3] = 0
		return false
	row[3] += 1
	return row[3] > 7                                      # (looked at every ninth step: half a second)


## On his way out he passes what he is in, or he is pushed against it and bows over it for good; solid to him again once he is
## clear of it (the board looks after that).
func _solid_to(f: Fighter, on: bool) -> void:
	for b: Variant in shells:
		if is_instance_valid(b):
			if on:
				board.part(f, b)
			else:
				board._through(f, b, true)


## The nearest place where none of him, as he stands or lies now, is in any of it and no wall is in between; `was`: where he goes
## already, kept as long as it is about as good.
func _way_out(f: Fighter, was: Vector3) -> Vector3:
	var at_ := f.torso.global_position
	var best := Vector3.INF
	var least := INF
	var own: Array[RID] = []
	for b: Variant in shells:
		if is_instance_valid(b):
			own.append((b as Breakable).get_rid())
	for far: float in [0.15, 0.3, 0.5, 0.75, 1.0, 1.3, 1.7]:
		if far - 0.25 > least:
			break
		for k in 12:
			var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 12.0) * far
			var cost := far + (0.3 * (at_ + d).distance_to(was) if was != Vector3.INF else 0.0)
			if cost >= least or _in_it(f, d, num("out_m")):
				continue
			var ask := PhysicsRayQueryParameters3D.create(at_, at_ + d * (1.0 + 0.3 / far), VoxelPart.LAYER_WORLD, own)
			if not f.get_world_3d().direct_space_state.intersect_ray(ask).is_empty():
				continue
			least = cost
			best = at_ + d
	return best


## The flower drifts to him it sent home, if he is anywhere near where it comes down; or else to a head right under it.
func _who_gets_it() -> int:
	var near := (global_transform * flower(num("flower_s"))).origin
	var best := -1
	var least := num("flower_m")
	for w: Wizard in board.court.wizards:
		var f := w.f
		if not f.alive or f.torso == null or f.state != "stand" or board._match.is_out(w.slot) or f.by_name.head.severed or w.slot > 12:
			continue
		var d := (f.torso.global_position - near).slide(Vector3.UP).length()
		if w.slot == seat and pricked(seat):
			d *= num("flower_his_k")
		if d < least:
			least = d
			best = w.slot + 1
	return best


func let_go(f: Fighter) -> void:
	board.release(f, home_way() * 0.8)


## The round is over and the top still comes down: whoever is under it is moved aside, and that is all. However late the bell
## rang, he is; and whoever did not get out in time goes out of the rounds as in the fight.
func aftermath(age: float, _last_: float, dt: float) -> void:
	_keep_spines()
	if not burnt() and not _warned and age >= num("land_s") - 0.35 and age < num("land_s"):
		_warned = true
		for w: Wizard in board.court.wizards:
			if w.f.torso == null or w.f.untouchable:
				continue
			var out := _under_it(w.f)
			if out != Vector3.ZERO:
				board.shove(w.f, out * 2.4)
				_clear.append([w.f, out, 1.2])
	_move_away(dt)
	_out_of_it(age, dt)


func settle(age: float, dt: float) -> void:
	_out_of_it(age, dt)


func ended() -> void:
	_clear.clear()
	_flying = {}


## Fire: its needles are four hundred matches. Nobody will ever stick to it again.
func spelled(school: String, slot: int, at_: Vector3, heat: float) -> bool:
	if school != "fire" or heat < 0.0 or not state in [READY, LOOSE]:
		return false
	return board.set_off(self, {"by": "fire", "at": at_, "normal": Vector3.UP, "incoming": (global_position - at_).slide(Vector3.UP), "speed": 2.0, "slot": slot})


func bite(at_: Vector3, J: float, _dir: Vector3) -> void:
	# (His own blow leaves needles in him, not a crater in it.)
	if view != null and not (state == ACTIVE and board.age_of(self) < 0.4 and pricked(seat)):
		view.carve(at_, bite_m(J))


func look(state_: int, old: int) -> void:
	_spine_key = Vector4.INF
	if state_ == READY:
		_gone.clear()
		_clear.clear()
		_out.clear()
		_flying = {}
	if view != null:
		view.look(state_, old)


func draw(age: float) -> void:
	if view != null:
		view.draw(age)


func mend() -> void:
	if view != null:
		view.mend()
