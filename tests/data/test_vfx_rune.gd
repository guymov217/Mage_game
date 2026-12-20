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


func test_sigil_outlives_its_effect_then_leaves_the_pool() -> void:
	for mode in ["burst", "expire", "interrupt", "clear"]:
		var d := _director()
		var fx := d.play(_opts("fire"))
		fx.set_meta("rune_auto", mode == "burst")
		if mode in ["expire", "clear"]:
			fx.set_meta("rune_wait_s", 0.25)
		for k in 600:
			d.step(DT)
			if d.live() == 0 or (mode == "interrupt" and fx.rune != null and fx.rune.stage == "wait"):
				break
		eq(d.live(), 1 if mode == "interrupt" else 0, "%s: correct time to check the pool" % mode)
		var sigils := d.decals.get_children().filter(func(n: Node) -> bool: return n is RuneSigil)
		eq(sigils.size(), 1, "%s: the sigil survives until its own fade or a clear" % mode)
		if sigils.size() == 1:
			var sigil: RuneSigil = sigils[0]
			if mode in ["interrupt", "clear"]:
				d.clear()
			else:
				for k in ceili(sigil.life_s) + 2:
					d.step(1.0)
			check(not is_instance_valid(sigil), "%s: no sigil left under the decal pool" % mode)
		_free_director(d)


func test_wait_breathes_and_reads_near() -> void:
	var d := _director()
	var fx := d.play(_opts("fire"))
	fx.set_meta("rune_wait_s", 4.0)
	var seen := {}
	var near_e := 0.0
	var steps := 0
	while steps < 260:
		d.step(DT)
		steps += 1
		if fx.rune != null and fx.rune.stage == "wait" and fx.rune.sigil != null and fx.rune.sigil.phase == "wait":
			seen["%.4f" % fx.rune.sigil.energy_now] = true
			near_e = maxf(near_e, fx.rune.sigil.energy_now)
	at_least(seen.size(), 3, "the wait breathes on quantised levels")
	at_most(seen.size(), 8, "never more than 8 levels")
	var em: Dictionary = RuneFx.dict("rune.emission")
	at_least(float(RuneFx.dict("rune.wait").far_k), 0.1, "faint past 8 m but never hidden at any range (Guy, bible 10.1)")
	# (the sigil's inlay waits at rune.sigil.energy.wait, breathing up to rune.wait.high of it; rune_sigils.md 3.2)
	at_most(near_e, float(RuneSigil.d("energy").wait) * float(em.fire) * float(RuneFx.dict("rune.wait").high) + 0.001, "the waiting inlay's energy")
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
	# water: a shaded column (mid-blue, lifted off the night stone) with a pale crest that never clips to white
	var body := 0
	var crest := 0
	var core := VfxPalette.get_default().color("water", "core")
	for c: Array in counts.water.solid:
		if float(c[4]) > 0.0:
			body += 1
		elif (c[2] as Color).is_equal_approx(core):
			crest += 1
			at_most(float(c[3]), 1.0, "water: the crest is pale cyan, never pushed to clipped white")
	check(body > crest and crest > 0, "water: a shaded body with a pale crest (%d / %d)" % [body, crest])
	check(VfxPalette.lstar(VfxPalette.get_default().color("water", "body").lerp(VfxPalette.get_default().color("water", "accent"), float(RuneFx.dict("rune.water").body_lift))) > 45.0, "water: its body lifted to mid-blue (L* > 45)")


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
		# (the sigil's own budget: rune.sigil.budget by size, its plate, matter and energy meshes; rune_sigils.md 2.5)
		var bg := RuneSigil.d("budget")
		at_most(float(w.voxels), float((bg.wait_voxels as Array)[1]), "%s: waiting, within the sigil's live voxels" % sc)
		at_most(float(w.draws), float(bg.tk_draws if sc == "telekinesis" else bg.wait_draws), "%s: waiting, the sigil's draw calls" % sc)
		check(r.peak.wait.voxels > 0 or sc == "air", "%s: the waiting sigil has raised matter" % sc)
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


