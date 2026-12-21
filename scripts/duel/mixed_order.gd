extends Node
## An opening flourish along a real Lab Bolt's sweep. No new ray, hit,
## controller, target acquisition or collision body. Only the release
## direction and distance are used. At the end it flies straight again.
##
## The 39 reversible contact ties in the phase 8 probe form a complete
## nine-school group plus three isolated pairs. Flight is optional whenever
## the expanded lane is crowded. Never curve around an obstacle by design.
const CORE := ["lightning", "psychic", "shadow", "telekinesis", "levitation",
	"time", "gravity", "space", "size"]
const PAIRS := {"air":"sound", "animation":"beasts", "alchemy":"chaos"}

# Right and up in SolidPieces.basis_fwd(). Each school tugs toward its
# own pole. Reversing the pair reflects the path through the release line.
const POLE := {
	"levitation": Vector2(0, 1), "gravity": Vector2(0, -1),
	"space": Vector2(1, 0), "telekinesis": Vector2(-1, 0),
	"size": Vector2(0.54, -0.84), "lightning": Vector2(0.81, 0.59),
	"psychic": Vector2(-0.74, 0.67), "shadow": Vector2(-0.59, -0.81),
	"time": Vector2(-0.31, 0.95), "air": Vector2(1, 0.4),
	"sound": Vector2(0, -0.25), "animation": Vector2(1, 0.32),
	"beasts": Vector2(-1, -0.24), "alchemy": Vector2(0, 1),
	"chaos": Vector2(0.75, -0.82),
}

# At 12 m the largest offset is 26.4 cm. Even at the minimum range the
# straight tail has room to reach a torso, a ward or the targeted surface.
const SPAN_M := 6.0
const SHARE := 0.64
const BOW := 0.044
const MIN_M := 4.25
const DRIVER := "MixedOrder"
var _lab
var _flights: Array[Flight] = []
var _shape := SphereShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()


static func signature(first: String, second: String) -> Vector2:
	if first == second:
		return Vector2.ZERO
	if not (first in CORE and second in CORE) and PAIRS.get(first) != second and PAIRS.get(second) != first:
		return Vector2.ZERO
	var a: Vector2 = POLE[first]
	var b: Vector2 = POLE[second]
	return (a - b).normalized()


# Dimensionless transverse offset at distance travelled / flourish length.
# The angular component is the same in either order, for equal path lengths.
static func offset(first: String, second: String, u: float) -> Vector2:
	if u <= 0.0 or u >= 1.0:
		return Vector2.ZERO
	var theta := 0.0
	if first == "lightning" or second == "lightning":
		theta = 0.53 * sin(2.0 * TAU * u)
	elif first == "time" or second == "time":
		theta = 0.81 * sin(TAU * u)
	elif first == "shadow" or second == "shadow" or first == "psychic" or second == "psychic":
		theta = -0.67 * sin(TAU * u)
	elif first == "space" or second == "space" or first == "telekinesis" or second == "telekinesis":
		theta = (0.5 - u) * 2.18
	elif first == "chaos" or second == "chaos":
		theta = 0.46 * sin(TAU * u) + 0.33 * sin(TAU * 2.0 * u)
	var window := sin(PI * u)
	return signature(first, second).rotated(theta) * (BOW * window * window)


# Keep the last velocity we actually wrote. If another system changes
# velocity, interrupts the sweep, or translates the body, it owns the shot.
class Flight:
	var p: SolidPieces.Piece
	var second: String
	var original: Vector3
	var frame: Basis
	var speed: float
	var range_m: float
	var span := 0.0
	var start_age := -1.0
	var age := 0.0
	var pos: Vector3
	var vel: Vector3

	func _init(piece: SolidPieces.Piece, payload: String, point: Vector3) -> void:
		p = piece
		second = payload
		pos = p.pos
		original = p.vel
		vel = original
		speed = original.length()
		frame = SolidPieces.basis_fwd(original)
		range_m = (point - pos).dot(-frame.z)

	func intact() -> bool:
		if p.state != SolidPieces.FLY or p.contacts > 0 or p.ward_hit or p.has_meta(&"space_crossed") \
				or p.vel != vel or p.age < age or p.g != 0.0 or p.drag != 0.0:
			return false
		var expected := pos + vel * (p.age - age)
		return p.pos.distance_squared_to(expected) < 0.000001


