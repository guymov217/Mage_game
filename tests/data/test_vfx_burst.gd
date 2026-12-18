extends OrdanTest
## The BURST form's effect (scripts/ordan/vfx/burst_fx.gd, data/vfx_burst.json; bible 4.2), headless and by hand (the
## director stepped frame by frame, no SceneTree): its data is documented; its cone is deterministic and per school; the
## front reaches the cone's length in 8 frames and fades on the C1 cap; it strikes what stands in the cone, once, on the
## frame the front reaches it, and nothing outside; the spark floor is half the size with half the secondaries and no
## light; each school's Burst stays inside its budget (voxels, draw calls, one light), measured and reported.

const SCHOOLS := ["fire", "water", "earth", "air", "ice", "telekinesis"]
const DT := 1.0 / 60.0


func _director() -> VfxDirector:
	var d := VfxDirector.new()
	d.manual = true
	d.feel.drive_time_scale = false
	return d


func _free_director(d: VfxDirector) -> void:
	d.clear()
	d.free()


func _opts(sc: String, size := 1, variant := "") -> Dictionary:
	return {"school": sc, "form": "burst", "size": size, "charge": 1.0, "variant": variant, "from": Vector3(0, 1.3, 0),
		"to": Vector3(0, 1.2, -1.8), "normal": Vector3(0, 0, 1), "surface": "body", "id": 77}


func test_burst_data_is_documented() -> void:
	var keys := BurstFx.keys()
	at_least(keys.size(), 15, "burst entries")
	for k: String in keys:
		var e := BurstFx.entry(k)
		check(e.has("value"), "%s has no value" % k)
		check(String(e.get("doc", "")) != "" or bool(e.get("impl", false)), "%s has neither a doc section nor impl" % k)
	for sc: String in SCHOOLS:
		check(BurstFx.has("burst." + sc), "%s has its cone numbers" % sc)
		check(BurstFx.has("burst.recipe." + sc), "%s has its cone secondaries" % sc)
		check((BurstFx.dict("burst.gather").layers as Dictionary).has(sc), "%s has gather motes" % sc)
	# The cone's length is the spell's own (tuning), never copied; its angle and beats are the toolkit's.
	for k: String in keys:
		check(not k.begins_with("spell."), "%s belongs in tuning.json" % k)
	var p := BurstFx.params(1, false)
	near(float(p.L), Tuning.f("spell.radius_m.burst") * float(Tuning.arr("spell.size_radius")[1]), 0.001, "a medium cone is 1.6 m x the medium size")
	near(rad_to_deg(float(p.half)) * 2.0, 50.0, 0.01, "a 50 deg cone")
	var ps := BurstFx.params(0, true)
	near(float(ps.L), float(BurstFx.params(0, false).L) * 0.5, 0.001, "the spark is the small Burst at 50% size")


func test_front_and_envelope() -> void:
	var p := BurstFx.params(1, false)
	near(BurstFx.front(float(p.front_f), p), float(p.L), 0.001, "the front reaches full length in 8 frames")
	check(BurstFx.front(2.0, p) > float(p.L) * 0.4, "ease-out: fast first")
	near(BurstFx.reach_frame(float(p.L) * 0.6, p), (1.0 - sqrt(0.4)) * float(p.front_f), 0.01, "reach_frame inverts the front")
	var prev := 1.0
	var peak := 1.0
	for a in range(0, 60):
		var e := BurstFx.envelope(float(a), p)
		at_most(e, prev + 0.0001, "the envelope never rises after the release (frame %d)" % a)
		at_most(prev - e, 0.35 * peak + 0.0001, "C1: never more than 35%% of the peak in a frame (frame %d)" % a)
		prev = e
	near(BurstFx.envelope(float(p.front_f) + 4.0, p), 0.7, 0.001, "the body holds at 70%")
	eq(BurstFx.envelope(float(p.front_f + p.hold_f + p.diss_f) + 1.0, p), 0.0, "gone after the dissipation")


