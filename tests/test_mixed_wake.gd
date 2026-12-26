extends Node
const Missile := preload("res://scripts/duel/school_missile.gd")
const Impact := preload("res://scripts/duel/school_impact.gd")
const Wake := preload("res://scripts/duel/mixed_wake.gd")
const SPEED := Vector3.FORWARD * 22.0
var t


## Compare the positions delivered to the real renderers. The dummy
## driver cannot reliably read back GPU buffers. Deduplicate in a front
## view on a 2.5 cm grid, ignoring depth, vertex order and all colour.
class GridTrace:
	var cells := {}

	func add(p: Vector3) -> void:
		cells[roundi(p.x * 40.0) * 512 + roundi(p.y * 40.0)] = true

	func key() -> PackedInt32Array:
		var points := PackedInt32Array(cells.keys())
		points.sort()
		return points


class Flight extends Missile:
	var trace := GridTrace.new()

	func _put(pose: Transform3D, color: Color, power: float) -> void:
		super._put(pose, color, power)
		trace.add(pose.origin)

	func capture(dt: float, at: Vector3, flying := true) -> PackedInt32Array:
		trace.cells.clear()
		follow(dt, at, Vector3.FORWARD * 22.0, flying)
		return trace.key()


class Hit extends Impact:
	var trace := GridTrace.new()
	var edge := GridTrace.new()
	var body := false

	func _signature(id: String, u: float) -> void:
		body = true
		super._signature(id, u)
		body = false

	func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
		super._tri(a, b, c, color)
		for v: Vector3 in [a, b, c]:
			var p := _point(v)
			trace.add(p)
			if not body:
				edge.add(p)

	func capture(u: float) -> PackedInt32Array:
		trace.cells.clear()
		edge.cells.clear()
		render(u)
		return trace.key()


func _flight(a: String, b: String) -> Flight:
	var shot := Flight.new()
	add_child(shot)
	shot.set_process(false)
	shot._begin(Vector3.ZERO, SPEED, 0.10, a, b)
	for i in [1, 2]:
		shot.follow(1.0 / SPEED.length(), Vector3.FORWARD * i, SPEED, true)
	return shot


func test_every_order_has_distinct_wake_and_impact_geometry() -> void:
	var wakes := {}
	var hits := {}
	var edges := {}
	var fx := Hit.new()
	var peak := 0
	for a: String in Impact.PALETTE:
		t.check(a in Wake.EDGES, "wake for " + a)
		for b: String in Impact.PALETTE:
			var pair := a + "+" + b
			var shot := _flight(a, b)
			var wing := shot.capture(0.5 / SPEED.length(), Vector3.FORWARD * 2.5)
			t.check(wing.size() >= 12 and not wakes.has(wing), "wake " + pair + " vs " + str(wakes.get(wing, "")))
			wakes[wing] = pair
			t.check(shot._step > 0 and shot._step <= 72 and shot._wake.visible_instance_count == shot._step, "one wake batch " + pair)
			shot.free()
			fx.primary = a
			fx.secondary = b
			var shape := fx.capture(0.42)
			t.check(not hits.has(shape), "impact " + pair + " vs " + str(hits.get(shape, "")))
			hits[shape] = pair
			if a != b:
				var line := fx.edge.key()
				t.check(line.size() > 10 and not edges.has(line), "pair outline " + pair + " vs " + str(edges.get(line, "")))
				edges[line] = pair
			peak = maxi(peak, fx.stroke_count)
			t.check(fx.pen.get_surface_count() == 1 and fx.stroke_count <= 700 and fx.pen.get_aabb().size.length() < 5.2, "impact budget " + pair)
	t.eq([wakes.size(), hits.size(), edges.size()], [784, 784, 756], "geometry only, including the gallery and doubles")
	print("   peak impact triangles ", peak)
	fx.free()


func test_quiet_pose_tracks_the_body_and_does_not_bridge_a_teleport() -> void:
	var shot := _flight("levitation", "gravity")
	shot._still = true
	var path := shot.capture(0.02, Vector3.FORWARD * 2.5)
	t.eq(path, shot.capture(0.14, Vector3.FORWARD * 2.5), "stationary edges in reduced motion")
	shot.capture(0.01, Vector3.RIGHT * 10.0)
	t.check(shot._path.size() == 1 and shot._step <= 2, "no ribbon across a teleport")
	shot.capture(0.02, shot.global_position, false)
	t.check(not shot._head.visible and not shot._satellite.visible, "contact hides both heads")
	shot.free()
	var hit := Hit.new()
	hit.primary = "lightning"
	hit.secondary = "time"
	hit._still = true
	t.eq(hit.capture(0.38), hit.capture(0.54), "quiet impact fades without flicker")
	hit._still = false
	t.check(hit.capture(0.38) != hit.capture(0.54), "normal impact moves")
	hit.free()
