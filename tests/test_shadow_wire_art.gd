extends Node
## Real submitted mesh in the 62-degree, 900p view. Projection measures
## nominal silhouette only. Actual opacity in steam needs a rendered shot.
const Art := preload("res://scripts/duel/shadow_wire_art.gd")
const AT := Vector3(0, 0, -12)
var t


func _fixture(path: PackedVector3Array, calm: bool, flash := false, mist := false) -> Art:
	var fx := Art.new()
	fx.points = path
	fx.reduced = calm
	fx.arc = flash
	fx.cloud = mist
	fx.life = (0.32 if mist else 0.21) if flash else 3.0
	add_child(fx)
	return fx


func _read(fx: Art, cap: int) -> Dictionary:
	var material := fx.material_override as StandardMaterial3D
	t.check(not material.no_depth_test and fx.get_child_count() == 0 and fx.pen.get_surface_count() == 1,
			"one depth-tested surface and no gameplay nodes")
	var arrays := fx.pen.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	t.check(vertices.size() > 0 and vertices.size() <= cap and vertices.size() == colors.size(),
			"bounded crossed strips")
	var px := 450.0 / tan(deg_to_rad(Tuning.f("camera.fov_deg") * 0.5))
	var high := 0.0
	var reach := 0.0
	var gold := 0
	var white := 0
	var ink := 0
	var peak := 0.0
	var valid := true
	for i in vertices.size():
		var p := vertices[i]
		var c := colors[i]
		valid = valid and p.is_finite() and is_finite(c.r + c.g + c.b + c.a)
		high = maxf(high, absf(p.y) * px / -p.z)
		reach = maxf(reach, p.distance_to(fx.points[0]))
		peak = maxf(peak, c.a)
		if c.r > 0.9 and c.g > 0.65 and c.b < 0.42:
			gold += 1
		if c.r > 0.9 and c.g > 0.9 and c.b > 0.7:
			white += 1
		if c.b > 0.43 and c.r < 0.38 and c.g < 0.18:
			ink += 1
	t.check(valid, "finite submitted positions and dyes")
	return {"vertices":vertices, "high":high, "reach":reach, "peak":peak,
			"gold":gold, "white":white, "ink":ink}


func test_charged_barbs_then_continuous_spent_conductor_at_12m() -> void:
	var path := PackedVector3Array()
	for i in 25:
		path.append(AT + Vector3.RIGHT * (i - 12) * 0.30)
	# Two crossed strokes per physical segment and two per 1.14 m spark.
	for calm: bool in [false, true]:
		var fx := _fixture(path, calm)
		var live := _read(fx, 24 * (24 + 7))
		t.check(live.gold >= 60 and live.gold == live.white and live.high > 7.0 and live.high < 12.0,
				"distinct two-tone warning teeth at 12 m")
		fx._process(0.10)
		var next := _read(fx, 24 * (24 + 7))
		t.eq(live.vertices == next.vertices, calm, "motion follows the preference")
		fx.spent = true
		fx._process(0.0)
		var drained := _read(fx, 24 * 24)
		t.check(drained.gold == 0 and drained.white == 0 and drained.vertices.size() == 24 * 24 \
				and drained.high > 1.4 and drained.high < 2.2,
				"spending even in the same tick leaves the full, thinner conductor")
		fx._process(0.2)
		t.check(drained.vertices == _read(fx, 24 * 24).vertices, "no residual travelling warning")
		fx._process(2.6)
		var tail := _read(fx, 24 * 24)
		t.check(tail.peak > 0.2 and tail.peak < 0.5, "the quiet pose still fades before expiry")
		fx.free()


func test_short_end_on_and_vertical_threads_keep_the_warning() -> void:
	for axis: Vector3 in [Vector3.FORWARD, Vector3.UP]:
		var fx := _fixture(PackedVector3Array([AT, AT + axis * 0.20]), true)
		var cue := _read(fx, 48)
		t.check(cue.gold == 12 and cue.white == 12, "a short path cannot swallow its only spark")
		var close := true
		for vertex: Vector3 in cue.vertices:
			var pt := Geometry3D.get_closest_point_to_segment(vertex, AT, AT + axis * 0.20)
			close = close and pt.distance_to(vertex) < 0.23
		t.check(close, "barbs stay local to the conductor")
		fx.free()


func test_steam_has_a_local_ink_rim_and_regular_contact_stays_gold() -> void:
	for calm: bool in [false, true]:
		var path := PackedVector3Array([AT, AT + Vector3(1.2, 1.1, -0.4)])
		var fx := _fixture(path, calm, true, true)
		var pulse := _read(fx, 264)
		t.check(pulse.gold == 0 and pulse.white > 0 and pulse.ink > 0 and pulse.high > 24 \
				and pulse.reach < 0.8 and fx.material_override.render_priority > 0,
				"white and violet at the impact, short of the hidden torso")
		fx._process(0.10)
		var next := _read(fx, 264)
		t.eq(pulse.vertices == next.vertices, calm, "only the normal bloom expands")
		fx._process(0.15)
		var tail := _read(fx, 264)
		t.check(tail.peak > 0.25 and tail.peak < 0.45, "a short pulse also fades when still")
		fx.free()
		var direct := _fixture(PackedVector3Array([AT + Vector3.UP * 0.045, AT]), calm, true, true)
		var small := _read(direct, 264)
		t.check(small.ink > 0 and small.reach < 0.45, "compact response on direct stumble")
		direct.free()
		var linked := _fixture(path, calm, true)
		var contact := _read(linked, 264)
		t.check(contact.gold > 0 and contact.ink == 0 and contact.reach > 1.5 \
				and linked.material_override.render_priority == 0, "cross and link still reach the contact")
		linked._process(0.07)
		t.eq(contact.vertices == _read(linked, 264).vertices, calm, "no fork jitter when still")
		linked.free()
