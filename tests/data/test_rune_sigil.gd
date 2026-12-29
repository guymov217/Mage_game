extends OrdanTest
## The carved rune SIGIL's invariants (scripts/ordan/vfx/rune_sigil.gd; docs/style/rune_sigils.md 7 "Tests"; Guy, 20 Dec:
## "the runes' floor mark is too simple"): every school, the blades included, has all four layers (band, micro-script,
## geometry, focal) and raised matter; its outer cut is the trigger radius; it is deterministic; air is never a closed
## ring and telekinesis's heart is the darkest; no texel is the Ward's colour; only the focal spine reaches white; the
## waiting budget holds at every size; the crescendo lifts at most its letters; it reads at 4, 12 and 25 m (the far LOD,
## the above-floor tell, the energy floor). Headless, by hand (the sigil ticked out of the tree).

const SCHOOLS := ["fire", "water", "earth", "air", "ice", "telekinesis", "blades"]
const DT := 1.0 / 60.0
const WARD := "#f3ead2"


func test_ground_palette_covers_every_school_without_a_courtyard() -> void:
	const Ground := preload("res://scripts/ordan/vfx/ground_signature.gd")
	var symbols := GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	check(symbols.size() == 28 and Ground.COLORS.size() == symbols.size(), "one palette per school")
	for symbol: String in symbols:
		var school := GlyphBank.school_of(symbol)
		check(Ground.valid(school, "") and Ground.valid("necromancy", school), school + " in both positions")
		var swatches: Array = Ground.COLORS.get(school, [])
		check(swatches.size() == 2 and swatches[0] != swatches[1], school + " has a base and a highlight")
		for swatch: String in swatches:
			check(swatch.length() == 6 and Color.html_is_valid(swatch), school + " RGB swatch")
	check(not Ground.valid("unknown", "") and not Ground.valid("fire", "unknown"), "reject unknown ink")


# ------------------------------------------------------------------------------------------------ helpers