func test_cone_is_deterministic_and_per_school() -> void:
	var p := BurstFx.params(1, false, -1.3)
	var looks := {}
	for sc: String in SCHOOLS:
		var pl := BurstFx.make_plan(sc, p, 5)
		var a1 := BurstFx.cone_cubes(sc, 10.0, p, pl, 5)
		var a2 := BurstFx.cone_cubes(sc, 10.0, p, BurstFx.make_plan(sc, p, 5), 5)
		eq(a1.size(), a2.size(), "%s: same seed, same cubes" % sc)
		var same := a1.size() == a2.size()
		for i in mini(a1.size(), a2.size()):
			if not (a1[i][0] as Vector3).is_equal_approx(a2[i][0]):
				same = false
				break
		check(same, "%s: same seed, same positions" % sc)
		check(a1.size() > 20, "%s: the cone has a body at N+10 (%d cubes)" % [sc, a1.size()])
		looks[sc] = a1.size()
		# Nothing below the floor; nothing far outside the cone.
		var lo := INF
		var far := 0.0
		for c: Array in a1:
			lo = minf(lo, (c[0] as Vector3).y)
			far = maxf(far, -(c[0] as Vector3).z)
		at_least(lo, float(p.fl) - float(p.v), "%s: nothing under the floor" % sc)
		at_most(far, float(p.L) * 1.4, "%s: nothing far past the cone" % sc)
	report("cone cubes at N+10 (medium): %s" % [looks])


