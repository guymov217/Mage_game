extends "res://scripts/ordan/maps/map_thing.gd"
## The ice cutters' tripod on the lake, and in its tongs two tonnes of clear ice with the lantern's light standing in it.
## Whoever is thrown into it leaves a white star in the block; one arm of the tongs slips and the block hangs by a single point;
## it falls. One boom under the whole lake, the lantern out, white cracks between everybody's boots, and nothing. Then the lake
## rears up along the cracks, slab after slab from the middle outward, black water running off them; the tripod folds in among
## them, and last one clear piece with the star in it slides across the ice and stops before who threw him.
## Look: ice_block_view.gd. Page: docs/tech/map_things.md.
##   answers   ice on it before it falls: it stays up there. The white outlines on the floor: off them (half a second before the
##             first slab, more than one before the last). Fire on the tongs: it falls at once. What stands breaks, and melts.
##   who goes  the slabs all lie to one side of their cracks, so that between two cracks a lane stays free: every seat looks
##             down one, and he who was thrown comes to lie in one.
const View := preload("res://scripts/ordan/maps/things/ice_block_view.gd")
const STAR := 32                                  # `extra` carries: where the star is (face 0..3 x across 0..2 x up 0..1); once the
const HELD := 32                                  #   block is down, where its last piece goes (lane 0..7 x how far 0..3)
const MASK := 64                                  #   + this: ice took hold of it; + 64 x a bit for each slab that is broken
const HALF := Vector3(0.6, 0.75, 0.6)             # of the block
const TOOTH := 0.40                               # the tongs' teeth, above its middle
const THICK := 0.24                               # of the lake's ice
const FOOT_R := 1.95                              # the tripod's feet
const APEX := 4.6
const SNAP := 0.46                                # a leg breaks here (share of it, from its foot)
const PIT := 30                                   # the number of the block's own hole (FrozenLake.tear)
const PIT_R := 0.82
## Cracks and slabs for so many seats: every seat looks down the free lane between two.
const CRACKS := {2: 6, 3: 6, 4: 8, 5: 5, 6: 6, 7: 7, 8: 8}
## The rings: [middle from the centre, length along the crack, width of the slab: so high it stands].
const THREE := [[1.74, 0.92, 0.92], [3.02, 1.30, 1.18], [4.34, 1.02, 0.98]]
const TWO := [[2.06, 0.88, 0.90], [3.30, 1.24, 1.14]]
## Where it stands off the middle of the hall (map_things.gd): its legs' bearings from that way, degrees, so that neither they nor
## the block hide anybody from anybody (found by trying them all; test_thing_ice_block_people measures it).
const LEGS := {4: [-46.6, 101.2, -177.1], 6: [-163.5, -47.7, 45.3], 8: [162.1, -69.6, 34.3]}
const PIECE := 0.56
const HEAP := 1.1                                 # so high what is left of it in the middle stops people
const FOLDS := 1.0                                # the tripod has come to rest so long after it began to fall
const STOPS := [2.5, 3.3, 4.2, 5.2]

var view: Node3D
var slabs: Array = []                             # {ring, crack, at (its hinge's frame, flat), long, wide, tilt, order}
var cracks: Array = []                            # each one's bearing, radians
var lanes: Array = []                             # the bearing of the middle of the free lane after each crack
var feet: Array = []                              # the legs' bearings
var yaw := 0.0                                    # the block's own
var _first := 1                                   # shells: the block, the heap, six halves of legs, the slabs, the last piece
var _open := {}                                   # slab -> its hole is there
var _hurt := {}                                   # (host) slab -> what it took
var _thrower := -1                                # (host)
var _out := Vector3.BACK                          # (host) the face he is on
var _read := 0.0
var _last := -1.0
var _under: Array = []                            # (host) whoever is sliding out of it: {f, out, from, goal, in_s, clear}
var _half: Array = []                             # of each solid: half its box; the heap: its radius, half its height, -1
var _drip: Array = []                             # (host) what the black water has still to soak: [f, part, its cloth]
var _looking := {}
var _picked := false
var _lay := {}                                    # (host) slot -> he has been down, and is looked at for so long after he stands


static func num(key: String) -> float:
	return float(Tuning.value("party.ice_block")[key])


static func dir(a: float) -> Vector3:
	return Vector3(sin(a), 0.0, cos(a))


func build() -> void:
	extra_most = float(MASK * (1 << 18) - 1)
	room = Vector3(4.2, 2.6, 4.2)
	tail_s = 8.0
	marks = false                                 # (nobody is hurt by its fall; the slabs draw their own outlines)
	_lay_out()
	add_shell(box(HALF * 2.0), Transform3D.IDENTITY, "ice")
	add_shell(drum(0.95, HEAP), Transform3D(Basis.IDENTITY, Vector3.UP * HEAP * 0.5), "ice")
	for k in 3:
		for h in 2:
			add_shell(box(Vector3(0.2, leg_long(h), 0.2)), Transform3D.IDENTITY, "wood")
	_first = shells.size()
	for s: Dictionary in slabs:
		add_shell(box(Vector3(s.wide, THICK, s.long)), Transform3D.IDENTITY, "ice")
	add_shell(box(Vector3.ONE * PIECE), Transform3D.IDENTITY, "ice")
	for i in range(_first, shells.size()):
		shells[i].stand(false)
	_half = [HALF, Vector3(0.95, HEAP * 0.5, -1.0)]
	for i in range(2, _first):
		_half.append(Vector3(0.1, leg_long(i % 2) * 0.5, 0.1))
	for s: Dictionary in slabs:
		_half.append(Vector3(s.wide, THICK, s.long) * 0.5)
	_half.append(Vector3.ONE * PIECE * 0.5)
	if board.court.get("ice") != null:
		board.court.ice.changed.connect(_thawed)
	if drawn:
		view = View.new()
		add_child(view)
		view.setup(self)