## The critic's round (rune fix 1): the fixes measured, not eyeballed.
func test_fix_round_1() -> void:
	var p := RuneFx.params(1)
	var R := float(p.R)
	var pal := VfxPalette.get_default()
	# the carve's chips land outside the glyph and are gone within a second of the carve's end
	var ch := RuneFx.dict("rune.chips")
	var ov: Array = ch.out_mps
	var uv: Array = ch.up_mps
	at_least(float(ov[0]), 1.5, "chips thrown out at >= 1.5 m/s")
	at_most(float(ov[1]), 2.5, "chips thrown out at <= 2.5 m/s")
	var edge := Vector2(R, 0.0)
	var slow := [{"f": 0, "p": Vector3(edge.x, float(ch.lift_m), 0.0), "v": Vector3(float(ov[0]), float(uv[0]), 0.0), "c": Color.GRAY}]
	var landed := 0.0
	var last_seen := -1
	for f in range(0, 120):
		var cc := RuneFx.chip_cubes(slow, float(f), p)
		if cc.is_empty():
			continue
		last_seen = f
		var q: Vector3 = (cc[0] as Array)[0]
		if q.y <= float(VfxData.arr("vfx.voxel_m")[int(ch.size)]) * 0.5 + 0.001 and f > 2:
			landed = maxf(landed, q.x - R)
	at_least(landed, 0.3, "the slowest chip from the glyph's rim lands >= 0.3 m outside it (%.2f m)" % landed)
	at_most(float(last_seen + 1) / 60.0, 1.0, "every chip is gone within 1 s")
	eq(int(ch.size), int(RuneFx.f("rune.cell")), "chips are one rune cell")
	# the trigger is the rune's brightest moment before the burst
	var em: Dictionary = RuneFx.dict("rune.emission")
	check(float(em.trigger) > float(em.fresh), "the trigger lights above the carve's hot line")
	eq(float(RuneFx.dict("rune.trigger").core_mix), 1.0, "the trigger front goes to the core")
	# telekinesis: the rings never claim more floor than the trigger radius (one faint shock to 1.25 R)
	var T := RuneFx.dict("rune.telekinesis")
	var far := 0.0
	var far_bright := 0.0
	for a in range(0, RuneFx.burst_life("telekinesis", p)):
		var dd := RuneFx.draw("telekinesis", p, {"a": float(a), "step": a / 4, "seed": 5, "feet": [], "gripped": false})
		for c: Array in dd.glow:
			var q: Vector3 = c[0]
			if q.y < 0.1:
				var r := Vector2(q.x, q.z).length()
				far = maxf(far, r)
				if float(c[3]) > float(T.e_ripple) * float(T.shock_e_k) + 0.001:
					far_bright = maxf(far_bright, r)
	at_most(far, R * float(T.shock_k) + 0.06, "telekinesis: the farthest ring at 1.25 R (%.2f m)" % far)
	at_most(far_bright, R + 0.06, "telekinesis: every bright ring inside the trigger radius (%.2f m)" % far_bright)
	# earth: stone, never candles: emission only on a spike's 2-frame eruption flash
	var lit_frames := 0
	for a in range(0, RuneFx.burst_life("earth", p)):
		var dd := RuneFx.draw("earth", p, {"a": float(a), "step": a / 4, "seed": 5, "feet": [], "gripped": false})
		for c: Array in dd.solid:
			if float(c[3]) > 0.0:
				lit_frames += 1
				break
	at_most(float(lit_frames), float(RuneFx.dict("rune.earth").spikes) * float(RuneFx.dict("rune.earth").flash_frames), "earth: glowing only on the eruption frames (%d)" % lit_frames)
	# fire: the base keeps its cube edges: the core at most 1.5x the body
	var F := RuneFx.dict("rune.fire")
	at_most(float(F.core_e), 1.5 * float((F.e as Array)[0]) + 0.001, "fire: the core at most 1.5x the body")
	# ice breaks over frames, never in two: the cubes left fall off step by step
	var life := RuneFx.burst_life("ice", p)
	var I := RuneFx.dict("rune.ice")
	at_least(float(I.shatter), 8.0, "ice: the break takes 8 frames or more")
	var seen := {}
	for a in range(life - int(I.shatter), life + 1):
		var dd := RuneFx.draw("ice", p, {"a": float(a), "step": a / 4, "seed": 5, "feet": [], "gripped": false})
		var vol := 0.0
		for c: Array in dd.solid:
			vol += pow(float(c[1]), 3.0)
		seen["%.4f" % vol] = true
	at_least(float(seen.size()), 4.0, "ice: at least 4 distinct steps as it breaks and shrinks out")
	# water: the crown never above the head before the jet peaks
	var W := RuneFx.dict("rune.water")
	for a in range(0, int(W.rise)):
		var dd := RuneFx.draw("water", p, {"a": float(a), "step": 0, "seed": 5, "feet": [], "gripped": false})
		var top := 0.0
		for c: Array in dd.solid:
			top = maxf(top, (c[0] as Vector3).y)
		at_most(top, float(p.H) * RuneFx._ease_out(float(a) / float(W.rise)) + float(W.tongue_rows) * float(p.L) + 0.05, "water f%d: nothing above the rising head" % a)
	# air: the faintest school; streaks, never a closed ring
	var A := RuneFx.dict("rune.air")
	check(float(A.value_k) < 1.0 and float(A.e_head) < float(RuneFx.dict("rune.ice").e_glint), "air: dimmer than ice's core")
	var dd2 := RuneFx.draw("air", p, {"a": float(A.rise), "step": 2, "seed": 5, "feet": [], "gripped": false})
	at_most(float((dd2.glow as Array).size()), float(A.streaks) * float((A.streak_cells as Array)[1]), "air: only its short streaks")
	# no colour in the code: every aftermath and burst colour is a palette role (the colour-vision gate's palette)
	var src := FileAccess.open("res://scripts/ordan/vfx/rune_fx.gd", FileAccess.READ).get_as_text()
	var rx := RegEx.create_from_string("Color\\(\\s*[0-9.]|Color\\.html\\(\\s*\"#")
	var hits := rx.search_all(src)
	eq(hits.size(), 0, "rune_fx.gd has no literal colour (%d found)" % hits.size())
	for sc: String in SCHOOLS:
		var A2: Dictionary = (RuneFx.dict("rune.after") as Dictionary).get(sc, {})
		check(A2.has("cut"), "%s: its aftermath cut is a palette role" % sc)
		for k: String in A2:
			var v: Variant = A2[k]
			if v is Array and (v as Array).size() >= 2 and (v as Array)[0] is String:
				check(VfxPalette.LAYERS.has(String((v as Array)[0])), "%s.%s: a palette layer" % [sc, k])