func test_school_shape_language() -> void:
	var p := BurstFx.params(1, false, -1.3)
	var pal := VfxPalette.get_default()
	# Fire: flame triangles whose tips ride higher than their roots (fire rises; the tips curl up); white only in the core.
	var fp := BurstFx.make_plan("fire", p, 3)
	var fc := BurstFx.cone_cubes("fire", 8.0, p, fp, 3)
	var near_y := 0.0
	var far_y := 0.0
	var nn := 0
	var nf := 0
	for c: Array in fc:
		var q: Vector3 = c[0]
		if -q.z < float(p.L) * 0.3:
			near_y += q.y
			nn += 1
		elif -q.z > float(p.L) * 0.75:
			far_y += q.y
			nf += 1
	check(nn > 0 and nf > 0 and far_y / float(nf) > near_y / float(nn), "fire: the far tongues ride higher than the root (curl up)")
	var white := fc.filter(func(c: Array) -> bool: return (c[2] as Color).is_equal_approx(pal.color("fire", "core")))
	at_most(float(white.size()) / float(maxi(fc.size(), 1)), 0.3, "fire: the white core is the minority, the body stays orange (%d of %d)" % [white.size(), fc.size()])
	# A tongue is a triangle: wider (in cells across) near its root than at its tip.
	var widths := _tongue_widths(fp, p)
	check(widths[0] > widths[1], "fire: a tongue is wide at the root and tapers to its tip (%s)" % [widths])
	# Water: the white crest and the foam are >= 8% of the silhouette while the sheet holds (bible 1.3, dark-school accent).
	var wp := BurstFx.make_plan("water", p, 3)
	for a in [3.0, float(p.front_f) + 3.0, float(p.front_f + p.hold_f) - 1.0]:
		var acc := _accent_share(BurstFx.cone_cubes("water", a, p, wp, 3), pal, "water")
		at_least(acc, 0.08, "water: the crest and foam are >= 8%% of the silhouette at N+%d (%.3f)" % [int(a), acc])
	# Water: the sheet is one continuous mass (no row skipped) while it holds.
	var sheet := BurstFx.cone_cubes("water", float(p.front_f) + 2.0, p, wp, 3).filter(func(c: Array) -> bool: return -(c[0] as Vector3).z < float(p.L) * 0.6)
	var zs := {}
	for c: Array in sheet:
		zs[snappedf(-(c[0] as Vector3).z * cos(0.0), float(p.v))] = true
	var zk := zs.keys()
	zk.sort()
	var gaps := 0
	for i in range(1, zk.size()):
		if float(zk[i]) - float(zk[i - 1]) > float(p.v) * 1.5:
			gaps += 1
	at_most(gaps, 1, "water: the sheet is continuous (%d gaps)" % gaps)
	# Water: past 60% of its length it is drops that fall.
	var late := BurstFx.cone_cubes("water", 20.0, p, wp, 3)
	var beyond := late.filter(func(c: Array) -> bool: return -(c[0] as Vector3).z > float(p.L) * 0.62)
	check(not beyond.is_empty(), "water: drops beyond the break line")
	# Earth: dark shaded blocks with the glowing seam between them in flight and while skidding; the seams die at rest.
	var ep := BurstFx.make_plan("earth", p, 3)
	var e_mid := BurstFx.cone_cubes("earth", 5.0, p, ep, 3)
	var seams := e_mid.filter(func(c: Array) -> bool: return float(c[3]) > 0.0)
	var shaded := e_mid.filter(func(c: Array) -> bool: return float(c[3]) == 0.0)
	check(not seams.is_empty() and shaded.size() > seams.size() * 2, "earth: seams between more shaded blocks (%d seams, %d blocks)" % [seams.size(), shaded.size()])
	var last_rest := 0.0
	var low := true
	for ch: Dictionary in ep.chunks:
		last_rest = maxf(last_rest, float(ch.tl) + float(ch.ts))
		at_least(float(ch.ts), 1.0, "earth: a chunk skids after it lands")
		at_most(float(ch.tl), 12.0, "earth: a chunk is slammed down within 12 frames (%.1f)" % float(ch.tl))
		low = low and float(ch.Dr) > float(ch.D)
	check(low, "earth: every chunk skids on past where it landed")
	at_most(last_rest, float(p.front_f + p.hold_f + p.diss_f) * 0.75, "earth: the chunks rest before they crumble (%.1f)" % last_rest)
	var e_rest := BurstFx.cone_cubes("earth", last_rest + float(BurstFx.dict("burst.earth").seam_die_frames) + 1.0, p, ep, 3)
	at_most(e_rest.filter(func(c: Array) -> bool: return float(c[3]) > 0.0).size(), 0, "earth: the seams have died at rest")
	var nch := (ep.chunks as Array).size()
	check(nch >= 3 and nch <= 6, "earth: 3-6 chunks (%d)" % nch)
	var cr1 := BurstFx.fan_cubes("earth", 4.0, p, ep)
	var cr2 := BurstFx.fan_cubes("earth", 30.0, p, ep)
	check(cr2.size() > cr1.size(), "earth: the crack fan creeps out (%d -> %d)" % [cr1.size(), cr2.size()])
	check(cr2.all(func(c: Array) -> bool: return float(c[3]) < float(BurstFx.dict("burst.earth").fan.e)), "earth: the cracks cool")
	# Ice: 5-9 shards, each a pointed faceted diamond (3-4x longer than wide, light upper facet, dark edge lines); a frost
	# fan grows on the floor and is gone after its life.
	var ip := BurstFx.make_plan("ice", p, 3)
	var ns := (ip.shards as Array).size()
	check(ns >= 5 and ns <= 9, "ice: 5-9 shards (%d)" % ns)
	var shard := BurstFx.shard_cubes(2, 0.025, 1.0, 0.0, pal)
	var bb := AABB((shard[0][0] as Vector3), Vector3.ZERO)
	for c: Array in shard:
		bb = bb.expand(c[0])
	var asp := bb.size.z / maxf(bb.size.x, 0.001)
	check(asp >= 3.0 and asp <= 4.5, "ice: a shard is 3-4x longer than wide (%.2f)" % asp)
	check(shard.any(func(c: Array) -> bool: return (c[2] as Color).is_equal_approx(pal.color("ice", "edge"))), "ice: hard edge lines")
	check(shard.any(func(c: Array) -> bool: return (c[2] as Color).is_equal_approx(pal.color("ice", "accent")) and (c[0] as Vector3).y > 0.0), "ice: a light upper facet")
	var f1 := BurstFx.fan_cubes("ice", 4.0, p, ip)
	var f2 := BurstFx.fan_cubes("ice", 30.0, p, ip)
	check(f2.size() > f1.size(), "ice: the frost fan creeps out (%d -> %d)" % [f1.size(), f2.size()])
	eq(BurstFx.fan_cubes("ice", float(BurstFx.dict("burst.ice").fan.life_s) * 60.0 + 1.0, p, ip).size(), 0, "ice: the frost has melted")
	# Ice: the facets keep their own energy as the shards fall (never black silhouettes).
	var late_ice := BurstFx.cone_cubes("ice", 40.0, p, ip, 3)
	var facets := late_ice.filter(func(c: Array) -> bool: return (c[2] as Color).is_equal_approx(pal.color("ice", "accent")))
	check(facets.is_empty() or facets.all(func(c: Array) -> bool: return float(c[3]) >= float(BurstFx.dict("burst.ice").e_facet) - 0.001), "ice: the light facets keep their energy in the tail")
	# Air: thin emissive lines only, mostly empty (coverage <= 25% of its box), the faintest school in energy.
	var ac := BurstFx.cone_cubes("air", 8.0, p, BurstFx.make_plan("air", p, 3), 3)
	eq(ac.filter(func(c: Array) -> bool: return float(c[3]) <= 0.0).size(), 0, "air: thin emissive lines only")
	at_most(_coverage(ac), 0.25, "air: mostly empty (coverage of its box)")
	var air_e := _mean_energy(ac)
	for sc: String in ["fire", "water", "ice", "telekinesis"]:
		var o := _mean_energy(BurstFx.cone_cubes(sc, 8.0, p, BurstFx.make_plan(sc, p, 3), 3).filter(func(c: Array) -> bool: return float(c[3]) > 0.0))
		check(air_e < o, "air is fainter than %s in energy (%.2f vs %.2f)" % [sc, air_e, o])
	# Telekinesis: a dark (shaded) heart filling the inside of a bright rim: a disc, unlike air's thin rings.
	var tc := BurstFx.cone_cubes("telekinesis", 6.0, p, BurstFx.make_plan("telekinesis", p, 3), 3)
	var dark := tc.filter(func(c: Array) -> bool: return float(c[3]) == 0.0)
	var rim := tc.filter(func(c: Array) -> bool: return float(c[3]) >= 1.5)
	check(not dark.is_empty() and not rim.is_empty(), "telekinesis: a dark heart (%d) and a bright rim (%d)" % [dark.size(), rim.size()])
	var dark_a := 0.0
	var all_a := 0.0
	for c: Array in tc:
		all_a += float(c[1]) * float(c[1])
		if float(c[3]) == 0.0:
			dark_a += float(c[1]) * float(c[1])
	at_least(dark_a / maxf(all_a, 0.0001), 0.5, "telekinesis: the dark heart is most of the lens (it reads first)")
	var hc: Color = (dark[0] as Array)[2]
	var ec := pal.color("telekinesis", "edge")
	near(hc.v / maxf(ec.v, 0.001), 0.45, 0.02, "telekinesis: the heart at 45% (bible 2.2)")


