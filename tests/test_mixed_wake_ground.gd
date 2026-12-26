extends Node
const Ground := preload("res://scripts/ordan/vfx/ground_signature.gd")
const Profile := preload("res://scripts/duel/contact_profile.gd")
var t
var _positions := {}
var _count := 0
var _valid := true
var _radius := 1.0


func _capture(p: Vector3, axes: Basis, _color: Color, _light: float) -> void:
	_count += 1
	_valid = _valid and p.is_finite() and axes.is_finite() and axes.determinant() > 0
	for i in 8:
		var corner := Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1) - Vector3.ONE * 0.5
		var edge := p + axes * corner
		_valid = _valid and Vector2(edge.x, edge.z).length() <= _radius
	var q := Vector3i((p * 40).round())
	_positions[q.x * 65536 + q.y * 256 + q.z] = true


func test_folded_doubles_and_native_payloads_keep_the_original_footprint() -> void:
	for rising in [false, true]:
		_radius = 1.15 if rising else 1.0
		for low in [true, false]:
			var profiles := {}
			for a: String in Ground.COLORS:
				for b: String in Ground.COLORS:
					if a != b and Profile.mixed(a, b):
						continue
					_positions.clear()
					_count = 0
					_valid = true
					var art := Ground.new(a, b)
					art.draw(_capture, 1.0, 2, 0.25, 1.0, 0.0, 0.0, 1.0, rising, low)
					var points := PackedInt32Array(_positions.keys())
					points.sort()
					t.check(not profiles.has(points) and points.size() > 10, "geometry " + a + "+" + b)
					profiles[points] = true
					t.check(_valid and _count <= (60 if low else Ground.CAP), "footprint and budget " + a + "+" + b)
			t.eq(profiles.size(), 70, "28 double crests and 42 ordered native pairs without colour")