## The old preview used the same nominal circle for all schools. The
## carved plate and the collision use each school's own radius.
func test_preview_and_opponent_range_match_the_live_sigil() -> void:
	var lab := RuneFx.dict("rune.lab")
	var cams: Dictionary = lab.cams
	var caps: Dictionary = lab.caps
	eq(float(cams.foe_12m.dist_m), 12.0, "opponent camera is twelve metres from the seal")
	eq(String(caps.foe_12m[2]), "foe_12m", "the opponent sees the wait")
	eq(String(caps.trigger_12m[2]), "foe_12m", "the opponent sees the warning on the same sightline")
	for sc: String in SCHOOLS:
		check(float(lab.foe_start_m) > RuneSigil.radius(sc, 1), "%s: the initial stance must not trip a medium rune" % sc)
		for sz in 3:
			var guide := RuneFx.preview_cubes(sc, RuneFx.params(sz))
			var radius := 0.0
			for c: Array in guide:
				var p: Vector3 = c[0]
				radius = maxf(radius, Vector2(p.x, p.z).length())
			near(radius, RuneSigil.radius(sc, sz), 0.001, "%s size %d: guide radius matches the sigil" % [sc, sz])


## Opponents see the filtered floor texture at 12 m. This texture has
## no layer codes, so the trigger has to reach it through its uniform.
func test_the_warning_reaches_the_far_texture_and_gathers_at_the_foot() -> void:
	for sc: String in SCHOOLS:
		var d := _director()
		var fx := d.play(_opts(sc))
		fx.set_meta("rune_auto", false)
		for i in 96:
			d.step(DT)
		var r: RuneFx = fx.rune
		var seal := r.sigil
		var eye := seal.position + Vector3.BACK * 12.0
		seal.tick(DT, eye)
		var wait_e := float(seal.mat.get_shader_parameter("energy"))
		check(wait_e > 0.0 and seal.far, "%s: visible on the far texture at 12 m" % sc)
		var step_local := Vector3.RIGHT * seal.R * 0.8
		r.C = seal.position + r.basis * step_local
		r.trip()
		d.step(DT)
		near(seal.foot.distance_to(step_local), 0.0, 0.001, "%s: warning anchored at the foot" % sc)
		seal.tick(float(r.P.trigger) * DT, eye)
		var warn_e := float(seal.mat.get_shader_parameter("energy"))
		check(warn_e > wait_e, "%s: 12 m warning rises above the waiting energy" % sc)
		near(warn_e, float(RuneSigil.d("energy").trigger), 0.001, "%s: 12 m warning reaches its peak" % sc)
		_free_director(d)


func test_shifted_tk_lens_keeps_floor_ripples_inside_the_carved_circle() -> void:
	var p := RuneFx.params(1)
	p.R = RuneSigil.radius("telekinesis", 1)
	var offset := Vector2(float(p.R) * 0.8, 0)
	p["glyph_off"] = offset
	var T := RuneFx.dict("rune.telekinesis")
	var bright := 0
	var extent := 0.0
	for a in RuneFx.burst_life("telekinesis", p):
		var dd := RuneFx.draw("telekinesis", p, {"a": float(a), "step": a / 4, "seed": 5, "feet": [], "gripped": false})
		for c: Array in dd.glow:
			var pos: Vector3 = c[0]
			# Floor ripples ride below the lens and the pebbles' underglow.
			if not is_equal_approx(pos.y, float(p.M) * 0.4):
				continue
			if float(c[3]) > float(T.e_ripple) * float(T.shock_e_k):
				bright += 1
				extent = maxf(extent, Vector2(pos.x, pos.z).distance_to(offset))
	check(bright > 0, "the displaced trigger still sends out bright ripples")
	at_most(extent, float(p.R) + 0.001, "every bright ripple stays inside the original circle")


func test_blades_sigil_keeps_its_own_steel_palette() -> void:
	var shared := VfxPalette.new()
	shared.colors["blades"] = {"body": Color.BLACK, "accent": Color.BLACK}
	shared.colors["fire"] = {"body": Color.RED}
	var steel := RuneSigil.d("blades_palette")
	for role: String in steel:
		eq(RuneSigil.pal_col("blades", role, shared), Color.html(String(steel[role])), "carved steel %s" % role)
	eq(RuneSigil.pal_col("fire", "body", shared), Color.RED, "other schools inherit their shared palette")