## Where the cracks run and the slabs lie: from the seats alone, the same on every machine. What would rise into a beacon or a wall
## of this room is left out.
func _lay_out() -> void:
	var seats: Array = board.court.spawns
	var n: int = CRACKS.get(seats.size(), 6)
	var step := TAU / n
	var rings: Array = THREE if n <= 6 else TWO
	var inner := float(rings[0][2]) / float(rings[0][0])
	var lane := (inner + step) * 0.5
	var toward: Vector3 = (seats[seats.size() - 1] as Marker3D).position
	var from := atan2(toward.x, toward.z) - lane
	if seats.size() == 2:
		# (Off the middle the two seats are no whole number of cracks apart: between them, and clear of the two beacons.)
		from = -atan2(absf(toward.x), toward.z - position.z) - lane + 0.03
	var rng := RandomNumberGenerator.new()
	rng.seed = 1931
	# (Off the middle of a hall with more seats, map_things.gd: the lanes still lead to the seats, those to the near ones further apart.)
	var far: float = (seats[0] as Marker3D).position.length()
	for k in n:
		lanes.append(fposmod(from + step * k + lane, TAU))
		if seats.size() > 2:
			var to := dir(lanes[k]) * far - position
			lanes[k] = fposmod(atan2(to.x, to.z), TAU)
	var aside := atan2(position.x, position.z)        # (in a hall where it stands off the middle)
	yaw = aside + PI * 0.25 if LEGS.has(seats.size()) else float(lanes[0]) + 0.62
	var solid := _standing()
	var gaps := []                                    # from each lane to the next, and how much narrower the slab between them is for it
	for k in n:
		gaps.append(fposmod(float(lanes[(k + 1) % n]) - float(lanes[k]), TAU))
	var narrow := []
	for k in n:
		var gap: float = gaps[(k + n - 1) % n]
		narrow.append(minf(1.0, gap / step))
		cracks.append(fposmod(float(lanes[k]) - (inner * float(narrow[k]) + gap) * 0.5, TAU))
	for r in rings.size():
		for k in n:
			var ring: Array = rings[r]
			var a: float = cracks[k]
			var wide := float(ring[2]) * float(narrow[k]) * rng.randf_range(0.95, 1.03)
			var long := float(ring[1]) * rng.randf_range(0.93, 1.03)
			var turn := rng.randf_range(-0.07, 0.07)
			var tilt := deg_to_rad(rng.randf_range(58.0, 69.0))
			var out := dir(a)
			var at := Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out) * Basis(Vector3.UP, turn), out * float(ring[0]) + Vector3.UP.cross(out) * 0.03)
			var own := _plate(at, wide, long, 0.12)
			if solid.any(func(p: PackedVector2Array) -> bool: return not Geometry2D.intersect_polygons(own, p).is_empty()):
				continue
			slabs.append({"ring": r, "crack": k, "at": at, "long": long, "wide": wide, "tilt": tilt})
	if LEGS.has(seats.size()):
		feet = (LEGS[seats.size()] as Array).map(func(a: float) -> float: return aside + deg_to_rad(a))
		return
	# The tripod stands beside three of the cracks, as evenly as it can, and out of the seats' own lanes as far as that goes.
	var theirs := {}
	for s: Marker3D in seats:
		var d: Vector3 = s.position - position
		for k in n:
			if absf(angle_difference(atan2(d.x, d.z), lanes[k])) < 0.25:
				theirs[k] = true
	var best := INF
	var of := []
	for a in n:
		for b in range(a + 1, n):
			for c in range(b + 1, n):
				var apart := [fposmod(float(cracks[b]) - float(cracks[a]), TAU), fposmod(float(cracks[c]) - float(cracks[b]), TAU), fposmod(float(cracks[a]) - float(cracks[c]), TAU)]
				var bad := 1.0 * (int(theirs.has(a)) + int(theirs.has(b)) + int(theirs.has(c))) + 9.0 * maxf(0.0, float(apart.max()) - 2.63) + 0.2 * (float(apart.max()) - float(apart.min())) / step
				if bad < best - 0.001:
					best = bad
					of = [a, b, c]
	for k: int in of:
		feet.append(float(cracks[k]) + float(rings[0][2]) / FOOT_R + 0.10)