static func _tongue_widths(fp: Dictionary, p: Dictionary) -> Array:
	# (cells across one tongue near its root and near its tip, at the body beat)
	var t: Dictionary = (fp.tongues as Array)[0]
	var one := {"tongues": [t], "licks": []}
	var cubes := BurstFx.cone_cubes("fire", float(p.front_f) + 1.0, p, one, 3)
	var near_n := 0
	var far_n := 0
	var reach := float(p.L) * float(t.len)
	for c: Array in cubes:
		var d := -(c[0] as Vector3).z
		if d > reach * 0.3 and d < reach * 0.42:
			near_n += 1
		elif d > reach * 0.8 and d < reach * 0.92:
			far_n += 1
	return [near_n, far_n]


static func _accent_share(cubes: Array, pal: VfxPalette, sc: String) -> float:
	var acc := 0.0
	var all := 0.0
	for c: Array in cubes:
		var a := float(c[1]) * float(c[1])
		all += a
		if float(c[3]) > 0.0 and ((c[2] as Color).is_equal_approx(pal.color(sc, "core")) or (c[2] as Color).is_equal_approx(pal.color(sc, "accent"))):
			acc += a
	return acc / maxf(all, 0.000001)


static func _coverage(cubes: Array) -> float:
	# (the cubes' projected area over their box's, seen from the side and from the front: the larger)
	if cubes.is_empty():
		return 0.0
	var bb := AABB(cubes[0][0], Vector3.ZERO)
	var area := 0.0
	for c: Array in cubes:
		bb = bb.expand(c[0])
		area += float(c[1]) * float(c[1])
	return area / maxf(maxf(bb.size.x * bb.size.y, bb.size.z * bb.size.y), 0.0001)


static func _mean_energy(cubes: Array) -> float:
	var s := 0.0
	for c: Array in cubes:
		s += float(c[3])
	return s / float(maxi(cubes.size(), 1))


