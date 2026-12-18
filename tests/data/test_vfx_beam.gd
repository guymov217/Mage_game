extends OrdanTest
## The BEAM form (scripts/ordan/vfx/beam_fx.gd, data/vfx_beam.json, bible 4.3 and 6.11), headless and by hand (the director
## stepped frame by frame, no SceneTree): its data is complete and documented; every MVP school's Ray plays its beats on
## their frames (strike at 120 m/s, the first contact, the stop, the retract, the end); it stays inside the Beam's budget
## (400 voxels, 5 draw calls, 1 light) while it is held; it is deterministic; it follows the aim no faster than
## beam.follow_deg_per_s; the mana running out thins it to 60%; the far end retracts first.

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


func _opts(sc: String, extra := {}) -> Dictionary:
	var o := {"school": sc, "size": 1, "charge": 1.0, "from": Vector3(0, 1.4, 6.0), "to": Vector3(0, 1.3, -6.0),
		"normal": Vector3(0, 0, 1), "surface": "stone", "id": 4242, "hold_frames": 6, "hold_s": 1.0}
	o.merge(extra, true)
	return o


func _run(d: VfxDirector, frames: int) -> void:
	for k in frames:
		d.step(DT)


func test_beam_data_is_complete_and_documented() -> void:
	var keys := BeamFx.keys()
	at_least(keys.size(), 15, "beam entries")
	for k: String in keys:
		var e := BeamFx.entry(k)
		check(e.has("value"), "%s has a value" % k)
		check(String(e.get("doc", "")) != "", "%s has its doc" % k)
	for sc: String in SCHOOLS:
		var sd := BeamFx.school_data(sc)
		for part: String in ["flow_mps", "rod", "sheath", "body", "stream", "residue", "contact"]:
			check(sd.has(part), "%s beam has %s" % [sc, part])
	var b: Dictionary = BeamFx.dat("vfx.beam.budget")
	eq(int(b.voxels), 400, "bible 6.11 beam voxels")
	eq(int(b.draw_calls), 5, "bible 6.11 beam draw calls")
	eq(int(b.lights), 1, "bible 6.11 beam lights")
	var cap: Dictionary = BeamFx.dat("vfx.beam.cap")
	at_most(float(cap.body) + float(cap.contact), float(b.voxels), "the caps add up to the budget")


func test_every_school_plays_its_beats_within_budget() -> void:
	var budget: Dictionary = BeamFx.dat("vfx.beam.budget")
	for sc: String in SCHOOLS:
		var d := _director()
		var fx := BeamFx.play(d, _opts(sc))
		var fire_f := fx.fire_f
		var stop_f := fx.stop_f
		var worst := {"voxels": 0, "draws": 0, "lights": 0}
		var fronts := []
		var beats := {}
		var dist := 0.0
		var ended := false
		for k in 420:
			d.step(DT)
			if not is_instance_valid(fx) or fx.done:
				ended = true
				break
			beats = fx.beats.duplicate(true)
			dist = fx._dist()
			if fx.reached and fx.f < stop_f and fx.f > fx.reach_f + 18:
				var c := fx.cost()
				worst.voxels = maxi(int(worst.voxels), int(c.own_voxels))
				worst.draws = maxi(int(worst.draws), int(c.own_draws))
				worst.lights = maxi(int(worst.lights), int(c.lights))
			if fx.f > stop_f:
				fronts.append(fx.front)
		check(beats.has("release") and beats.has("impact") and beats.has("stop"), "%s has release, impact, stop: %s" % [sc, beats.keys()])
		var strike := int((beats.get("impact", {"f": -1}) as Dictionary).f) - fire_f
		var want := int(ceil(dist / float(BeamFx.dat("vfx.beam.strike_mps")) * 60.0))
		check(absi(strike - want) <= 1, "%s strikes in %d frames (12 m at 120 m/s: %d)" % [sc, strike, want])
		eq(int((beats.get("stop", {"f": -1}) as Dictionary).f), fire_f + 60, "%s stops when the button comes up" % sc)
		at_most(float(worst.voxels), float(budget.voxels), "%s held voxels" % sc)
		at_most(float(worst.draws), float(budget.draw_calls), "%s held draw calls" % sc)
		at_most(float(worst.lights), float(budget.lights), "%s held lights" % sc)
		at_least(float(worst.voxels), 60.0, "%s draws a body" % sc)
		var mono := true
		for i in range(1, fronts.size()):
			if float(fronts[i]) > float(fronts[i - 1]) + 0.0001:
				mono = false
		check(mono, "%s retracts monotonically" % sc)
		check(ended, "%s ends" % sc)
		report("%s strike=%d f held voxels=%d draws=%d lights=%d" % [sc, strike, int(worst.voxels), int(worst.draws), int(worst.lights)])
		_free_director(d)