## The floor a slab covers, in this thing's frame.
static func _plate(at: Transform3D, wide: float, long: float, more := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c: Vector2 in [Vector2(-more, -0.5), Vector2(wide + more, -0.5), Vector2(wide + more, 0.5), Vector2(-more, 0.5)]:
		var p := at * Vector3(c.x, 0, c.y * (long + 2.0 * more))
		out.append(Vector2(p.x, p.z))
	return out


func _standing() -> Array:
	var out := []
	for b: Node in board.court.get_children():
		if not b is Breakable or b.has_meta(&"map_thing"):
			continue
		for cs: Node in b.get_children():
			if not cs is CollisionShape3D:
				continue
			var at: Transform3D = transform.affine_inverse() * (b as Node3D).transform * (cs as Node3D).transform
			var poly := PackedVector2Array()
			var s: Shape3D = cs.shape
			if s is BoxShape3D:
				for c: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
					var p: Vector3 = at * Vector3(c.x * s.size.x, 0, c.y * s.size.z)
					poly.append(Vector2(p.x, p.z))
			elif s is CylinderShape3D:
				for i in 8:
					var p: Vector3 = at * (dir(TAU * i / 8.0) * s.radius * 1.08)
					poly.append(Vector2(p.x, p.z))
			if not poly.is_empty():
				out.append(poly)
	return out


## A guest hears of what changed in the row between two states (a slab broken, where the last piece goes) as it comes.
func _process(_dt: float) -> void:
	if extra != _read:
		_read = extra
		pose(board.age_of(self))


# ----------------------------------------------------------------------------------------------------- its row, read

## The star's middle on the block, in the block's own frame, and the way out of that face.
func star() -> Array:
	var s := int(extra) % STAR % 24
	var out := dir(PI * 0.5 * (s / 6))
	var across := Vector3.UP.cross(out)
	return [out * HALF.x + across * [-0.22, 0.0, 0.22][s % 6 / 2] + Vector3.UP * [-0.20, 0.12][s % 2], out]


func held_up() -> bool:
	return int(extra) & HELD != 0


func broken(i: int) -> bool:
	return int(extra) / MASK & (1 << i) != 0


## Which arm of the tongs still holds: that on his side where it can, so that the block drops away from him.
func arm() -> float:
	var out: Vector3 = star()[1]
	if absf(out.x) > 0.5:
		return signf(out.x)
	return 1.0 if (Basis(Vector3.UP, -yaw) * way()).x <= 0.0 else -1.0


func play_s() -> float:
	return num("held_s") if held_up() else num("end_s")


## When the slab `i` rises.
func rears(i: int) -> float:
	var s: Dictionary = slabs[i]
	return num("rear_s") + num("ring_s") * int(s.ring) + num("order_s") * turn_of(s.crack)


## The cracks go one after the other: first the one that runs back along the throw.
func turn_of(crack: int) -> int:
	var back := atan2(-way().x, -way().z)
	var mine := absf(angle_difference(back, cracks[crack]))
	var n := 0
	for k in cracks.size():
		var far := absf(angle_difference(back, cracks[k]))
		n += int(far < mine - 0.0001 or (absf(far - mine) <= 0.0001 and k < crack))
	return n


# -------------------------------------------------------------------------------------------------------- where it all is

## The block's middle and how it hangs, in this thing's frame (until it is down).
func block(age: float) -> Transform3D:
	var base := Transform3D(Basis(Vector3.UP, yaw), Vector3.UP * (num("foot_m") + HALF.y))
	if state == READY:
		return base
	if state == LOOSE:
		return _hung(base, 0.05, 1.0)
	var s := arm()
	# The blow: it hardly moves. Then the tooth is out, and it swings down to one side of the other.
	var nudge := way() * 0.05 * exp(-3.0 * age) * sin(9.0 * age)
	var u := maxf(0.0, age - num("slip_s"))
	var tilt := 0.0
	if u > 0.0:
		tilt = 0.50 * (1.0 - exp(-5.5 * u) * cos(12.0 * u)) + 0.14 * minf(u / (num("fall_s") - num("slip_s")), 1.0)
	if held_up():
		return _hung(Transform3D(base.basis, base.origin + nudge), 0.42 * minf(1.0, tilt / 0.42), s)
	if age < num("fall_s"):
		return _hung(Transform3D(base.basis, base.origin + nudge), tilt, s)
	var from := _hung(base, 0.64, s)
	var t := minf(age, num("land_s")) - num("fall_s")
	var k := t / (num("land_s") - num("fall_s"))
	var low := 0.72
	return Transform3D(base.basis * Basis(Vector3.BACK, s * lerpf(0.64, 0.28, k)), Vector3(from.origin.x * (1.0 - 0.6 * k), lerpf(from.origin.y, low, k * k), from.origin.z * (1.0 - 0.6 * k)))


## Hanging by the tooth on the side `s`, tilted by `a`.
static func _hung(base: Transform3D, a: float, s: float) -> Transform3D:
	var p := Vector3(HALF.x * s, TOOTH, 0)
	return base * Transform3D(Basis(Vector3.BACK, a * s), p - Basis(Vector3.BACK, a * s) * p)


static func leg_long(half: int) -> float:
	return Vector2(FOOT_R - 0.1, APEX).length() * ([SNAP, 1.0 - SNAP][half])


## Half a leg (0: the lower one), its middle and its own up, at `age`.
func leg(k: int, half: int, age: float) -> Transform3D:
	var out := dir(feet[k])
	var foot := out * FOOT_R
	var top := out * 0.1 + Vector3.UP * APEX
	var side := Vector3.UP.cross(out)
	var mid := foot.lerp(top, SNAP)
	var stood := _rod(foot, mid, side) if half == 0 else _rod(mid, top, side)
	var t := age - num("fold_s") - 0.07 * k
	if not state in [ACTIVE, SPENT] or held_up() or t <= 0.0:
		if state in [ACTIVE, SPENT] and not held_up() and age > num("land_s"):
			# (The boom went through it: it has shifted, and groans.)
			stood.origin += side * 0.03 * sin(k * 2.0 + 1.0)
		return stood
	var long := leg_long(half)
	if half == 0:
		# The lower half falls inward about its foot, until it lies on what is left of the block.
		var rest := asin(clampf((0.78 + 0.13 * k) / long, 0.0, 1.0))
		var was := (mid - foot).angle_to(-out)
		var a := maxf(rest, was - 4.2 * t * t) + 0.05 * exp(-7.0 * t) * sin(20.0 * t)
		return _rod(foot, foot + (-out * cos(a) + Vector3.UP * sin(a)) * long, side)
	# The upper one comes down across it.
	var lie := dir(float(feet[k]) + [1.15, 1.45, 0.95][k])
	var at: Vector3 = lie * [0.16, -0.12, 0.22][k] + Vector3.UP * [0.98, 1.10, 1.02][k]
	var slope: float = [0.30, -0.24, 0.40][k]
	var along := (lie * cos(slope) + Vector3.UP * sin(slope)) * long * 0.5
	var end := _rod(at - along, at + along, Vector3.UP.cross(lie))
	var fall := sqrt((stood.origin.y - at.y) / 4.9)
	var q := clampf(t / fall, 0.0, 1.0)
	var spin := stood.basis.get_rotation_quaternion().slerp(end.basis.get_rotation_quaternion(), q * q)
	var after := maxf(0.0, t - fall)
	return Transform3D(Basis(spin) * Basis(Vector3.RIGHT, 0.06 * exp(-6.0 * after) * sin(22.0 * after)),
		Vector3(lerpf(stood.origin.x, at.x, q), lerpf(stood.origin.y, at.y, q * q) + 0.10 * exp(-6.0 * after) * absf(sin(11.0 * after)), lerpf(stood.origin.z, at.z, q)))


static func _rod(a: Vector3, b: Vector3, side: Vector3) -> Transform3D:
	var y := (b - a).normalized()
	var x := (side - y * side.dot(y)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)


## A slab: how far it is up (radians), and its hinge's frame then. It trembles before it goes, and rocks once it stands.
func lift(i: int, age: float) -> float:
	if not state in [ACTIVE, SPENT] or held_up():
		return 0.0
	var s: Dictionary = slabs[i]
	var t := age - rears(i)
	if t <= 0.0:
		var near := clampf(1.0 + t / 0.34, 0.0, 1.0)
		return near * near * (0.045 + 0.012 * sin(age * 57.0 + i))
	var u := clampf(t / num("rise_s"), 0.0, 1.0)
	var after := maxf(0.0, t - num("rise_s"))
	return lerpf(0.05, s.tilt, 1.0 - pow(1.0 - u, 2.3)) + 0.07 * exp(-4.5 * after) * sin(13.0 * after)


func slab(i: int, age: float) -> Transform3D:
	var s: Dictionary = slabs[i]
	var a := lift(i, age)
	return (s.at as Transform3D) * Transform3D(Basis(Vector3.BACK, a), Vector3.DOWN * 0.10 * smoothstep(0.1, 0.9, a))


## The last piece, its middle: on the heap, over its edge, and along the lane with an even braking; it turns once.
func piece(age: float) -> Transform3D:
	var top := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3(0.5, 0, 0.8).normalized(), 0.35), Vector3(0.0, 1.02, 0.0))
	var t := age - num("slide_s")
	if t <= 0.0:
		return top
	var goal := int(extra) % STAR
	var a: float = lanes[mini(goal / 4, lanes.size() - 1)]
	var out := dir(a)
	var stop: float = STOPS[goal % 4]
	const HOP := 0.34
	const EDGE := 1.15
	var flat := Basis(Vector3.UP, a + 0.35)
	if t < HOP:
		var k := t / HOP
		return Transform3D(Basis(top.basis.get_rotation_quaternion().slerp(Basis(Vector3.UP, a + 0.35 - TAU).get_rotation_quaternion(), k)),
			out * EDGE * k + Vector3.UP * (lerpf(top.origin.y, PIECE * 0.5, k * k)))
	var u := clampf((t - HOP) / num("glide_s"), 0.0, 1.0)
	var gone := 1.0 - (1.0 - u) * (1.0 - u)
	return Transform3D(flat * Basis(Vector3.UP, TAU * (gone - 1.0)), out * lerpf(EDGE, stop, gone) + Vector3.UP * PIECE * 0.5)