static func _lab(c: Color) -> Vector3:
	var lin := func(v: float) -> float:
		return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)
	var r: float = lin.call(c.r)
	var g: float = lin.call(c.g)
	var b: float = lin.call(c.b)
	var x := (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
	var y := 0.2126 * r + 0.7152 * g + 0.0722 * b
	var z := (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
	var f := func(t: float) -> float:
		return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0
	var fx: float = f.call(x)
	var fy: float = f.call(y)
	var fz: float = f.call(z)
	return Vector3(116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz))


func _sigil(sc: String, sz: int, sd := 7) -> RuneSigil:
	var s := RuneSigil.new()
	s.setup(sc, sz, sd)
	return s


## Ticks a sigil `n` frames seen from `eye`; returns the most voxels and draws it had.
func _run(s: RuneSigil, n: int, eye: Vector3) -> Dictionary:
	var vmax := 0
	var dmax := 0
	for i in n:
		s.tick(DT, eye)
		vmax = maxi(vmax, s.voxels())
		dmax = maxi(dmax, s.draws())
	return {"voxels": vmax, "draws": dmax}


func _cell(m: Dictionary, i: int, j: int) -> int:
	var h := int(m.half)
	if i < -h or i > h or j < -h or j > h:
		return -1
	return (j + h) * int(m.n) + (i + h)


## Whether the cuts close round the centre: the uncut stone is flooded (4-neighbours) from the plate's border; returns the
## share of the uncut cells within `r_in` cells of the centre that the flood reaches (0 = a closed loop encloses them).
func _open_to_centre(m: Dictionary, r_in: float) -> float:
	var code: PackedByteArray = m.code
	var n := int(m.n)
	var h := int(m.half)
	var seen := PackedByteArray()
	seen.resize(n * n)
	var q: Array[int] = []
	for i in n:
		for k: int in [i, (n - 1) * n + i, i * n, i * n + n - 1]:
			if seen[k] == 0 and int(code[k]) == 0:
				seen[k] = 1
				q.append(k)
	var head := 0
	while head < q.size():
		var k: int = q[head]
		head += 1
		var x := k % n
		var y := k / n
		for dd: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var xx := x + dd.x
			var yy := y + dd.y
			if xx < 0 or yy < 0 or xx >= n or yy >= n:
				continue
			var kk := yy * n + xx
			if seen[kk] == 0 and int(code[kk]) == 0:
				seen[kk] = 1
				q.append(kk)
	var inside := 0
	var reached := 0
	for y in n:
		for x in n:
			if Vector2(x - h, y - h).length() < r_in and int(code[y * n + x]) == 0:
				inside += 1
				if seen[y * n + x] == 1:
					reached += 1
	return float(reached) / maxf(float(inside), 1.0)


## Mean luminance of the waiting sigil's look (albedo over the floor + the inlay at its waiting rank) inside [r0, r1) cells.
func _mean_l(m: Dictionary, r0: float, r1: float) -> float:
	var alb: Image = m.alb
	var emi: Image = m.emi
	var h := int(m.half)
	var floor_c := Color(0.16, 0.17, 0.24)
	var s := 0.0
	var n := 0
	for y in int(m.n):
		for x in int(m.n):
			var r := Vector2(x - h, y - h).length()
			if r < r0 or r >= r1:
				continue
			var a := alb.get_pixel(x, y)
			var c := floor_c.lerp(Color(a.r, a.g, a.b), a.a)
			var e := emi.get_pixel(x, y)
			s += c.get_luminance() + 0.5 * Color(e.r, e.g, e.b).get_luminance()
			n += 1
	return s / maxf(float(n), 1.0)


# ------------------------------------------------------------------------------------------------ the tests

## The four layers (2): band, micro-script, the school's geometry, the focal glyph; and raised matter (2.4) for every
## school at every size. The blades too (it was barely visible: it gets the full sigil).
func test_every_school_has_every_layer() -> void:
	for sc: String in SCHOOLS:
		for sz in 3:
			var m := RuneSigil.model(sc, sz)
			var L: Dictionary = (m.stats as Dictionary).layers
			for code: int in [RuneSigil.BAND, RuneSigil.SCRIPT, RuneSigil.GEOM]:
				at_least(float(L.get(code, 0)), 20.0, "%s size %d: layer %d cut" % [sc, sz, code])
			at_least(float(int(L.get(RuneSigil.FOCAL, 0)) + int(L.get(RuneSigil.SPINE, 0))), 10.0, "%s size %d: the focal glyph" % [sc, sz])
			at_least(float((m.script as Array).size()), 40.0, "%s size %d: the band's micro-script" % [sc, sz])
			# (raised relief per 2.1/2.4.1: earth's teeth, ice's facets, the blades' slats...; fire's tell is its rising
			# ember column, drawn live: test_budget_per_size checks every school has matter standing while it waits)
			check(not (m.raised as Array).is_empty() or sc == "fire", "%s size %d: raised relief" % [sc, sz])
			if sz == 1:
				report("LAYERS %s %s script %d raised %d lit %d of %d cut cells" % [sc, L, (m.script as Array).size(),
					(m.raised as Array).size(), int(m.stats.lit), int(m.stats.cells)])


## The band's outer cut is the trigger radius (DESIGN rule 6: what you see is what trips), +-1.5 cells.
func test_outer_cut_is_the_trigger_radius() -> void:
	for sc: String in SCHOOLS:
		for sz in 3:
			var m := RuneSigil.model(sc, sz)
			near(float(m.R), RuneSigil.radius(sc, sz), 0.0001, "%s size %d: R" % [sc, sz])
			var code: PackedByteArray = m.code
			var h := int(m.half)
			var rmax := 0.0
			for j in range(-h, h + 1):
				for i in range(-h, h + 1):
					var c := int(code[_cell(m, i, j)])
					if c == RuneSigil.BAND:
						var r := Vector2(i, j).length()
						if r <= float(m.Rc) + 3.0:
							rmax = maxf(rmax, r)
			# (ice's band is a hexagon: its vertices touch the radius, its flats sit inside it)
			near(rmax, float(m.Rc), 2.0 if sc == "ice" else 1.5, "%s size %d: the band's outer cut (cells)" % [sc, sz])


## Deterministic (CLAUDE.md): the cells come out the same however often they are built, and a sigil ticked the same way
## lays the same matter; another seed is another variant, not noise.
func test_deterministic() -> void:
	for sc: String in SCHOOLS:
		var a := RuneSigil.model(sc, 1, 0)
		RuneSigil._models.erase("%s|1|0" % sc)
		var b := RuneSigil.model(sc, 1, 0)
		eq(hash(a.code), hash(b.code), "%s: the cut cells" % sc)
		eq(hash(a.inlay), hash(b.inlay), "%s: the inlay" % sc)
		eq(hash((a.emi as Image).get_data()), hash((b.emi as Image).get_data()), "%s: the inlay colours" % sc)
		var s1 := _sigil(sc, 1, 11)
		var s2 := _sigil(sc, 1, 11)
		s1.start_carve()
		s2.start_carve()
		_run(s1, 90, Vector3(0, 2.0, 4.0))
		_run(s2, 90, Vector3(0, 2.0, 4.0))
		eq(s1.voxels(), s2.voxels(), "%s: the same matter count" % sc)
		var same := true
		for i in s1.vox.multimesh.visible_instance_count:
			if s1.vox.multimesh.get_instance_transform(i) != s2.vox.multimesh.get_instance_transform(i):
				same = false
		check(same, "%s: the same matter, voxel by voxel" % sc)
		s1.free()
		s2.free()


## AIR AND TELEKINESIS NEVER LOOK ALIKE (CLAUDE.md): air is never a closed ring (no radius where its cuts close round),
## telekinesis is; telekinesis's centre is its darkest region (the warped heart), air's is not.
func test_air_open_telekinesis_closed_and_dark() -> void:
	for sz in 3:
		var air := RuneSigil.model("air", sz)
		var tk := RuneSigil.model("telekinesis", sz)
		var air_max := _open_to_centre(air, float(air.bi))
		at_least(air_max, 0.5, "air size %d: open: the stone inside its band reached from outside (no closed loop)" % sz)
		var tk_max := _open_to_centre(tk, float(tk.bi))
		eq(tk_max, 0.0, "telekinesis size %d: closed: no way in from outside" % sz)
		var hr := float(tk.fr) * 0.62 * 0.7   # (inside the heart's rim: rune_sigil.gd _tk)
		var tk_c := _mean_l(tk, 0.0, hr)
		var tk_all := _mean_l(tk, 0.0, float(tk.Rc))
		var air_c := _mean_l(air, 0.0, float(air.fr) * 0.5)
		var air_all := _mean_l(air, 0.0, float(air.Rc))
		check(tk_c < tk_all, "telekinesis size %d: the heart darker than the sigil (%.3f vs %.3f)" % [sz, tk_c, tk_all])
		check(air_c >= air_all * 0.9, "air size %d: no dark heart (%.3f vs %.3f)" % [sz, air_c, air_all])
		if sz == 1:
			report("AIR/TK air open to the centre %.2f, centre %.3f / all %.3f | tk open %.2f, centre %.3f / all %.3f" % [
				air_max, air_c, air_all, tk_max, tk_c, tk_all])


## The silhouette features sit on the side axis the foe sees edge-on (4.0): air has a gap at +90 deg and a cut on the
## aim axis; ice has vertices at both side ends.
func test_side_axis_features() -> void:
	for sz in 3:
		var air := RuneSigil.model("air", sz)
		var rr := float(air.Rc) - 1.0
		var side := _cell(air, int(round(rr)), 0)
		var aim := _cell(air, 0, -int(round(rr)))
		eq(int((air.code as PackedByteArray)[side]), 0, "air size %d: a gap at the +90 side end" % sz)
		check(int((air.code as PackedByteArray)[aim]) != 0, "air size %d: cut on the aim axis" % sz)
		var ice := RuneSigil.model("ice", sz)
		var ir := float(ice.Rc) - 1.0
		for sx: int in [1, -1]:
			var k := _cell(ice, sx * int(round(ir)), 0)
			check(int((ice.code as PackedByteArray)[k]) != 0, "ice size %d: a vertex at the side end %d" % [sz, sx])


## Value rules (2.2): no texel within dE 5 of the Ward's #f3ead2 (reserved); only the focal spine may reach white
## (L* 95), and the white share stays <= 5% of the disc; earth is the darkest seal (its lines never lighter than #ffd08a).
func test_value_rules() -> void:
	var ward := _lab(Color.html(WARD))
	var cap := _lab(Color.html("#ffd08a"))
	for sc: String in SCHOOLS:
		var m := RuneSigil.model(sc, 1)
		var emi: Image = m.emi
		var alb: Image = m.alb
		var code: PackedByteArray = m.code
		var inlay: PackedByteArray = m.inlay
		var n := int(m.n)
		var white := 0
		var bad_white := 0
		var near_ward := 0
		var earth_hot := 0
		var ranks: Dictionary = RuneSigil.d("ranks")
		for y in n:
			for x in n:
				var k := y * n + x
				var e := emi.get_pixel(x, y)
				var ec := Color(e.r, e.g, e.b)
				if inlay[k] == 1:
					var le := _lab(ec)
					if le.x > 95.0:
						white += 1
						if int(code[k]) != RuneSigil.SPINE:
							bad_white += 1
					if le.distance_to(ward) < 5.0:
						near_ward += 1
					if sc == "earth" and int(code[k]) != RuneSigil.SPINE and le.x > cap.x + 0.5:
						earth_hot += 1
				var a := alb.get_pixel(x, y)
				if a.a > 0.5 and _lab(Color(a.r, a.g, a.b)).distance_to(ward) < 5.0:
					near_ward += 1
		eq(near_ward, 0, "%s: texels within dE 5 of the Ward's colour" % sc)
		eq(bad_white, 0, "%s: lit texels at L* 95 outside the focal spine" % sc)
		at_most(float(white) / float(m.stats.disc), 0.05, "%s: white share of the disc" % sc)
		if sc == "earth":
			eq(earth_hot, 0, "earth: lines lighter than #ffd08a (the darkest seal, never a gold diagram)")
		report("VALUE %s white %.2f%% of the disc, lit %.1f%%, ranks %s" % [sc, 100.0 * float(white) / float(m.stats.disc),
			100.0 * float(m.stats.lit) / float(m.stats.disc), ranks.keys()])


## The budget (2.5) at every size: the waiting sigil's live voxels (rune.sigil.budget.wait_voxels by size), its draws
## (plate, matter, energy; telekinesis +1), no light; the carve's and the crescendo's caps; the crescendo lifts at most
## rune.sigil.matter.letters letter-voxels (<= 90).
func test_budget_per_size() -> void:
	var bg := RuneSigil.d("budget")
	var mt := RuneSigil.d("matter")
	at_most(float(mt.letters), 90.0, "the crescendo's letter-voxels")
	eq(int(bg.lights), 0, "the sigil carries no light")
	for sc: String in SCHOOLS:
		for sz in 3:
			var s := _sigil(sc, sz)
			s.start_carve()
			_run(s, 60, Vector3(0, 2.0, 4.0))
			at_most(float(s.peak_voxels("carve")), float(bg.carve_voxels), "%s size %d: the carve's voxels" % [sc, sz])
			check(s.phase == "wait", "%s size %d: carved and settled into the wait (%s)" % [sc, sz, s.phase])
			var w := _run(s, 240, Vector3(0, 2.0, 4.0))
			at_most(float(s.peak_voxels("wait")), float((bg.wait_voxels as Array)[sz]), "%s size %d: the waiting voxels" % [sc, sz])
			at_most(float(w.draws), float(bg.tk_draws if sc == "telekinesis" else bg.wait_draws), "%s size %d: the waiting draws" % [sc, sz])
			at_least(float(s.peak_voxels("wait")), 1.0, "%s size %d: raised matter while waiting" % [sc, sz])
			s.trip(Vector3(0.3, 0, 0))
			_run(s, 6, Vector3(0, 2.0, 4.0))
			s.burst(10.0, 1.0)
			var b := _run(s, 40, Vector3(0, 2.0, 4.0))
			# (the crescendo: the raised and live matter within the carve's 160, plus at most its 90 letter-voxels; 2.5)
			at_most(float(s.peak_voxels("burst")), float(bg.carve_voxels) + float(mt.letters), "%s size %d: the crescendo's voxels" % [sc, sz])
			at_most(float(b.draws), float(bg.tk_draws) + 1.0, "%s size %d: the crescendo's draws (+ the ribbon)" % [sc, sz])
			_run(s, 120, Vector3(0, 2.0, 4.0))
			at_most(float(s.peak_voxels("scar")), float(bg.scar_voxels), "%s size %d: the scar's voxels" % [sc, sz])
			if sz == 2:
				report("BUDGET %s great: carve %d, wait %d (cap %d), draws %d, burst %d, scar %d" % [sc, s.peak_voxels("carve"),
					s.peak_voxels("wait"), int((bg.wait_voxels as Array)[2]), int(w.draws), s.peak_voxels("burst"), s.peak_voxels("scar")])
			s.free()


## Visible at every range (Guy, 18 Dec; 4, 4.1, 2.4.1): at 4 m the full matter; at 12 and 25 m the far LOD (pre-filtered
## lines), the inlay never under its far floor, and the above-floor tell still standing. The blades (once barely visible)
## read as strongly as the others at range.
func test_reads_at_every_range() -> void:
	var E := RuneSigil.d("energy")
	var far_lit := {}
	for sc: String in SCHOOLS:
		var s := _sigil(sc, 1)
		s.start_wait()
		var near_r := _run(s, 30, Vector3(0, 2.0, 4.0))
		check(not s.far, "%s: near at 4 m" % sc)
		var mid := _run(s, 30, Vector3(0, 1.7, 12.0))
		check(s.far, "%s: the far LOD at 12 m" % sc)
		var e12 := s.energy_now
		var far_r := _run(s, 30, Vector3(0, 1.7, 25.0))
		var e25 := s.energy_now
		at_least(float(far_r.voxels), 1.0, "%s: the above-floor tell stands at 25 m" % sc)
		at_least(float(far_r.draws), 2.0, "%s: plate + tell drawn at 25 m" % sc)
		if sc != "air":
			at_least(e25, float(E.wait) * float(E.far_floor) * 0.5, "%s: the inlay never under its far floor at 25 m" % sc)
		var far_img: Image = s.M.far
		var lit := 0
		for y in far_img.get_height():
			for x in far_img.get_width():
				var c := far_img.get_pixel(x, y)
				if c.a > 0.0 and maxf(c.r, maxf(c.g, c.b)) > 0.08:
					lit += 1
		far_lit[sc] = lit
		at_least(float(lit), 30.0, "%s: the far texture's lines" % sc)
		report("RANGE %s: 4 m %d vox / %d draws, 12 m %d vox e %.2f, 25 m %d vox e %.2f, far texels lit %d" % [sc,
			near_r.voxels, near_r.draws, mid.voxels, e12, far_r.voxels, e25, lit])
		s.free()
	var mean := 0.0
	for sc: String in SCHOOLS:
		mean += float(far_lit[sc]) / float(SCHOOLS.size())
	at_least(float(far_lit.blades), mean * 0.6, "blades: its far lines as present as the others'")


## The stages run in order and end: carve (inside out) -> wait -> warn (gathers to the foot) -> burst -> scar -> done;
## an untripped sigil expires to its cold groove; a crater holes it.
func test_stages_and_the_scar() -> void:
	for sc: String in SCHOOLS:
		var s := _sigil(sc, 1)
		s.start_carve()
		var seen := ["carve"]
		for i in 120:
			s.tick(DT, Vector3(0, 2, 4))
			if seen.back() != s.phase:
				seen.append(s.phase)
		s.trip(Vector3(0.4, 0, 0))
		s.tick(DT * 3.0, Vector3(0, 2, 4))
		check(s.root.position.length() > 0.0 and s.root.scale.x < 1.0, "%s: the warning gathers toward the foot" % sc)
		seen.append(s.phase)
		s.burst(1.0, 0.5)
		for i in 400:
			s.tick(DT, Vector3(0, 2, 4))
			if seen.back() != s.phase:
				seen.append(s.phase)
		eq(seen, ["carve", "wait", "warn", "burst", "scar", "done"], "%s: the stages" % sc)
		s.free()
		var x := _sigil(sc, 1)
		x.start_wait()
		x.tick(DT, Vector3(0, 2, 4))
		x.hole(Vector3(0.2, 0, 0.1), 0.4)
		eq(x.holes.size(), 1, "%s: the crater holes it" % sc)
		x.expire()
		var t := 0
		while x.phase != "done" and t < 6000:
			x.tick(DT, Vector3(0, 2, 4))
			t += 1
		eq(x.phase, "done", "%s: the cold groove fades out" % sc)
		x.free()
