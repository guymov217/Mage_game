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
	# Fire: the tongues' tips are higher than their roots (fire rises; the tips curl up).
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
	# Water: the white crest is >= 8% of the silhouette while the sheet is whole (bible 2.3, dark-school accent).
	var wp := BurstFx.make_plan("water", p, 3)
	var wc := BurstFx.cone_cubes("water", 3.0, p, wp, 3)
	var crest := wc.filter(func(c: Array) -> bool: return float(c[3]) > 0.0 and (c[2] as Color).is_equal_approx(pal.color("water", "core")))
	at_least(float(crest.size()) / float(maxi(wc.size(), 1)), 0.08, "water: the crest is >= 8%% of the sheet (%d of %d)" % [crest.size(), wc.size()])
	# Water: past 60% of its length it is drops that fall.
	var late := BurstFx.cone_cubes("water", 20.0, p, wp, 3)
	var beyond := late.filter(func(c: Array) -> bool: return -(c[0] as Vector3).z > float(p.L) * 0.62)
	check(not beyond.is_empty(), "water: drops beyond the break line")
	# Earth: dark shaded blocks bound by glowing seams in flight; the seams die once the chunks have landed.
	var ep := BurstFx.make_plan("earth", p, 3)
	var e_mid := BurstFx.cone_cubes("earth", 10.0, p, ep, 3)
	var seams := e_mid.filter(func(c: Array) -> bool: return float(c[3]) > 0.0)
	var shaded := e_mid.filter(func(c: Array) -> bool: return float(c[3]) == 0.0)
	check(not seams.is_empty() and shaded.size() > seams.size() * 2, "earth: seams between more shaded blocks (%d seams, %d blocks)" % [seams.size(), shaded.size()])
	var last_land := 0.0
	for ch: Dictionary in ep.chunks:
		last_land = maxf(last_land, float(ch.tl))
		at_least(float(ch.ts), 1.0, "earth: a chunk skids after it lands")
	var e_late := BurstFx.cone_cubes("earth", last_land + 40.0, p, ep, 3)
	eq(e_late.filter(func(c: Array) -> bool: return float(c[3]) > 0.0).size(), 0, "earth: the seams have died on the ground")
	check(not e_late.is_empty(), "earth: the chunks rest on the floor a while")
	var nch := (ep.chunks as Array).size()
	check(nch >= 3 and nch <= 6, "earth: 3-6 chunks (%d)" % nch)
	# Ice: 5-9 shards; a frost fan grows on the floor and is gone after its life.
	var ip := BurstFx.make_plan("ice", p, 3)
	var ns := (ip.shards as Array).size()
	check(ns >= 5 and ns <= 9, "ice: 5-9 shards (%d)" % ns)
	var f1 := BurstFx.frost_cubes(4.0, p, ip)
	var f2 := BurstFx.frost_cubes(30.0, p, ip)
	check(f2.size() > f1.size(), "ice: the frost fan creeps out (%d -> %d)" % [f1.size(), f2.size()])
	eq(BurstFx.frost_cubes(float(BurstFx.dict("burst.ice").frost.life_s) * 60.0 + 1.0, p, ip).size(), 0, "ice: the frost has melted")
	# Air: mostly empty lines (no shaded matter in the cone itself) and at most 3 rings.
	var ac := BurstFx.cone_cubes("air", 6.0, p, BurstFx.make_plan("air", p, 3), 3)
	eq(ac.filter(func(c: Array) -> bool: return float(c[3]) <= 0.0).size(), 0, "air: thin emissive lines only")
	# Telekinesis: a dark (shaded) heart inside a bright rim.
	var tc := BurstFx.cone_cubes("telekinesis", 6.0, p, BurstFx.make_plan("telekinesis", p, 3), 3)
	var dark := tc.filter(func(c: Array) -> bool: return float(c[3]) == 0.0)
	var rim := tc.filter(func(c: Array) -> bool: return float(c[3]) >= 1.5)
	check(not dark.is_empty() and not rim.is_empty(), "telekinesis: a dark heart (%d) and a bright rim (%d)" % [dark.size(), rim.size()])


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
	var steps := 0
	while d.live() > 0 and steps < 900:
		d.step(DT)
		steps += 1
		if not is_instance_valid(fx) or fx.done:
			continue
		var cubes := 0
		var dc := 0
		var em := 0
		for p: Dictionary in fx.parts:
			var n: Node = p.node
			if n is VoxelShape:
				if (n as VoxelShape).count > 0:
					cubes += (n as VoxelShape).count
					dc += 1
			elif n is VoxelEmitter:
				em += (n as VoxelEmitter).voxels
				dc += 1
			elif n is FxDistort:
				dc += 1
		peak_v = maxi(peak_v, cubes + em)
		peak_e = maxi(peak_e, em)
		peak_dc = maxi(peak_dc, dc)
		peak_l = maxi(peak_l, d.lights.active())
	var out := {"voxels": peak_v, "secondaries": peak_e, "draw_calls": peak_dc, "lights": peak_l, "frames": steps}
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