func pose(age: float) -> void:
	var on := state in [ACTIVE, SPENT]
	var down := on and not held_up() and age >= num("land_s")
	_put(0, block(age), not down)
	_put(1, Transform3D(Basis.IDENTITY, Vector3.UP * HEAP * 0.5), down)
	for k in 3:
		for h in 2:
			# (Nobody is struck by what falls in: it is solid again when it lies.)
			_put(2 + k * 2 + h, leg(k, h, age), not down or age < num("fold_s") or age >= num("fold_s") + FOLDS)
	for i in slabs.size():
		var up := on and not held_up() and age >= rears(i)
		_put(_first + i, slab(i, age) * Transform3D(Basis.IDENTITY, Vector3(slabs[i].wide * 0.5, -THICK * 0.5, 0)), up and not broken(i))
		if up and not _open.has(i):
			_open[i] = true
			_tear(i, (slabs[i].at as Transform3D).translated_local(Vector3(slabs[i].wide * 0.5, 0, 0)), Vector2(slabs[i].wide, slabs[i].long) * 0.5 - Vector2.ONE * 0.05)
	_put(shells.size() - 1, piece(age), down and age >= num("slide_s") + 0.34 + num("glide_s"))
	if down and not _open.has(PIT):
		_open[PIT] = true
		_tear(PIT, Transform3D.IDENTITY, Vector2.ONE * PIT_R * 0.8)
	if not down and not _open.is_empty():
		_open.clear()
		if board.court.has_method("mend_holes"):
			board.court.mend_holes()


func _put(i: int, at: Transform3D, on: bool) -> void:
	var b: Breakable = shells[i]
	if not is_instance_valid(b):
		return
	if on:
		b.global_transform = global_transform * at
	if b.standing() != on:
		b.stand(on)


func _tear(id: int, at: Transform3D, half: Vector2) -> void:
	if board.court.has_method("tear"):
		board.court.tear(id, global_transform * at, half)


func danger(age: float) -> Array:
	if held_up():
		return []
	var out := []
	if age < num("land_s"):
		out.append({"at": global_position, "r": 1.3})
	if age > num("fall_s"):
		for i in slabs.size():
			if age < rears(i) + num("rise_s"):
				var s: Dictionary = slabs[i]
				var mid: Vector3 = Vector3(s.wide * 0.5, 0, 0)
				out.append({"from": global_transform * (s.at * (mid + Vector3.FORWARD * s.long * 0.3)), "to": global_transform * (s.at * (mid + Vector3.BACK * s.long * 0.3)), "r": s.wide * 0.5 + 0.12})
	return out


# ------------------------------------------------------------------------------------------------------- the host's

func armed(hit: Dictionary) -> void:
	_thrower = int(hit.get("thrower", -1))
	_last = -1.0
	_forget_people()
	_hurt.clear()
	_picked = false
	var f: Fighter = hit.f if hit.has("f") else null
	var at := Basis(Vector3.UP, -yaw) * ((Knockback.com(f) if f != null else hit.at as Vector3) - global_position)
	var face := posmod(roundi(atan2(at.x, at.z) / (PI * 0.5)), 4)
	var out := dir(PI * 0.5 * face)
	_out = Basis(Vector3.UP, yaw) * out
	var x := at.dot(Vector3.UP.cross(out))
	extra = float(face * 6 + (0 if x < -0.13 else (2 if x > 0.13 else 1)) * 2 + int(at.y > num("foot_m") + HALF.y))


## He is stopped dead by two tonnes: flat against the face he came to, his own pose, for a moment.
func took(f: Fighter, _hit: Dictionary) -> void:
	if not board.hold(self, f, 0.8):
		return
	var rel: Dictionary = board.holds[f.get_instance_id()].rel
	var across := Vector3.UP.cross(_out)
	var mid := (rel[f.torso] as Transform3D).origin
	var x := clampf(mid.dot(across), -0.26, 0.26) - mid.dot(across)
	for q: VoxelPart in rel:
		var at: Transform3D = rel[q]
		var deep := at.origin.dot(_out) - mid.dot(_out)
		var to := HALF.x + 0.16 + clampf(deep, -0.08, 0.6) * 0.5
		at.origin += across * x + _out * (to - at.origin.dot(_out))
		rel[q] = at