## C4 / C1 per layer: walking every frame of every school (and the floor fan), the cone never loses more than 35% of its
## peak coverage (sum of cube areas) or of its peak light (area x energy) between two frames, except at the release's
## punctuation (N..N+2); and it is all gone by N+50 (4.2 dissipation), so nothing is cut off on the last frame.
func test_no_pops() -> void:
	var lines := []
	for size in [1, 2]:
		var p := BurstFx.params(size, false, -1.3)
		var end := BurstFx.end_frame(p)
		for sc: String in SCHOOLS:
			var pl := BurstFx.make_plan(sc, p, 9)
			var cov := []
			var lit := []
			for a in range(0, int(end) + 2):
				var cs := BurstFx.cone_cubes(sc, float(a), p, pl, 9)
				var c_ := 0.0
				var l_ := 0.0
				for c: Array in cs:
					var ar := float(c[1]) * float(c[1])
					c_ += ar
					l_ += ar * float(c[3])
				cov.append(c_)
				lit.append(l_)
			var worst := 0.0
			var worst_l := 0.0
			var pc: float = cov.max()
			var plit: float = lit.max()
			for a in range(3, cov.size()):
				worst = maxf(worst, (float(cov[a - 1]) - float(cov[a])) / maxf(pc, 0.000001))
				worst_l = maxf(worst_l, (float(lit[a - 1]) - float(lit[a])) / maxf(plit, 0.000001))
			at_most(worst, 0.35, "%s/%d: never loses more than 35%% of its coverage in a frame (%.2f)" % [sc, size, worst])
			at_most(worst_l, 0.35, "%s/%d: never loses more than 35%% of its light in a frame (%.2f)" % [sc, size, worst_l])
			eq(BurstFx.cone_cubes(sc, end + 1.0, p, pl, 9).size(), 0, "%s/%d: the cone is gone after N+50" % [sc, size])
			at_most(float(cov[int(end)]), pc * 0.35, "%s/%d: almost nothing left on the last frame" % [sc, size])
			lines.append("%s/%d %.2f %.2f" % [sc, size, worst, worst_l])
		for sc: String in ["ice", "earth"]:
			var pl := BurstFx.make_plan(sc, p, 9)
			var prev := -1.0
			var peak := 0.0
			var worst := 0.0
			var life := float(BurstFx.dict("burst." + sc).fan.life_s) * 60.0
			for a in range(0, int(life) + 2, 1):
				var c_ := 0.0
				for c: Array in BurstFx.fan_cubes(sc, float(a), p, pl):
					c_ += float(c[1]) * float(c[1])
				peak = maxf(peak, c_)
				if prev >= 0.0:
					worst = maxf(worst, prev - c_)
				prev = c_
			at_most(worst / maxf(peak, 0.000001), 0.35, "%s/%d: the floor fan melts away, never cut (%.2f)" % [sc, size, worst / maxf(peak, 0.000001)])
	report("worst frame-to-frame loss (coverage, light): " + ", ".join(lines))
	# The pinpoint and the gather.
	var pin0 := BurstFx.pin_cubes("fire", 0.0, 1, false)
	eq(BurstFx.pin_cubes("fire", float(VfxData.dict("vfx.flash.release").frames), 1, false).size(), 0, "the pinpoint is gone after its frames")
	check(not pin0.is_empty(), "the pinpoint on N")


## No magic numbers in the form's code (CLAUDE.md): every float literal in burst_fx.gd outside 0, 0.5, 1, 2 (and the
## 60 fps clock, which must equal vfx.fps_ref) is a failure; the numbers live in data/vfx_burst.json.
func test_no_magic_numbers() -> void:
	eq(BurstFx.FPS, VfxData.f("vfx.fps_ref"), "the effect clock is the toolkit's")
	var fa := FileAccess.open("res://scripts/ordan/vfx/burst_fx.gd", FileAccess.READ)
	check(fa != null, "burst_fx.gd readable")
	if fa == null:
		return
	var re := RegEx.new()
	re.compile("(?<![\\w.])\\d+\\.\\d+")
	var str_re := RegEx.new()
	str_re.compile("\"[^\"]*\"")
	var bad := []
	var n := 0
	for line: String in fa.get_as_text().split("\n"):
		n += 1
		var code := line.split("#")[0]
		code = str_re.sub(code, "", true)
		if code.strip_edges().begins_with("const "):
			continue
		for m: RegExMatch in re.search_all(code):
			if not float(m.get_string()) in [0.0, 0.5, 1.0, 2.0]:
				bad.append("%d: %s" % [n, m.get_string()])
	eq(bad.size(), 0, "float literals in burst_fx.gd outside the allowlist: %s" % [bad])