func test_beam_is_deterministic() -> void:
	var sums := []
	for run in 2:
		var d := _director()
		var fx := BeamFx.play(d, _opts("fire"))
		_run(d, 50)
		var s := 0.0
		for sh: VoxelShape in [fx._bshape, fx._cshape]:
			for mm: MultiMesh in [sh.multimesh, sh.light.multimesh]:
				for i in mm.instance_count:
					var p := mm.get_instance_transform(i).origin
					s += p.x * 1.3 + p.y * 2.1 + p.z * 0.7
		sums.append([fx._bshape.count, fx._cshape.count, snappedf(s, 0.0001)])
		_free_director(d)
	eq(str(sums[0]), str(sums[1]), "same id, same cubes")


func test_beam_follows_the_aim_within_its_rate() -> void:
	var d := _director()
	var swing := func(tt: float) -> Vector3: return Vector3(-6.0 if tt > 0.5 else 0.0, 1.3, -6.0)
	var fx := BeamFx.play(d, _opts("ice", {"hold_s": 2.0, "aim_fn": swing}))
	var cap := deg_to_rad(Tuning.f("beam.follow_deg_per_s")) / 60.0
	var last := fx.beam_dir
	var worst := 0.0
	var turned := 0.0
	for k in 110:
		d.step(DT)
		if fx.f > fx.fire_f:
			var a := last.angle_to(fx.beam_dir)
			worst = maxf(worst, a)
			turned += a
		last = fx.beam_dir
	at_most(worst, cap + 0.0001, "turns at most follow_deg_per_s per frame")
	at_least(turned, deg_to_rad(20.0), "it does turn toward the new aim")
	_free_director(d)


func test_mana_running_out_thins_the_beam() -> void:
	var d := _director()
	var fx := BeamFx.play(d, _opts("water", {"hold_s": 2.0, "mana_s": 1.0}))
	check(fx.mana_limited, "mana shorter than the hold")
	eq(fx.stop_f, fx.fire_f + 60, "the beam stops when the mana is gone")
	var full := 0.0
	var last := 0.0
	for k in 200:
		d.step(DT)
		if not is_instance_valid(fx):
			break
		if fx._rod != null and is_instance_valid(fx._rod) and fx.f < fx.stop_f:
			var w := fx._rod.transform.basis.x.length()
			if fx.f == fx.fire_f + 30:
				full = w
			last = w
	var mt: Dictionary = BeamFx.dat("vfx.beam.mana_thin")
	near(last / maxf(full, 0.0001), float(mt.width), 0.06, "thinned to %.0f%% in its last frames" % (float(mt.width) * 100.0))
	_free_director(d)


## What it touched breaks (or the aim leaves it for open air): the front runs on at strike speed from where it was, never
## jumps to the far end; and a long free beam keeps to the budget (its elements thin out past vfx.beam.elem.dense_m).
func test_lost_contact_runs_on_and_a_long_beam_keeps_the_budget() -> void:
	var budget: Dictionary = BeamFx.dat("vfx.beam.budget")
	for sc: String in SCHOOLS:
		var d := _director()
		var gone_f := [0]
		var wall := func(o: Vector3, dir: Vector3, max_m: float) -> Dictionary:
			if gone_f[0] == 0:
				return {"hit": true, "point": o + dir * 6.0, "normal": -dir, "surface": "stone", "collider": null}
			return {"hit": false, "point": o + dir * max_m, "normal": -dir, "surface": "none", "collider": null}
		var fx := BeamFx.play(d, _opts(sc, {"hold_s": 2.0, "contact_fn": wall}))
		var step_max := float(BeamFx.dat("vfx.beam.strike_mps")) / 60.0
		var last := -1.0
		var worst_step := 0.0
		var worst_vox := 0
		for k in 150:
			if fx.reached and gone_f[0] == 0 and fx.f > fx.reach_f + 20:
				gone_f[0] = fx.f
			d.step(DT)
			if gone_f[0] > 0 and fx.f < fx.stop_f:
				if last >= 0.0:
					worst_step = maxf(worst_step, fx.front - last)
				last = fx.front
				if fx.f > gone_f[0] + 30:
					worst_vox = maxi(worst_vox, int(fx.cost().own_voxels))
		at_most(worst_step, step_max * 1.05, "%s: the front runs on at strike speed (%.2f m a frame at most)" % [sc, step_max])
		at_least(last, 30.0, "%s: it reaches far out once free" % sc)
		at_most(float(worst_vox), float(budget.voxels), "%s: a %.0f m free beam keeps to the budget" % [sc, last])
		report("%s free beam %.1f m: %d voxels" % [sc, last, worst_vox])
		_free_director(d)