# Integrate transverse displacement by finite differences. Adjacent samples
# cancel exactly at the two ends, even when a physics tick straddles the end.
# The remaining length, not a speed boost, pays for the forward displacement.
static func advance(f: Flight, dt: float) -> bool:
	if not f.intact() or dt <= 0.0:
		return false
	if f.start_age < 0.0:
		# A shot created after our turn may already have travelled one step.
		var remaining := f.range_m - f.speed * f.p.age
		if remaining < MIN_M or f.speed <= 0.0:
			return false
		f.span = minf(SPAN_M, remaining * SHARE)
		f.start_age = f.p.age
	var s := (f.p.age - f.start_age) * f.speed
	if s >= f.span:
		f.p.vel = f.original
		f.p.basis = f.frame
		return false
	var ds := dt * f.speed
	var a := offset(f.p.school, f.second, s / f.span)
	var b := offset(f.p.school, f.second, (s + ds) / f.span)
	var cross_step := (b - a) * f.span
	var ahead := sqrt(maxf(0.0, ds * ds - cross_step.length_squared()))
	var next := f.frame * Vector3(cross_step.x, cross_step.y, -ahead)
	f.vel = next.normalized() * f.speed
	f.pos = f.p.pos
	f.age = f.p.age
	f.p.vel = f.vel
	f.p.basis = SolidPieces.basis_fwd(f.vel)
	return true


static func track(lab, p: SolidPieces.Piece, second: String, point: Vector3) -> void:
	if p == null or p.age != 0.0 or p.form != "bolt" or not p.has_meta(&"school_trial") \
			or not point.is_finite() or signature(p.school, second).is_zero_approx():
		return
	var duel: DuelMatch = lab.duel
	if not is_instance_valid(duel) or duel.networked or duel.opts.get("ranked", false) \
			or not duel.opts.get("school_lab", false) or not lab._active() or not lab._live(p.caster) \
			or p.caster.slot != 0 or p not in duel.court.solid.pieces:
		return
	var flight := Flight.new(p, second, point)
	if flight.range_m < MIN_M or not flight.intact():
		return
	var driver = lab.get_node_or_null(DRIVER)
	if driver == null:
		driver = new()
		driver.name = DRIVER
		lab.add_child(driver)
	driver._enqueue(flight)


func _ready() -> void:
	_lab = get_parent()
	process_physics_priority = _lab.duel.court.solid.process_physics_priority - 1
	_query.shape = _shape
	_query.collision_mask = SolidPieces.mask()
	set_physics_process(false)


func _enqueue(f: Flight) -> void:
	if _flights.size() >= int(_lab.cfg.max_tracked):
		return
	for other in _flights:
		if other.p == f.p:
			return
	_flights.append(f)
	set_physics_process(true)


# One conservative corridor check at the start. A real sweep still runs for
# every segment and can meet a new obstacle, ward, portal or another spell.
func _open(f: Flight) -> bool:
	var sp: SolidPieces = _lab.duel.court.solid
	var span := minf(SPAN_M, f.range_m * SHARE)
	_shape.radius = maxf(f.p.radius, f.p.half.length()) + span * BOW
	_query.exclude = sp._excluded(f.p)
	_query.transform = Transform3D(Basis.IDENTITY, f.pos)
	_query.motion = Vector3.ZERO
	var world := sp.get_world_3d().direct_space_state
	if not world.intersect_shape(_query, 1).is_empty():
		return false
	_query.motion = -f.frame.z * span
	var hit := world.cast_motion(_query)
	return hit.size() == 2 and hit[0] >= 1.0


func _physics_process(dt: float) -> void:
	if not _lab._active():
		_flights.clear()
	for i in range(_flights.size() - 1, -1, -1):
		var f := _flights[i]
		if not f.intact() or (f.start_age < 0.0 and not _open(f)) or not advance(f, dt):
			_flights.remove_at(i)
	if _flights.is_empty():
		set_physics_process(false)
