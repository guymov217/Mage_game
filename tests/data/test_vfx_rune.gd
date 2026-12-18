extends OrdanTest
## The RUNE form's effect (scripts/ordan/vfx/rune_fx.gd, data/vfx_rune.json; bible 4.5), headless and by hand (the
## director stepped frame by frame, no SceneTree): its data is documented; the glyph carved is the school's own drawing;
## the beats come in order on their frames (dive 8, carve 12, trigger 6); the carve grows one cell at a time; the wait
## breathes on 8 levels and fades with distance; the burst is deterministic and speaks each school's language; it ends,
## leaves its decal to the pool, and stays inside its budget per beat (bible 6.11), measured and reported.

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


func _opts(sc: String, size := 1) -> Dictionary:
	return {"school": sc, "form": "rune", "size": size, "charge": 1.0, "from": Vector3(0, 1.4, 5.0), "to": Vector3(0, 0, 0),
		"surface": "floor", "hold_frames": 12, "id": 77}


func test_rune_data_is_documented() -> void:
	var keys := RuneFx.keys()
	at_least(keys.size(), 30, "rune entries")
	for k: String in keys:
		var e := RuneFx.entry(k)
		check(e.has("value"), "%s has no value" % k)
		check(String(e.get("doc", "")) != "" or bool(e.get("impl", false)), "%s has neither a doc section nor impl" % k)
		check(not k.begins_with("spell."), "%s belongs in tuning.json" % k)
	for sc: String in SCHOOLS:
		check(RuneFx.has("rune." + sc), "%s has its burst numbers" % sc)
		check(RuneFx.has("rune.recipe.%s.wait" % sc), "%s has its waiting motes" % sc)
		check(RuneFx.has("rune.recipe.%s.burst" % sc), "%s has its burst secondaries" % sc)
		check((RuneFx.dict("rune.line") as Dictionary).has(sc), "%s has its line colour" % sc)
	var p := RuneFx.params(1)
	near(float(p.R), 1.0, 0.001, "a medium rune trips at 1.0 m (spell.radius_m.rune)")
	near(float(p.glyph_m), 0.8, 0.001, "its glyph is 0.8 m")
	near(float(RuneFx.params(2).R), 2.2 / 1.5, 0.001, "x size (spell.size_radius)")


func test_glyph_is_the_schools_own_drawing() -> void:
	for sc: String in SCHOOLS:
		var t := RuneFx.template(sc)
		eq(t.size(), 64, "%s: the canonical template's 64 points (data/glyphs.json)" % sc)
		var g := RuneFx.glyph(sc, 1)
		at_least(g.size(), 20, "%s: the glyph has its cells" % sc)
		var last := -1.0
		var mono := true
		var cell := float(RuneFx.params(1).cell)
		var span := 0.0
		for c: Dictionary in g:
			mono = mono and float(c.t) >= last
			last = float(c.t)
			span = maxf(span, maxf(absf((c.p as Vector2).x), absf((c.p as Vector2).y)))
		check(mono, "%s: the cells come in the order the stroke is drawn" % sc)
		near(span * 2.0, 0.8, cell * 1.5, "%s: the glyph spans its 0.8 m" % sc)
	var a := RuneFx.paint("ice", 1, "wait")
	var b := RuneFx.paint("ice", 1, "wait")
	eq((a[0] as Image).get_data().size(), (b[0] as Image).get_data().size(), "the decal is painted the same")
	check((a[0] as Image).get_data() == (b[0] as Image).get_data(), "deterministic decal texture")


func test_beats_in_order_and_carve_one_cell_at_a_time() -> void:
	for sc: String in SCHOOLS:
		var d := _director()
		var fx := d.play(_opts(sc))
		fx.set_meta("rune_auto", true)
		var stages := []
		var steps := 0
		var r: RuneFx = null
		var beats := {}
		var ended := false
		while steps < 600:
			d.step(DT)
			steps += 1
			if not is_instance_valid(fx) or fx.done:
				ended = true
				break
			beats = fx.beats.duplicate(true)
			r = fx.rune
			if r != null and r.stage.begins_with("carve:"):
				if stages.is_empty() or stages.back() != r.stage:
					stages.append(r.stage)
		check(r != null, "%s: a RuneFx draws the rune" % sc)
		if r == null:
			_free_director(d)
			continue
		var fr: Dictionary = VfxData.dict("vfx.form.rune.frames")
		for bt: String in ["orb", "release", "strike", "carved", "trigger", "burst", "after"]:
			check(beats.has(bt), "%s: beat %s" % [sc, bt])
		if not beats.has("after"):
			_free_director(d)
			continue
		eq(int(beats.strike.f) - int(beats.release.f), int(fr.dive), "%s: the dive takes 8 frames" % sc)
		eq(int(beats.carved.f) - int(beats.strike.f), int(fr.carve), "%s: the carve takes 12 frames" % sc)
		eq(int(beats.burst.f) - int(beats.trigger.f), int(fr.trigger), "%s: the warning beat is 6 frames (0.1 s)" % sc)
		at_least(stages.size(), int(fr.carve) - 1, "%s: the carve grows a step a frame (%d stages)" % [sc, stages.size()])
		check(ended, "%s: the effect ends" % sc)
		check(r.handed, "%s: the aftermath decal is the pool's (its 10 s)" % sc)
		_free_director(d)