func step(age: float, dt: float) -> void:
	for h: Dictionary in board.holds.values():
		if h.thing != self:
			continue
		if age >= num("stick_s"):
			_slide_off(h.f)
			continue
		for q: Variant in h.rel:
			if is_instance_valid(q) and not q.severed:
				var off: Vector3 = global_transform * (h.rel[q] as Transform3D).origin - (q as VoxelPart).global_position
				q.linear_velocity = q.linear_velocity.lerp((off * 18.0).limit_length(num("slam_mps")), minf(1.0, dt * 50.0))
	if not held_up():
		for i in slabs.size():
			if _past(rears(i), age) and not broken(i):
				_tip(i, false)
		if not _picked and age >= num("pick_s"):
			_picked = true
			extra += _where_to() - int(extra) % STAR
	_lead_out(age, dt)
	_eyes(age)
	_last = age


func _past(at: float, age: float) -> bool:
	return age >= at and _last < at


## Off the ice and away from under it, to where nothing will rise: the nearest lane.
func _slide_off(f: Fighter) -> void:
	board.release(f, _way_off(f))


func _way_off(f: Fighter) -> Vector3:
	var c := Knockback.com(f) - global_position
	var a := atan2(c.x, c.z)
	var best := INF
	var to := Vector3.ZERO
	for k in cracks.size():
		var far := absf(angle_difference(a, lanes[k]))
		if far < best:
			best = far
			to = dir(float(lanes[k]) + 0.03) * num("lie_m")
	return ((to - c).slide(Vector3.UP) / 0.55).limit_length(num("off_mps"))


## The slab `i` goes up: who stands on it is thrown off it over its foot, as far as it is to there, and soaked. It says so a good
## half second before (the white outline). The Ward takes the blow of it; out of its way he slides all the same.
func _tip(i: int, over: bool) -> void:
	var s: Dictionary = slabs[i]
	var here := (global_transform * (s.at as Transform3D)).affine_inverse()
	var off := -(global_basis * (s.at as Transform3D).basis.x)
	for w: Wizard in board.court.wizards:
		var f := w.f
		if not f.alive or f.torso == null or f.untouchable:
			continue
		var on := false
		for q: VoxelPart in f.parts:
			if is_instance_valid(q) and not q.severed and not on:
				var p := here * q.global_position
				on = p.y < 1.25 and p.x > -0.12 and p.x < float(s.wide) + 0.16 and absf(p.z) < float(s.long) * 0.5 + 0.12
		if not on:
			continue
		var thrown := false
		if not over:
			var mps: Array = Tuning.value("party.ice_block").tip_mps
			var far := ((here * Knockback.com(f)).x + 0.5) / 0.36
			var how: String = board.push(f, off * clampf(far, float(mps[0]), float(mps[2])) + Vector3.UP * float(mps[1]), f.torso.global_position - off + Vector3.DOWN * 0.6, true)
			thrown = how == "fell"
			board.log_.append({"what": "slab", "slot": f.slot, "t": board._match.clock, "how": how, "slab": i})
			_soak(f)
		_slides(f, off, rears(i) + (num("rise_s") if thrown else 0.0))
		board._through(f, shells[_first + i], true)


## The black water runs over him: one part of him in a step, from his boots up (all of them at once took as long as a whole frame has).
func _soak(f: Fighter) -> void:
	var parts: Array = f.parts.filter(func(q: Variant) -> bool: return is_instance_valid(q) and not q.severed)
	parts.sort_custom(func(a: VoxelPart, b: VoxelPart) -> bool: return a.global_position.y < b.global_position.y)
	for q: VoxelPart in parts:
		if _drip.any(func(d: Array) -> bool: return is_same(d[1], q)):
			continue
		if board.court.matter != null:
			_drip.append([f, q, false])
		if board.court.cloth != null:
			_drip.append([f, q, true])


func _run_off() -> void:
	while not _drip.is_empty():
		var d: Array = _drip.pop_front()
		if not is_instance_valid(d[0]) or not is_instance_valid(d[1]) or d[1].severed:
			continue
		if d[2]:
			ClothLayer.soak(d[0], d[1], d[1].global_position, 1.0)
		else:
			board.court.matter.wet_part(d[1], 1.0)
		return


# ------------------------------------------------------------------------------------- ice pushes, it never puts anybody anywhere
# While something of it comes down, comes up or slides, whoever is where it will lie slides out of there over the ice, as fast as a
# hard shove and no faster, the shortest way to where he touches none of it. He passes through it meanwhile, and it is solid to him
# again as soon as he is clear. A slab that still has him in it after a moment goes to pieces round him. What lies still is ordinary
# ice: who walks or flies against it stops at it.

## From when on a solid of it makes people go, and until when; [INF, INF]: never (the block as it hangs).
func _comes(i: int) -> Array:
	if i == 1:
		return [num("land_s") - 0.5, num("land_s") + 0.15]
	if i > 1 and i < _first:
		return [num("fold_s") + 0.3, num("fold_s") + FOLDS + 0.15]
	if i >= _first and i < shells.size() - 1:
		return [INF, INF] if broken(i - _first) else [rears(i - _first), rears(i - _first) + num("rise_s") + 0.15]
	if i == shells.size() - 1:
		return [num("slide_s") + 0.34, num("slide_s") + 0.34 + num("glide_s") + 0.15]
	return [INF, INF]


## Where it will lie then (in this thing's frame); what slides: a moment ahead of it.
func _lies(i: int, age: float) -> Transform3D:
	if i == 1:
		return Transform3D(Basis.IDENTITY, Vector3.UP * HEAP * 0.5)
	if i < _first:
		return leg((i - 2) / 2, i % 2, num("fold_s") + FOLDS)
	if i < shells.size() - 1:
		var k := i - _first
		return slab(k, rears(k) + num("rise_s") + 1.0) * Transform3D(Basis.IDENTITY, Vector3(float(slabs[k].wide) * 0.5, -THICK * 0.5, 0))
	return piece(age + 0.25)


## What of it he has to keep clear of now, near him: [which, the way into its own frame, its half size]. `coming`: only what makes people go.
func _near(f: Fighter, age: float, coming: bool, far := 2.2) -> Array:
	var out := []
	var at := to_local(f.torso.global_position)
	for i in range(1, shells.size()):
		var c := _comes(i)
		var to: Transform3D
		if age >= float(c[0]) and age <= float(c[1]):
			to = _lies(i, age)
		elif not coming and (shells[i] as Breakable).standing():
			to = global_transform.affine_inverse() * (shells[i] as Node3D).global_transform
		else:
			continue
		if Vector2(to.origin.x - at.x, to.origin.z - at.z).length() < far:
			out.append([i, (global_transform * to).affine_inverse(), _half[i]])
	return out


