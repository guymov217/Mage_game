extends Node
## Geometry checks read the vertex transforms before upload. The dummy
## renderer does not retain MultiMesh transforms.
const Art := preload("res://scripts/ordan/vfx/ground_signature.gd")
var t
var points: Array = []


func _capture(p: Vector3, axis: Basis, c: Color, e: float) -> void:
	points.append([p, axis, c, e])


func _sample(art: Art, when: float, size: int, rising: bool, low := false) -> Array:
	points = []
	art.draw(_capture, 1.0, size, when, 1.0, 0.0, 0.0, 1.0, rising, low)
	return points


func test_each_school_has_a_distinct_animated_silhouette_in_both_footprints() -> void:
	var budget: Array = RuneSigil.d("budget").wait_voxels
	for rising: bool in [false, true]:
		var signatures := {}
		for sc: String in Art.COLORS:
			var art := Art.new(sc, "")
			for size in 3:
				var cells := _sample(art, 0.33, size, rising)
				t.check(cells == _sample(art, 0.33, size, rising), sc + " deterministic")
				t.check(cells != _sample(art, 0.59, size, rising), sc + " animates")
				t.check(cells.size() <= int(budget[size]) and cells.size() <= Art.CAP, sc + " bounded")
				var silhouette := []
				var top := 0.0
				var safe := true
				for cell: Array in cells:
					var p: Vector3 = cell[0]
					var axis: Basis = cell[1]
					safe = safe and p.is_finite() and axis.is_finite() and axis.determinant() > 0.0
					if sc == "air":
						safe = safe and is_zero_approx(float(cell[3]))
					for i in 8:
						var corner := Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1) - Vector3.ONE * 0.5
						var edge := p + axis * corner
						safe = safe and Vector2(edge.x, edge.z).length() <= (1.15 if rising else 1.0)
						top = maxf(top, edge.y)
					silhouette.append([p, axis])
				t.check(safe and top > 0.20 and top < 0.75, sc + " low relief inside footprint")
				if size == 1:
					signatures[hash(silhouette)] = sc
		t.eq(signatures.size(), 28, "28 different silhouettes without colour")


func test_order_and_doubles_are_visible_even_at_low_detail() -> void:
	var seen := {}
	for a: String in Art.COLORS:
		var lone := _sample(Art.new(a, ""), 0.24, 0, false, true)
		for b: String in Art.COLORS:
			var pair := _sample(Art.new(a, b), 0.24, 0, false, true)
			var key := hash(pair)
			t.check(pair.size() <= 60 and pair != lone and not seen.has(key), a + "/" + b)
			seen[key] = true
	t.eq(seen.size(), 28 * 28, "ordered pairs including repeated glyphs")


func test_academy_plates_keep_their_own_glyph_trigger_warn_and_removal() -> void:
	for sc: String in Art.COLORS:
		if sc in RuneSigil.SCHOOLS:
			continue
		var seal := RuneSigil.new()
		seal.setup(sc, 0, 11)
		t.check(not RuneFx.template(sc).is_empty() and seal.M.stats.layers.get(RuneSigil.FOCAL, 0) > 0, sc + " carved glyph")
		t.eq(seal.R, RuneTrap.radius_of(sc, 0), sc + " trigger radius")
		t.check(is_same(seal.M, RuneSigil.model(sc, 0, 0)), sc + " same plate for all pairings")
		seal.start_wait()
		var eye := Vector3(0, 1.5, 12)
		seal.tick(0.15, eye)
		t.check(seal.voxels() > 0 and seal.voxels() <= 60 and seal.draws() <= 3, sc + " visible at 12 m")
		seal.trip(Vector3.RIGHT * 0.4)
		seal.tick(0.05, eye)
		t.check(seal.root.position.x > 0.0 and seal.voxels() > 0, sc + " warning follows foot")
		seal.hole(Vector3.ZERO, seal.R)
		seal.tick(0.04, eye)
		t.eq(seal.voxels(), 0, sc + " no floating remnants over a crater")
		seal.expire()
		seal.tick(0.15, eye)
		t.eq(seal.voxels(), 0, sc + " spent relief is gone")
		seal.free()


func test_presenter_keeps_both_schools_on_perfect_runes_and_rising_columns() -> void:
	for form: String in ["rune", "raise"]:
		var spec := SpellSpec.new()
		spec.subject = "lightning"
		spec.payload = "time"
		spec.form = form
		spec.radius_m = 1.18
		spec.size_class = 1
		spec.perfect = true
		var before := spec.to_dict()
		var d := VfxDirector.new()
		d.manual = true
		d.feel.drive_time_scale = false
		var at := Vector3(1, 0, -12)
		var opts := SpellPresenter.opts_of(spec, Vector3.UP, at, {"draw_only":true, "meta":{"rune_auto":false}})
		var fx := SpellPresenter.play(d, form, opts)
		for step in 65:
			d.step(1.0 / 60.0)
		if form == "rune":
			var seal := fx.rune.sigil
			t.eq(seal.school, spec.subject, "a lightning glyph on the plate")
			t.eq(seal.relief.second, spec.payload, "a time figure alongside it")
			t.eq(seal.R, spec.radius_m, "trial trigger uses the spec")
			t.eq(seal.position, at, "actual floor point")
			t.check(seal.voxels() > 0 and seal.draws() <= 3, "armed in the real VfxDirector")
		else:
			var rise := fx as RaiseFx
			t.eq(rise.relief.first, spec.subject, "lightning footing")
			t.eq(rise.relief.second, spec.payload, "time relief")
			t.check(rise._disc.count > 0 and rise._disc.count <= Art.CAP and rise.top_y > 0, "footing with physical column")
			t.eq(rise._disc.position, rise.at, "anchored to the column")
		t.eq(spec.to_dict(), before, "art cannot rewrite spell data")
		d.clear()
		d.free()


func test_replica_carries_native_perfect_pair_and_pits_stay_open() -> void:
	var d := VfxDirector.new()
	d.manual = true
	d.feel.drive_time_scale = false
	var spec := SpellSpec.new()
	spec.subject = "earth"
	spec.payload = "water"
	spec.form = "rune"
	spec.perfect = true
	var o := SpellPresenter.opts_of(spec, Vector3.UP, Vector3.RIGHT)
	var host := SpellPresenter.play(d, "rune", o)
	var guest := SpellPresenter.play(d, "rune", {"draw_only":true, "school":host.school,
		"school2":host.school2, "variant":host.variant, "from":host.from, "to":host.to, "size":host.size})
	t.eq(host.rune.payload, "water", "perfect recognition retains the payload")
	t.eq(guest.rune.payload, host.rune.payload, "recipient reads the same cast fields")
	t.eq(guest.rune.P.trigger_R, host.rune.P.trigger_R, "recipient reads the same trigger")
	spec.form = "raise"
	var pit_opts := SpellPresenter.opts_of(spec, Vector3.UP, Vector3.RIGHT, {"reversed":true})
	var pit := SpellPresenter.play(d, "raise", pit_opts) as RaiseFx
	t.check(pit.reversed and pit.relief == null, "no raised ornament over a pit")
	d.clear()
	d.free()