func test_wait_breathes_and_reads_near() -> void:
	var d := _director()
	var fx := d.play(_opts("fire"))
	fx.set_meta("rune_wait_s", 4.0)
	var seen := {}
	var steps := 0
	while steps < 260:
		d.step(DT)
		steps += 1
		if fx.rune != null and fx.rune.stage == "wait":
			seen["%.4f" % fx.rune.decal.emission_energy] = true
	at_least(seen.size(), 3, "the wait breathes on quantised levels")
	at_most(seen.size(), 8, "never more than 8 levels")
	var near_e := fx.rune.decal.emission_energy
	var em: Dictionary = RuneFx.dict("rune.emission")
	at_least(float(RuneFx.dict("rune.wait").far_k), 0.1, "faint past 8 m but never hidden at any range (Guy, bible 10.1)")
	at_most(near_e, float(em.line) * float(em.fire) * VfxData.f("vfx.form.rune.wait_energy") * float(RuneFx.dict("rune.wait").high) + 0.001, "15% energy while it waits")
	_free_director(d)


func test_burst_deterministic_and_school_language() -> void:
	var p := RuneFx.params(1)
	var counts := {}
	for sc: String in SCHOOLS:
		var S := {"a": 12.0, "step": 3, "seed": 5, "feet": [Vector3(0.2, 0.0, 0.1)] if sc == "ice" else [], "gripped": sc == "ice"}
		var a := RuneFx.draw(sc, p, S)
		var b := RuneFx.draw(sc, p, S)
		eq(str(a), str(b), "%s: the same moment draws the same cubes" % sc)
		var n := (a.solid as Array).size() + (a.glow as Array).size()
		check(n > 0, "%s draws its burst" % sc)
		counts[sc] = a
		var top := 0.0
		for c: Array in (a.solid as Array) + (a.glow as Array):
			top = maxf(top, (c[0] as Vector3).y)
		at_most(top, float(p.H) + 0.6, "%s: up to ~2 m tall" % sc)
	# air: open and faint, see-through (glow only, no shaded matter, no light)
	eq((counts.air.solid as Array).size(), 0, "air: only thin additive lines")
	# earth: shaded blocks with glowing seams
	var matter := 0
	var seams := 0
	for c: Array in counts.earth.solid:
		if float(c[3]) <= 0.0:
			matter += 1
		else:
			seams += 1
	check(matter > seams * 4 and seams > 0, "earth: dark blocks bound by glowing seams (%d / %d)" % [matter, seams])
	# water: a dark shaded column with a bright crest
	var dark := 0
	var crest := 0
	for c: Array in counts.water.solid:
		if float(c[4]) > 0.0:
			dark += 1
		elif float(c[3]) > 1.0:
			crest += 1
	check(dark > crest and crest > 0, "water: a dark body with a bright crest (%d / %d)" % [dark, crest])


func test_budgets_per_beat() -> void:
	for sc: String in SCHOOLS:
		var d := _director()
		var fx := d.play(_opts(sc))
		fx.set_meta("rune_auto", true)
		fx.set_meta("rune_wait_s", 3.0)
		var steps := 0
		var r: RuneFx = null
		while steps < 700 and is_instance_valid(fx) and not fx.done:
			d.step(DT)
			steps += 1
			if is_instance_valid(fx) and fx.rune != null:
				r = fx.rune
		if r == null:
			check(false, "%s: no rune" % sc)
			_free_director(d)
			continue
		var w: Dictionary = r.peak.wait
		var b: Dictionary = r.peak.burst
		at_most(float(w.voxels), 40, "%s: waiting, at most 40 live voxels (bible 6.11)" % sc)
		at_most(float(w.draws), 1, "%s: waiting, 1 draw call" % sc)
		eq(int(w.lights), 0, "%s: waiting, no light" % sc)
		at_most(RuneFx.overdraw_pct(float(w.emissive_m2)), 0.2, "%s: waiting, 0.2%% overdraw" % sc)
		at_most(float(b.voxels), 600, "%s: the burst within a bolt impact's 600 voxels" % sc)
		at_most(float(b.draws), 6, "%s: the burst within 6 draws" % sc)
		at_most(float(b.lights), 1, "%s: one light" % sc)
		at_most(float(r.peak.after.decals), 2, "%s: the aftermath, the glyph and the scorch in the pool" % sc)
		eq(int(r.peak.after.lights), 0, "%s: the aftermath, no light" % sc)
		report("COST %s carve %s | wait %s | burst %s | overdraw wait %.3f%% burst %.2f%%" % [sc, r.peak.carve, w, b,
			RuneFx.overdraw_pct(float(w.emissive_m2)), RuneFx.overdraw_pct(float(b.emissive_m2))])
		_free_director(d)