## Him, as balls: [middle, radius], `share` of what he measures. `slim`: a few of them, as he goes through a gap.
static func _balls(f: Fighter, share: float, slim := false) -> Array:
	var out := []
	if slim and f.state == "stand":
		for up: float in [0.25, 0.75, 1.25, 1.6]:
			out.append([Vector3(f.torso.global_position.x, f.ground_level + up, f.torso.global_position.z), 0.27])
		return out
	for q: VoxelPart in f.parts:
		if not is_instance_valid(q) or q.severed or (slim and String(q.part_name).begins_with("hand")):
			continue
		var h := q.half_ext
		var long := h.max_axis_index()
		var r: float = [maxf(h.y, h.z), maxf(h.x, h.z), maxf(h.x, h.y)][long] * share
		var along := q.global_basis.orthonormalized()[long] * maxf(0.0, h[long] * share - r)
		out.append([q.global_position, r])
		if not slim and along.length() > 0.02:
			out.append([q.global_position + along, r])
			out.append([q.global_position - along, r])
	return out


## Which of `solids` a ball of his is in, `by` further on, or -1.
static func _touches(balls: Array, solids: Array, by := Vector3.ZERO, room_ := 0.0) -> int:
	for s: Array in solids:
		var to: Transform3D = s[1]
		var h: Vector3 = s[2]
		for b: Array in balls:
			var p := to * ((b[0] as Vector3) + by)
			var d := Vector3(maxf(Vector2(p.x, p.z).length() - h.x, 0.0), maxf(absf(p.y) - h.y, 0.0), 0.0) if h.z < 0.0 else (p.abs() - h).max(Vector3.ZERO)
			var r: float = float(b[1]) + room_
			if d.length_squared() < r * r:
				return s[0]
	return -1


func _sliding(f: Fighter) -> bool:
	return _under.any(func(u: Dictionary) -> bool: return is_same(u.f, f))


## He has to go: from the age `from` on (who is thrown off a slab flies first).
func _slides(f: Fighter, out: Vector3, from: float) -> void:
	for u: Dictionary in _under:
		if is_same(u.f, f):
			u.out = out
			u.from = minf(u.from, from) if u.goal != null else maxf(u.from, from)
			return
	board.log_.append({"what": "in_ice", "slot": f.slot, "t": board._match.clock, "how": f.state})
	_under.append({"f": f, "out": out, "from": from, "goal": null, "in_s": 0.0, "clear": 0, "stop_s": 0.0, "shut": []})


func _lead_out(age: float, dt: float) -> void:
	_run_off()
	var tick := Engine.get_physics_frames()
	# (A man's legs meet nothing as he rises and stands: who lay against a piece of it and gets up with them in it slides clear too.)
	if not held_up() and age >= num("land_s"):
		for w: Wizard in board.court.wizards:
			if not w.f.alive or w.f.torso == null or w.f.state != "stand":
				_lay[w.slot] = num("upright_s")
			elif _lay.has(w.slot):
				_lay[w.slot] -= dt                       # (his legs come under him only after he counts as standing)
				if float(_lay[w.slot]) < 0.0:
					_lay.erase(w.slot)
				if (tick + w.slot) % 3 == 0 and not board.held(w.f) and not _sliding(w.f) and _touches(_balls(w.f, 0.9), _near(w.f, age, false)) >= 0:
					_slides(w.f, Vector3.ZERO, age)
	if not held_up() and age >= num("land_s") - 0.5 and age < num("end_s"):
		for w: Wizard in board.court.wizards:
			var f := w.f
			if (tick + w.slot) % 3 != 0 or not f.alive or f.torso == null or board.held(f) or _sliding(f):
				continue
			var solids := _near(f, age, true)
			var i := _touches(_balls(f, 0.8), solids) if not solids.is_empty() else -1
			if i >= 0:
				var out := (f.torso.global_position - global_position).slide(Vector3.UP).normalized() if i == 1 else Vector3.ZERO
				if i >= _first and i < shells.size() - 1:
					out = -(global_basis * (slabs[i - _first].at as Transform3D).basis.x)
				_slides(f, out, age)
	for k in range(_under.size() - 1, -1, -1):
		var u: Dictionary = _under[k]
		if not is_instance_valid(u.f) or (u.f as Fighter).torso == null or not (u.f as Fighter).alive:
			_solid_again(u)
			_under.remove_at(k)
		elif age >= float(u.from) and not board.held(u.f) and _lead(u, age, dt, (tick + k) % 3 == 0):
			board.log_.append({"what": "out_of_ice", "slot": u.f.slot, "t": board._match.clock, "late": age - float(u.from), "how": u.f.state})
			_solid_again(u)
			_under.remove_at(k)


## One step of his way out. True: he is clear of all of it, and has been for a moment.
func _lead(u: Dictionary, age: float, dt: float, look_now: bool) -> bool:
	var f: Fighter = u.f
	u.in_s += dt
	if look_now:
		var solids := _near(f, age, false)
		if _touches(_balls(f, 1.0), solids, Vector3.ZERO, 0.05) < 0:
			u.clear += 1
			u.goal = null
			if int(u.clear) >= 5:
				return true
		else:
			u.clear = 0
			if u.goal == null or ((u.goal as Vector3) - f.torso.global_position).slide(Vector3.UP).length() < 0.06:
				u.goal = _way_clear(f, u.out, _near(f, age, false, 4.6), age, u.shut)
				board._apart = board._apart.filter(func(a: Array) -> bool: return not (is_same(a[0], f) and a[1] in shells))   # (from here on it is this that lets him through)
				for b: Breakable in shells:
					board._through(f, b, true)
			if float(u.in_s) > num("crumble_s"):
				var i := _touches(_balls(f, 0.5), solids)
				if i >= _first and i < shells.size() - 1 and age > float(_comes(i)[1]) - 0.15:
					_break(i - _first)
	var v := Vector3.ZERO
	var k := minf(1.0, dt * 12.0)
	if u.goal != null:
		var to := ((u.goal as Vector3) - f.torso.global_position).slide(Vector3.UP)
		v = to.normalized() * minf(num("slide_mps"), 0.8 + sqrt(40.0 * to.length()))
		k = minf(1.0, dt * 40.0)
		# (Something else is in his way after all: not there, then.)
		u.stop_s = float(u.stop_s) + dt if f.torso.linear_velocity.dot(to.normalized()) < 0.5 else 0.0
		if float(u.stop_s) > 0.2:
			u.stop_s = 0.0
			u.shut.append(u.goal)
			u.goal = null
	elif f.state != "stand" or int(u.clear) == 0:
		return false
	if f.state == "stand":
		f.reel(v, 0.1)
	# (Out of a hole first: its edge holds his boots.)
	var low := u.goal != null and ["shinL", "shinR"].any(func(n: String) -> bool:
		var shin: VoxelPart = f.by_name[n]
		return is_instance_valid(shin) and not shin.severed and shin.to_global(Vector3.DOWN * shin.half_ext.y).y < global_position.y - 0.02)
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and not q.freeze:
			var fix := (v - q.linear_velocity).slide(Vector3.UP) * k
			if low:
				fix.y = maxf(0.0, 1.5 - q.linear_velocity.y) * minf(1.0, dt * 50.0)
			q.apply_central_impulse(fix * q.mass)
	return false