func test_air_beam_never_draws_a_closed_ring() -> void:
	# CLAUDE.md (air vs telekinesis) and bible 2.2: air is open shapes only. Its beam's gusts are 3 open arcs: round every
	# station along the beam a wide angular gap stays open; the contact draws no pressure ring.
	var d := _director()
	var fx := BeamFx.play(d, _opts("air"))
	_run(d, 30)
	var out := []
	fx._elements(out, 8.0, 0.0, 0, Vector3.UP, 1.0)
	var stations := {}
	for c: Array in out:
		var p := c[0] as Vector3
		var key := int(roundf(p.z / float((fx._sd.body as Dictionary).pitch_m)))
		if not stations.has(key):
			stations[key] = []
		(stations[key] as Array).append(atan2(p.y, p.x))
	at_least(stations.size(), 3, "air draws gusts along the beam")
	var worst := TAU
	for key: int in stations:
		var angs: Array = stations[key]
		angs.sort()
		var gap := TAU - float(angs[-1]) + float(angs[0])
		for i in range(1, angs.size()):
			gap = maxf(gap, float(angs[i]) - float(angs[i - 1]))
		worst = minf(worst, gap)
	at_least(rad_to_deg(worst), 30.0, "every gust leaves an open gap (smallest widest gap %.0f deg)" % rad_to_deg(worst))
	check(String((fx._sd.contact as Dictionary).get("distort", "")) != "ring", "no pressure ring at the contact")
	_free_director(d)


func test_air_contact_flower_stays_open() -> void:
	# Bible 2.2 (air is open arcs, never a ring) and 4.3 (the contact flower): held, air's looped flower keeps only the
	# gust's open sectors and its dust leaves along the same turning arms, so at every distance from the contact (a ring is
	# a closed loop at one radius: bands of ring_band_m) a wide angular gap stays open on every frame, on every surface.
	var band := float((BeamFx.school_data("air").contact as Dictionary).arms.get("ring_band_m", 0.1))
	for surf: String in ["stone", "wood", "body"]:
		var d := _director()
		var fx := BeamFx.play(d, _opts("air", {"hold_s": 2.0, "surface": surf}))
		var arms: Dictionary = (fx._sd.contact as Dictionary).arms
		var worst := TAU
		var frames := 0
		for k in 110:
			d.step(DT)
			if not fx.reached or k % 3 != 0:
				continue
			var res: Array = fx._contact_draw(Vector3(4, 2, 0), 0.0)
			if res.is_empty():
				continue
			var bands := {}
			for c: Array in res[0]:
				var lp: Vector3 = c[0]
				var rr := Vector2(lp.x, lp.z).length()
				if rr >= float(arms.keep_r_m):
					var b := int(rr / band)
					if not bands.has(b):
						bands[b] = []
					(bands[b] as Array).append(atan2(lp.z, lp.x))
			frames += 1
			for b: int in bands:
				var angs: Array = bands[b]
				if angs.size() < 4:
					continue
				angs.sort()
				var gap := TAU - float(angs[-1]) + float(angs[0])
				for i in range(1, angs.size()):
					gap = maxf(gap, float(angs[i]) - float(angs[i - 1]))
				worst = minf(worst, gap)
		at_least(frames, 5, "the held air beam draws its flower on %s" % surf)
		at_least(rad_to_deg(worst), 30.0, "on %s every ring round the contact stays open (smallest widest gap %.0f deg)" % [surf, rad_to_deg(worst)])
		_free_director(d)
