extends Node
const Impact := preload("res://scripts/duel/school_impact.gd")
const Doubles := preload("res://scripts/duel/double_impact.gd")
var t


# Dummy renderers need not support vertex readback. Capture the same points
# going into the real ImmediateMesh, excluding colour and the spark trails.
class Probe extends Impact:
	var points := PackedVector3Array()
	var stages := []

	func _signature(id: String, u: float) -> void:
		stages.append(id)
		super._signature(id, u)

	func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
		super._tri(a, b, c, color)
		points.append(_point(a))
		points.append(_point(b))
		points.append(_point(c))

	func pose(a: String, b: String, u: float) -> PackedVector3Array:
		primary = a
		secondary = b
		stages.clear()
		points.clear()
		render(u)
		if not stages.is_empty():
			return PackedVector3Array()
		# 12 highlighted fragments, each a two-triangle tail and eight-triangle gem.
		return points.slice(12 * 10 * 3)


func test_double_sculptures_are_confined_to_the_twenty_one_lab_pairs() -> void:
	var fx := Probe.new()
	var expected := 0
	for symbol: String in GlyphShapes.all_symbols():
		var id := GlyphBank.school_of(symbol)
		var native: bool = Grammar.school(id).mvp
		fx.pose(id, "", 0.42)
		t.eq(fx.stages, [id], "single keeps its signature " + id)
		var other := "water" if id == "fire" else "fire"
		fx.pose(id, other, 0.42)
		t.eq(fx.stages, [id, other], "mixed keeps ordered signatures " + id)
		fx.pose(id, id, 0.42)
		if native:
			t.eq(fx.stages, [id, id], "native double unchanged " + id)
		else:
			expected += 1
			t.check(fx.stages.is_empty() and Doubles.FLIGHTS.has(id), "bespoke double " + id)
	t.eq([expected, Doubles.FLIGHTS.size()], [21, 21], "every lab contact has one sculpture")
	fx.free()


func test_twenty_one_different_moving_silhouettes_on_one_surface() -> void:
	var fx := Probe.new()
	var seen := {}
	var peak := 0
	for id: String in Doubles.FLIGHTS:
		var opening := fx.pose(id, id, 0.17)
		var mid := fx.pose(id, id, 0.42)
		var shape := hash(mid)
		t.check(not seen.has(shape), "distinct geometry even without colour or fragments " + id)
		seen[shape] = id
		t.check(mid != opening and mid == fx.pose(id, id, 0.42), "animated and deterministic " + id)
		for u: float in [0.025, 0.23, 0.42, 0.63, 0.89, 0.99]:
			var fig := fx.pose(id, id, u)
			var span := fx.pen.get_aabb()
			t.check(fig.size() > 60 and fx.pen.get_surface_count() == 1 and fx.stroke_count <= 400, "single bounded mesh " + id)
			t.check(span.is_finite() and span.size.length() < 5.2 and span.size.y > 0.1, "local accent " + id)
			peak = maxi(peak, fx.stroke_count)
		t.check(fx.alpha < 0.01, "fades before removal " + id)
	print("   double impact peak triangles ", peak)
	fx.free()


func test_hourglass_stops_its_sand_then_finishes_the_fall() -> void:
	var fx := Probe.new()
	var before := fx.pose("time", "time", 0.2)
	var held := fx.pose("time", "time", 0.31)
	t.check(before != held and held == fx.pose("time", "time", 0.65), "sand visibly freezes")
	t.check(held != fx.pose("time", "time", 0.79), "the last grains resume")
	fx.free()