## The nearest place where he touches none of it, as he stands or lies: not in a hole, not where a slab has yet to rise, nobody
## there, nothing else of the room, and rather not through another piece of it. Of two as near, that on the side `toward`.
func _way_clear(f: Fighter, toward: Vector3, solids: Array, age: float, shut: Array) -> Vector3:
	var at := f.torso.global_position
	var balls := _balls(f, 0.9, true)
	var stuck := solids.filter(func(s: Array) -> bool: return _touches(balls, [s]) < 0)   # (what he is not in now)
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = box(Vector3(0.5, 1.1, 0.5))
	ask.collision_mask = VoxelPart.LAYER_WORLD
	var own: Array[RID] = []
	for b: Breakable in shells:
		own.append(b.get_rid())
	ask.exclude = own
	var best := INF
	var to := Vector3.INF
	var see := PhysicsRayQueryParameters3D.new()
	see.collision_mask = VoxelPart.LAYER_WORLD
	see.exclude = own
	see.from = Vector3(at.x, global_position.y + 0.5, at.z)
	var turn := atan2(toward.x, toward.z)
	for ring in range(1, 24):
		var r := 0.16 * ring
		if r > best:
			break
		var close := solids.filter(func(s: Array) -> bool: return ((s[1] as Transform3D) * at).length() < r + 1.9)
		for j in 16:
			var by := dir(turn + TAU * j / 16.0) * r
			var cost := r - 0.12 * by.normalized().dot(toward)
			if cost >= best or _touches(balls, close, by, 0.08) >= 0:
				continue
			var q := at + by
			if shut.any(func(p: Vector3) -> bool: return (p - q).slide(Vector3.UP).length() < 0.4):
				continue
			if board.court.has_method("in_hole") and board.court.in_hole(q):
				cost += 0.7
			if _touches(balls, stuck, by * 0.5) >= 0:
				cost += 0.5
			for i in slabs.size():
				if age < rears(i) and not broken(i):
					var p := (global_transform * (slabs[i].at as Transform3D)).affine_inverse() * q
					if p.x > -0.2 and p.x < float(slabs[i].wide) + 0.2 and absf(p.z) < float(slabs[i].long) * 0.5 + 0.2:
						cost += 0.5
			for w: Wizard in board.court.wizards:
				if not is_same(w.f, f) and w.f.torso != null and (w.f.torso.global_position - q).slide(Vector3.UP).length() < 0.5:
					cost += 0.5
			if cost >= best:
				continue
			ask.transform = Transform3D(Basis.IDENTITY, Vector3(q.x, global_position.y + 0.75, q.z))
			see.to = Vector3(q.x, see.from.y, q.z)
			var space := get_world_3d().direct_space_state
			if space.intersect_shape(ask, 1).is_empty() and space.intersect_ray(see).is_empty():
				best = cost
				to = q
	if to == Vector3.INF:                            # (nowhere: out along the nearest lane, and what stands there goes to pieces)
		shut.clear()
		var c := (at - global_position).slide(Vector3.UP)
		var lane := dir(lanes[range(lanes.size()).reduce(func(a: int, b: int) -> int: return a if absf(angle_difference(atan2(c.x, c.z), lanes[a])) < absf(angle_difference(atan2(c.x, c.z), lanes[b])) else b)])
		to = global_position + lane * (c.length() + 0.8)
	return to


func _solid_again(u: Dictionary) -> void:
	if is_instance_valid(u.f):
		for b: Variant in shells:
			if is_instance_valid(b):
				board._through(u.f, b, false)


func _forget_people() -> void:
	for u: Dictionary in _under:
		_solid_again(u)
	_under.clear()
	_drip.clear()
	_lay.clear()


## (tests) Which solid of it he is in, or -1: it reaches into the inner half of a part of him. Who leans on a slab, or has a foot on
## its edge, is not in it.
func _caught(f: Fighter, share := 0.5) -> int:
	var space := get_world_3d().direct_space_state
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.collision_mask = VoxelPart.LAYER_WORLD
	for q: VoxelPart in f.parts:
		if not is_instance_valid(q) or q.severed:
			continue
		ask.shape = box(q.half_ext * 2.0 * share)
		ask.transform = q.global_transform.orthonormalized()
		for h: Dictionary in space.intersect_shape(ask, 8):
			var i := shells.find(h.collider)
			if i >= 0:
				return i
	return -1


## The last piece takes loose things in its way (hats, chips) before it, on every machine.
func _sweep(age: float) -> void:
	var t := age - num("slide_s")
	if t < 0.3 or t > 0.34 + num("glide_s"):
		return
	var at := piece(age)
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = box(Vector3.ONE * (PIECE + 0.1))
	ask.transform = global_transform * at
	ask.collision_mask = 0xFFFFFFFF
	var out := (global_basis * at.origin).slide(Vector3.UP).normalized()
	for h: Dictionary in get_world_3d().direct_space_state.intersect_shape(ask, 16):
		var b := h.collider as RigidBody3D
		if b == null or b.freeze or (b is VoxelPart and (b as VoxelPart).fighter != null and not (b as VoxelPart).severed):
			continue
		var side := (b.global_position - ask.transform.origin).slide(Vector3.UP).slide(out).normalized()
		b.linear_velocity = (out + side * 0.7) * (0.6 + 2.2 * (1.0 - (t - 0.34) / num("glide_s"))) + Vector3.UP * 0.2