func test_hits_what_stands_in_the_cone() -> void:
	for sc: String in SCHOOLS:
		var d := _director()
		var got := {}
		var o := _opts(sc)
		o["on_impact"] = func(fx: SpellFx, _at: Vector3, _n: Vector3, j: float) -> void: got["main"] = fx.f
		var fx := d.play(o)
		var hit := func(name_: String) -> Callable:
			return func(f_: SpellFx, _at: Vector3, _n: Vector3, _j: float) -> void: got[name_] = got.get(name_, 0) + 1
		fx.set_meta("burst_contacts", [
			{"at": Vector3(0.5, 0.3, -1.2), "surface": "stone", "on_hit": hit.call("in")},
			{"at": Vector3(2.5, 0.3, -1.0), "surface": "stone", "on_hit": hit.call("wide")},
			{"at": Vector3(0.0, 0.3, -6.0), "surface": "wood", "on_hit": hit.call("far")},
			{"at": Vector3(0.0, 0.3, 2.0), "surface": "wood", "on_hit": hit.call("behind")}])
		var steps := 0
		while d.live() > 0 and steps < 900:
			d.step(DT)
			steps += 1
		eq(d.live(), 0, "%s burst ends" % sc)
		check(got.has("main"), "%s: the dummy in the cone is struck through on_impact" % sc)
		eq(int(got.get("in", 0)), 1, "%s: a prop in the cone is struck once" % sc)
		check(not got.has("wide") and not got.has("far") and not got.has("behind"), "%s: nothing outside the cone is struck (%s)" % [sc, got])
		var beats: Dictionary = d.history.back().beats
		check(beats.has("release") and beats.has("impact"), "%s: release and impact beats" % sc)
		if beats.has("release") and beats.has("impact"):
			check(int(beats.impact.f) - int(beats.release.f) <= 8, "%s: the dummy 1.8 m away is struck before the front is full" % sc)
		_free_director(d)


## Plays one Burst and measures it per frame: the most cubes it draws plus its live secondaries, the most draw calls
## (shapes, emitters, distortions alive at once), the lights it holds.
func _measure(sc: String, size: int, variant := "") -> Dictionary:
	var d := _director()
	var fx := d.play(_opts(sc, size, variant))
	var peak_v := 0
	var peak_dc := 0
	var peak_l := 0
	var peak_e := 0
	var peak_fan := 0
	var peak_cone := 0
	var steps := 0
	while d.live() > 0 and steps < 900:
		d.step(DT)
		steps += 1
		if not is_instance_valid(fx) or fx.done:
			continue
		if fx.burst != null:
			peak_cone = fx.burst.peak_cubes
		var cubes := 0
		var dc := 0
		var em := 0
		for p: Dictionary in fx.parts:
			var n: Node = p.node
			if n is VoxelShape:
				if (n as VoxelShape).count > 0:
					cubes += (n as VoxelShape).count
					dc += 1
					if String(n.name).begins_with("BurstFan"):
						peak_fan = maxi(peak_fan, (n as VoxelShape).count)
			elif n is VoxelEmitter:
				em += (n as VoxelEmitter).voxels
				dc += 1
			elif n is FxDistort:
				dc += 1
		peak_v = maxi(peak_v, cubes + em)
		peak_e = maxi(peak_e, em)
		peak_dc = maxi(peak_dc, dc)
		peak_l = maxi(peak_l, d.lights.active())
	var out := {"voxels": peak_v, "secondaries": peak_e, "fan": peak_fan, "cone": peak_cone, "draw_calls": peak_dc, "lights": peak_l, "frames": steps}
	_free_director(d)
	return out


func test_budgets_per_school() -> void:
	var b := BurstFx.dict("burst.budget")
	var lines := []
	for sc: String in SCHOOLS:
		for size in [1, 2]:
			var m := _measure(sc, size)
			at_most(m.voxels, float(b.voxels), "%s size %d: voxels within the budget (%s)" % [sc, size, m])
			at_most(m.draw_calls, float(b.draw_calls), "%s size %d: draw calls within the budget (%s)" % [sc, size, m])
			at_most(m.lights, float(b.lights), "%s size %d: one light at most" % [sc, size])
			lines.append("%s/%s v%d (sec %d) dc%d l%d %df" % [sc, ["S", "M", "G"][size], m.voxels, m.secondaries, m.draw_calls, m.lights, m.frames])
	report("burst budgets (peak per effect): " + ", ".join(lines))


func test_spark_floor() -> void:
	var full := _measure("fire", 0)
	var spark := _measure("fire", 0, "spark")
	eq(spark.lights, 0, "the spark has no light")
	check(full.lights >= 1, "a small fire Burst has its light")
	check(spark.secondaries <= int(ceil(float(full.secondaries) * 0.5)) + 2, "the spark throws about half the secondaries (%d vs %d)" % [spark.secondaries, full.secondaries])
	check(spark.voxels < full.voxels, "the spark is smaller (%d vs %d)" % [spark.voxels, full.voxels])
	report("spark floor: %s vs small fire Burst %s" % [spark, full])