func _physics_process(_dt: float) -> void:
	if state in [ACTIVE, SPENT] and not held_up():
		_sweep(board.age_of(self))


## (Once it is over: whoever is still on his way out of it.)
func settle(age: float, dt: float) -> void:
	_lead_out(age, dt)


## The last piece: down the lane that leads to who threw him (or else to whoever is nearest), and a step short of them.
func _where_to() -> int:
	var who: Wizard = null
	for w: Wizard in board.court.wizards:
		if not w.f.alive or w.f.torso == null:
			continue
		if w.slot == _thrower:
			who = w
			break
		if who == null or w.f.torso.global_position.distance_to(global_position) < who.f.torso.global_position.distance_to(global_position):
			who = w
	var to := (who.f.torso.global_position - global_position).slide(Vector3.UP) if who != null else -way() * 4.0
	var best := 0
	for k in cracks.size():
		if absf(angle_difference(atan2(to.x, to.z), lanes[k])) < absf(angle_difference(atan2(to.x, to.z), lanes[best])):
			best = k
	var far := 0
	var out := dir(lanes[best])
	for j in STOPS.size():
		if float(STOPS[j]) < to.length() - 1.0 and _free(out, STOPS[j]):
			far = j
	return best * 4 + far


## Nothing solid and nobody in the lane as far as `to`.
func _free(out: Vector3, to: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box(Vector3(PIECE, 0.4, to - 1.3))
	q.transform = Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), global_position + out * (to + 1.3) * 0.5 + Vector3.UP * 0.35)
	q.collision_mask = VoxelPart.LAYER_WORLD
	var own: Array[RID] = []
	for b: Breakable in shells:
		own.append(b.get_rid())
	q.exclude = own
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return false
	return board.court.wizards.all(func(w: Wizard) -> bool:
		var p: Vector3 = w.f.torso.global_position - global_position
		return not w.f.alive or p.dot(out) < 0.8 or p.dot(out) > to + 0.9 or absf(p.dot(Vector3.UP.cross(out))) > 0.55)


## Everybody's eyes: on the block; after the boom on the floor, where the white runs; then they are their own again.
func _eyes(age: float) -> void:
	for w: Wizard in board.court.wizards:
		if not w.f.alive or w.f.has_meta(&"ord_hat_hand"):
			continue
		var at: Variant = null
		if w.f.state == "stand" and not held_up() and age > 0.3 and age < num("rear_s") + 0.5 and w.f.torso.global_position.distance_to(global_position) < num("eyes_m"):
			at = to_global(Vector3.UP * 1.5)
			if age > num("land_s") + 0.25:
				at = w.f.torso.global_position.lerp(global_position, 0.4) * Vector3(1, 0, 1)
		if at != null:
			w.f.gaze = at
			_looking[w] = true
		elif _looking.has(w):
			w.f.gaze = null
			_looking.erase(w)


func aftermath(age: float, last: float, dt: float) -> void:
	_eyes(INF)
	if not held_up():
		for i in slabs.size():
			if last < rears(i) and age >= rears(i) and not broken(i):
				_tip(i, true)
	_lead_out(age, dt)


func let_go(f: Fighter) -> void:
	_slide_off(f)


func ended() -> void:
	_eyes(INF)


# ------------------------------------------------------------------------------------------------------- what answers it

## Ice before it falls: the tongs freeze to the block and it stays. Fire on it then: the last tooth melts out at once. Fire on a
## slab: it is gone in one.
func spelled(school: String, _slot: int, at: Vector3, heat: float) -> bool:
	var age: float = board.age_of(self)
	if school == "ice" and state in [READY, LOOSE]:
		return true
	if state == ACTIVE and not held_up() and age < num("fall_s") - 0.05:
		if school == "ice":
			var from: float = board.started(self)
			extra += HELD
			due = from + play_s()
			return true
		if heat > 0.0 or school == "fire":
			due -= num("fall_s") - age
			return true
	if state in [ACTIVE, SPENT] and heat > 0.0:
		var i := _slab_at(at)
		if i >= 0:
			_break(i)
			return true
	return false


## Somebody thaws the lake under a foot of it, or under the block: it goes.
func _thawed(cell: Vector2i, frozen: bool) -> void:
	if frozen or board._replica or not state in [READY, LOOSE]:
		return
	for p: Vector3 in [Vector3.ZERO, dir(feet[0]) * FOOT_R, dir(feet[1]) * FOOT_R, dir(feet[2]) * FOOT_R]:
		if board.court.ice.cell_at(to_global(p)) == cell:
			board.set_off(self, {"by": "spell", "at": to_global(p), "normal": Vector3.UP, "incoming": -dir(yaw), "speed": 2.6, "slot": int(get_meta(&"last_cast", -1))})
			return


func _slab_at(at: Vector3) -> int:
	var best := -1
	var least := 0.3
	for i in slabs.size():
		var b: Breakable = shells[_first + i]
		if not b.standing():
			continue
		var p := (b.global_transform.affine_inverse() * at).abs() - (b.whole_shape.shape as BoxShape3D).size * 0.5 if b.whole_shape != null else Vector3.ONE * 9.0
		var far := maxf(p.x, maxf(p.y, p.z))
		if far < least:
			least = far
			best = i
	return best


func bite(at: Vector3, J: float, _dir: Vector3) -> void:
	var i := _slab_at(at)
	if view != null:
		view.carve(at, bite_m(J), i)
	if i < 0 or board._replica:
		return
	_hurt[i] = float(_hurt.get(i, 0.0)) + J * J * Breakable.DAMAGE_K
	if float(_hurt[i]) >= num("slab_hp"):
		_break(i)


func _break(i: int) -> void:
	if broken(i) or board._replica:
		return
	extra += MASK * (1 << i)
	_read = extra
	pose(board.age_of(self))


func look(state_: int, old: int) -> void:
	if state_ == READY:
		_forget_people()
		_hurt.clear()
	if view != null:
		view.look(state_, old)


func draw(age: float) -> void:
	if view != null:
		view.draw(age)


func mend() -> void:
	if view != null:
		view.mend()
