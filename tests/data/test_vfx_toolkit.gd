extends OrdanTest
## The spell VFX toolkit (scripts/ordan/vfx, data/vfx.json, docs/style/spell_vfx_bible.md), headless and by hand (the
## director stepped frame by frame, no SceneTree): its data is complete and documented; the palette passes the
## colour-vision gate; effects are deterministic; the light and emitter budgets hold under load; hitstop frames follow
## the impact's energy, never over the cap, and stack by extending; the camera stays inside its clamps; sound cues fire
## on the exact beat frame; 200 plays leave nothing behind.

const SCHOOLS := ["fire", "water", "earth", "air", "ice", "telekinesis"]
const FORMS := ["bolt", "burst", "beam", "wall", "rune"]
const DT := 1.0 / 60.0


func _director() -> VfxDirector:
	var d := VfxDirector.new()
	d.manual = true
	d.feel.drive_time_scale = false
	return d


func _free_director(d: VfxDirector) -> void:
	d.clear()
	d.free()


func _opts(sc: String, fm: String, k: int) -> Dictionary:
	return {"school": sc, "form": fm, "size": k % 3, "charge": 1.0 + 0.5 * float(k % 3), "from": Vector3(0, 1.4, 0),
		"to": Vector3(0, 1.2, -8.0 - float(k % 4)), "normal": Vector3(0, 0, 1), "surface": ["stone", "wood", "body", "ward"][k % 4],
		"id": 1000 + k, "hold_frames": 6}


func _run(d: VfxDirector, frames: int) -> void:
	for k in frames:
		d.step(DT)


# ------------------------------------------------------------------------------------------------ data and palette

func test_vfx_data_is_complete_and_documented() -> void:
	var keys := VfxData.keys()
	at_least(keys.size(), 200, "vfx entries")
	for k: String in keys:
		var e := VfxData.entry(k)
		check(e.has("value"), "%s has no value" % k)
		check(String(e.get("doc", "")) != "" or bool(e.get("impl", false)), "%s has neither a doc section nor impl" % k)
	for sc: String in SCHOOLS + ["blades"]:
		for what: String in ["palette", "ladder_L", "pattern", "shape", "light", "motion", "body_energy", "decal", "trail_pattern", "distort", "sound", "impact"]:
			check(VfxData.has("vfx.school.%s.%s" % [sc, what]), "%s has %s" % [sc, what])
		var pal: Dictionary = VfxData.school(sc, "palette")
		for layer: String in VfxPalette.LAYERS:
			check(pal.has(layer), "%s palette has %s" % [sc, layer])
		for role: String in ["orb", "release", "travel", "impact", "tail"]:
			check(VfxData.has("vfx.recipe.%s.%s" % [sc, role]), "%s has a %s recipe" % [sc, role])
		check((VfxData.dict("vfx.decal.kinds") as Dictionary).has(String(VfxData.school(sc, "decal"))), "%s's decal kind exists" % sc)
	# Spell numbers are read from tuning, never copied (bible 8.1).
	for k: String in keys:
		check(not k.begins_with("spell.") and not k.begins_with("cover."), "%s belongs in tuning.json" % k)
	# Budgets add up (bible 6.10, 6.11).
	at_most(VfxData.f("vfx.light.budget_low"), VfxData.f("vfx.light.budget"), "low lights <= lights")
	at_most(VfxData.f("vfx.budget.decals_low"), VfxData.f("vfx.budget.decals"), "low decals <= decals")
	eq(VfxData.i("vfx.light.budget"), 6, "6 dynamic lights in a 1v1")


func test_palette_passes_the_colour_vision_gate() -> void:
	var p := VfxPalette.get_default()
	eq(p.order.size(), 6, "six MVP schools on the ladder")
	var gate := p.swatch_gate("body")
	for mode: String in VfxPalette.MODES:
		var g: Array = gate[mode]
		at_least(float(g[0]), VfxData.f("vfx.gate_swatch_de"), "body swatches apart under %s (closest %s/%s)" % [mode, g[1], g[2]])
		report("swatch gate %-7s min dE2000 %.1f (%s / %s)" % [mode, float(g[0]), g[1], g[2]])
	at_least(p.ladder_min_step(), VfxData.f("vfx.gate_ladder_step"), "ladder steps")
	for k in range(1, p.order.size()):
		check(float(p.ladder[p.order[k - 1]]) > float(p.ladder[p.order[k]]), "the ladder is ordered brightest first")
	# The dark schools' accents reach L* 85 (bible 2.3).
	for sc: String in ["water", "earth"]:
		at_least(VfxPalette.lstar(p.color(sc, "core")), VfxData.f("vfx.dark_accent_min_L"), "%s's bright accent" % sc)
	# Telekinesis's body vs water's under protan: the pair the first palette collapsed (bible 2.3).
	var d := VfxPalette.de2000(VfxPalette.lab(VfxPalette.simulate(p.color("telekinesis", "body"), "protan")), VfxPalette.lab(VfxPalette.simulate(p.color("water", "body"), "protan")))
	at_least(d, VfxData.f("vfx.gate_swatch_de"), "telekinesis vs water under protan")
	# The colour science matches the boards' tool on a known pair (white vs black: L* 100 vs 0).
	near(VfxPalette.lstar(Color.WHITE), 100.0, 0.05, "L* of white")
	near(VfxPalette.de2000(Vector3(50, 2.6772, -79.7751), Vector3(50, 0, -82.7485)), 2.0425, 0.001, "CIEDE2000 reference pair 1 (Sharma 2005)")


# ------------------------------------------------------------------------------------------------ determinism

func test_blade_bolt_uses_its_own_palette_and_cut() -> void:
	var p := VfxPalette.get_default()
	var schools := VfxData.arr("vfx.bolt_schools")
	eq(schools.size(), 7, "seven Bolt looks without changing the six-school reference order")
	var swatches := {}
	for sc: String in SCHOOLS + ["blades"]:
		check(schools.has(sc) and p.has_school(sc), "%s has a Bolt look" % sc)
		swatches[sc] = p.color(sc, "body")
	for mode: String in VfxPalette.MODES:
		var pair := VfxPalette.closest_pair(swatches, mode)
		at_least(float(pair[0]), VfxData.f("vfx.gate_swatch_de"), "seven Bolt swatches under %s: %s vs %s" % [mode, pair[1], pair[2]])
	check(p.color("blades", "core").is_equal_approx(Color.html("#fff096")), "the barb's pale gold")
	check(VoxelShape.glyph_cells("blades", 0.8) != VoxelShape.glyph_cells("ice", 0.8), "barb rather than triangle")
	for mode: String in ["orb", "travel"]:
		for size: float in VfxData.arr("vfx.size.bolt_body_m"):
			var cells := VoxelShape.body("blades", size, mode, VfxSeed.rng(7, "blade", 0), p)
			var steel := 0
			var edge := {}
			for c: Array in cells:
				if VoxelShape.is_energy(c):
					var at: Vector3 = c[0]
					check(not edge.has(at.x), "one bright edge per column")
					edge[at.x] = at
				else:
					steel += 1
			at_least(steel, edge.size(), "a shaded blade behind the edge")
			at_least(edge.size(), 8, "the cutting edge is readable across the smallest blade")
			var tip: Vector3 = edge[edge.keys().max()]
			var centre: Vector3 = edge[0.0]
			check(tip.z > centre.z and tip.y < centre.y, "swept wings seen from front and side")
	var peak := []
	for f in 3:
		var e := 0.0
		for c: Array in HeroFx.impact("blades", float(f), 1.0, 5, Vector3.UP):
			e = maxf(e, float(c[3]))
		peak.append(e)
	check(peak[0] == peak[1] and peak[1] > peak[2], "the contact glint lasts two frames")
	var cut: Image = DecalPool.paint("slash", 0)[0]
	var marked := 0
	for y in cut.get_height():
		for x in cut.get_width():
			if cut.get_pixel(x, y).a > 0.0:
				marked += 1
	check(marked > cut.get_width() and marked < cut.get_width() * cut.get_height() / 5, "the cut is narrow")


func test_blade_bolt_plays_in_both_orders() -> void:
	for pair: Array in [["blades", "ice"], ["ice", "blades"]]:
		var d := _director()
		var o := _opts(pair[0], "bolt", 0)
		o["variant"] = "mix:" + String(pair[1])
		var fx := d.play(o)
		_run(d, fx.fire_f + 1)
		eq(fx._ribbons.size(), 2, "two ribbon signatures")
		eq(fx._ribbons[0].school, pair[1], "payload wake")
		eq(fx._ribbons[1].school, pair[0], "primary wake")
		_run(d, fx.impact_f - fx.f + 1)
		check(fx.beats.has("impact"), "mixed Bolt impact")
		check(fx.parts.any(func(part: Dictionary) -> bool: return part.kind == "hero" and part.data.get("school") == pair[1]), "payload hero at contact")
		_run(d, 400)
		eq(d.live(), 0, "mixed Blade effects expire")
		_free_director(d)


func test_effects_are_deterministic() -> void:
	for sc: String in SCHOOLS:
		var a := VoxelShape.body(sc, 0.45, "travel", VfxSeed.rng(7, "body", 3))
		var b := VoxelShape.body(sc, 0.45, "travel", VfxSeed.rng(7, "body", 3))
		eq(a.size(), b.size(), "%s body cube count" % sc)
		var same := true
		for k in a.size():
			if a[k][0] != b[k][0] or a[k][2] != b[k][2]:
				same = false
		check(same, "%s body: the same seed draws the same cubes" % sc)
		at_least(a.size(), 20, "%s body has cubes" % sc)
		at_most(a.size(), 700, "%s body within its voxel budget" % sc)
	var fa := VoxelShape.body("fire", 0.45, "travel", VfxSeed.rng(7, "body", 3))
	var fb := VoxelShape.body("fire", 0.45, "travel", VfxSeed.rng(7, "body", 4))
	check(str(fa) != str(fb), "fire's tongues re-roll on the next 15 Hz step")
	eq(VfxSeed.of(12, "impact", 2), VfxSeed.of(12, "impact", 2), "seed of the same triple")
	check(VfxSeed.of(12, "impact", 2) != VfxSeed.of(12, "impact", 3), "a different sub-emitter, a different seed")
	var sp: Dictionary = FxRecipes.specs("fire.impact", 1.6)[0]
	eq(str(VoxelEmitter.plan_of(FxRecipes.emitter_spec(sp), 99)), str(VoxelEmitter.plan_of(FxRecipes.emitter_spec(sp), 99)), "an emitter's plan")
	var c1 := VoxelEmitter.plan_of(FxRecipes.emitter_spec(sp), 99).classes as Array
	check(c1[0] > 0 and c1[1] > 0, "a burst mixes voxel sizes (never uniform): %s" % [c1])
	var i1: Image = DecalPool.paint("frost", 2)[0]
	var i2: Image = DecalPool.paint("frost", 2)[0]
	eq(i1.get_data(), i2.get_data(), "a decal variant paints the same pixels")
	# A whole cast, twice: the same beats on the same frames, the same emitters with the same seeds.
	var runs := []
	for r in 2:
		var d := _director()
		var fx := d.play(_opts("ice", "bolt", 4))
		var seeds := []
		for k in 120:
			d.step(DT)
			for p: Dictionary in fx.parts:
				if p.node is VoxelEmitter:
					var s := str((p.node as VoxelEmitter).plan.seed)
					if not seeds.has(s):
						seeds.append(s)
		runs.append([str(fx.beats), seeds, d.cues.fired.map(func(c: Dictionary) -> String: return "%s@%d" % [c.cue, c.frame])])
		_free_director(d)
	eq(str(runs[0]), str(runs[1]), "the same cast plays the same")


# ------------------------------------------------------------------------------------------------ budgets

func test_light_budget_and_priorities() -> void:
	var lp := LightPool.new()
	var c := Color(1, 0.5, 0.2)
	var threat := lp.request("threat", c, 1.0, 2.0, Vector3.ZERO)
	for k in 20:
		lp.request(["tail", "travel", "impact", "release", "orb"][k % 5], c, 1.0 + float(k), 3.0, Vector3(k, 0, 0))
		lp.tick(DT)
		at_most(lp.active(), 6, "never more than 6 lights")
	check(lp.alive(threat), "the incoming threat's light is never stolen")
	eq(lp.request("tail", c, 1.0, 2.0, Vector3.ZERO) < 0 or lp.active() <= 6, true, "a tail light cannot crowd out a higher one")
	for s: Dictionary in lp.slots:
		at_most(float(s.out), VfxData.f("vfx.light.energy_cap"), "energy value-capped")
	for l: OmniLight3D in lp.nodes:
		if l.visible:
			at_most(l.omni_range, VfxData.f("vfx.light.range_cap_m"), "range capped")
			check(is_equal_approx(l.omni_attenuation, VfxData.f("vfx.light.attenuation")), "falloff-limited")
	# The impact curve is under 10% by I+15 (bible 4.1), monotonic, never dropping over 35% of its peak in one frame (C1).
	var lp2 := LightPool.new()
	var h := lp2.request("impact", c, 1.0, 2.0, Vector3.ZERO)
	lp2.tick(0.0)
	var peak := float(lp2.slots[0].out)
	var prev := peak
	for k in 15:
		lp2.tick(DT)
		if not lp2.alive(h):
			break
		var e := float(lp2.slots[0].out)
		at_most(e, prev + 1e-6, "monotonic fade")
		at_most(prev - e, VfxData.f("vfx.fade_max_drop") * peak + 1e-6, "no drop over 35%% of the peak in a frame (frame %d)" % k)
		prev = e
	at_most(prev, 0.1 * peak, "impact light under 10% by I+15")
	lp.free()
	lp2.free()


func test_emitter_and_voxel_budgets_hold_under_load() -> void:
	var d := _director()
	var max_e := 0
	var max_v := 0
	var base_live := VoxelEmitter.live
	for k in 40:
		d.play(_opts(SCHOOLS[k % 6], "bolt" if k % 3 != 0 else "burst", k))
		for s in 3:
			d.step(DT)
			max_e = maxi(max_e, d.governor.emitters())
			max_v = maxi(max_v, d.governor.voxels())
			at_most(VoxelEmitter.live - base_live, VfxData.i("vfx.budget.emitters") + 6, "live emitter nodes stay near the budget")
	_run(d, 120)
	max_e = maxi(max_e, d.governor.emitters())
	at_most(max_e, VfxData.i("vfx.budget.emitters"), "at most 24 live effect emitters")
	at_most(max_v, VfxData.i("vfx.budget.voxels"), "at most 4000 live effect voxels")
	at_most(d.lights.active(), VfxData.i("vfx.light.budget"), "lights within the budget")
	report("load: 40 casts in 120 frames, peak %d emitters, %d voxels; governor evicted %d, scaled %d, refused %d" % [max_e, max_v, d.governor.evicted, d.governor.scaled, d.governor.refused])
	# Eviction sheds particles, never a spell: every bolt of the 40 still reaches its impact.
	var guard := 0
	while d.live() > 0 and guard < 900:
		d.step(DT)
		guard += 1
	var bolts := d.history.filter(func(h: Dictionary) -> bool: return String(h.form) == "bolt")
	var hit := bolts.filter(func(h: Dictionary) -> bool: return (h.beats as Dictionary).has("impact"))
	eq(hit.size(), bolts.size(), "every bolt under load reaches its impact beat (%d of %d)" % [hit.size(), bolts.size()])
	check(bolts.size() >= 26, "the 26 bolts ended (%d)" % bolts.size())
	# Protected effects are never evicted.
	var g := ClutterGovernor.new()
	g.admit(1, "threat", 20, 3000, 0, true)
	var r := g.admit(2, "impact", 10, 2000, 1)
	check(g.entries.has(1), "a protected threat stays")
	check(not bool(r.ok) or float(r.scale) < 1.0, "the impact is squeezed or refused instead")
	# Decals: at most 32; the oldest go first.
	var dp := DecalPool.new()
	for k in 40:
		dp.place("scorch", Vector3(k, 0, 0), Vector3.UP, 1.0, k)
		dp.tick(DT)
	var going := dp.live.filter(func(x: Dictionary) -> bool: return float(x.evict) < 0.0).size()
	at_most(going, VfxData.i("vfx.budget.decals"), "at most 32 decals not fading out")
	_run_decals(dp, 1.0)
	at_most(dp.count(), VfxData.i("vfx.budget.decals"), "evicted decals are gone after their 0.5 s")
	dp.clear()
	dp.free()
	_free_director(d)


func _run_decals(dp: DecalPool, s: float) -> void:
	for k in int(s / DT):
		dp.tick(DT)


# ------------------------------------------------------------------------------------------------ feel

func test_hitstop_frames_follow_the_energy() -> void:
	var strong := Tuning.f("cover.strong_hit_J")
	var want := [0, 1, 2, 3, 3]   # 0, 25, 40, 50, 60 ms in whole 60 fps frames, never longer
	var Js := [0.1, 0.4, 0.8, 1.5, 2.5]
	for k in 5:
		var kl := FeelService.klass_of(Js[k] * strong)
		eq(kl, k, "class of %.2f x strong" % Js[k])
		eq(FeelService.frames_of(kl, 60.0), want[k], "frames of class %d" % k)
		at_most(float(FeelService.frames_of(kl, 60.0)) * 1000.0 / 60.0, VfxData.f("vfx.hitstop.cap_ms"), "never over the 60 ms cap")
		at_most(float(FeelService.frames_of(kl, 120.0)) * 1000.0 / 120.0, VfxData.f("vfx.hitstop.cap_ms"), "at 120 Hz too")
	var prev := 0
	for k in 60:
		var n := FeelService.frames_of(FeelService.klass_of(float(k) * 0.05 * strong), 60.0)
		check(n >= prev, "hitstop never shrinks as the energy grows")
		prev = n
	eq(FeelService.klass_of(0.3 * strong, {"bone": true}), 3, "a broken bone is at least heavy")
	eq(FeelService.klass_of(0.3 * strong, {"great": true}), 4, "a sever / Ward break is great")
	eq(FeelService.klass_of(0.8 * strong, {"charge": 2.2}), 3, "a full charge adds a class")
	# Frame-exact hold, counted by frames; a second hit within 150 ms extends, never adds.
	var fs := FeelService.new()
	fs.mode = FeelService.Mode.NETWORKED
	var ts := Engine.time_scale
	var n1 := fs.hit(1.5 * strong)
	eq(n1, 3, "a heavy hit holds 3 frames")
	check(fs.frozen, "frozen at once")
	fs.tick(DT)
	var n2 := fs.hit(0.8 * strong)
	eq(n2, 2, "a solid hit 1 frame later extends to its own length (2 left), not 2 + 2")
	var held := 0
	while fs.frozen and held < 20:
		fs.tick(DT)
		held += 1
	eq(held, 2, "held exactly the frames left")
	eq(Engine.time_scale, ts, "networked hitstop never touches the simulation's time")
	# Offline: time_scale dips and comes back.
	fs.mode = FeelService.Mode.OFFLINE
	fs.base_time_scale = 1.0
	fs.hit(2.5 * strong)
	near(Engine.time_scale, VfxData.f("vfx.hitstop.time_scale"), 1e-6, "offline hitstop dips time_scale")
	for k in 10:
		fs.tick(DT)
	near(Engine.time_scale, 1.0, 1e-6, "and returns")
	Engine.time_scale = ts
	fs.free()


func test_camera_stays_in_its_clamps() -> void:
	var fs := FeelService.new()
	fs.drive_time_scale = false
	for k in 8:
		fs.victim_kick(4, Vector3(1, 0, -1))
		fs.release_kick(2, 2.5, true)
		fs.add_trauma(1.0)
	var max_r := 0.0
	var max_t := 0.0
	for k in 40:
		fs.tick(DT)
		var o := fs.offset()
		max_r = maxf(max_r, (o[0] as Vector3).length())
		max_t = maxf(max_t, (o[1] as Vector3).length())
	at_most(max_r, VfxData.f("vfx.cam.clamp_deg") + 1e-4, "rotation clamped at 2 degrees")
	at_most(max_t, VfxData.f("vfx.cam.translate_max_m") + 1e-6, "translation at most 2 cm")
	check(max_r > 0.2, "but the hits are felt (%.2f deg)" % max_r)
	fs.camera_frozen = true
	eq(fs.offset()[0], Vector3.ZERO, "nothing while the camera is frozen for drawing")
	fs.camera_frozen = false
	fs.reduce_motion = true
	fs.kicks.clear()
	fs.trauma = 1.0
	eq(fs.offset()[0], Vector3.ZERO, "reduce motion: no shake")
	fs.free()


# ------------------------------------------------------------------------------------------------ sound and beats

func test_sound_cues_fire_on_the_beat_frame() -> void:
	for fm: String in ["bolt", "burst", "rune"]:
		var d := _director()
		var fx := d.play(_opts("fire", fm, 1))
		var steps := 0
		while d.live() > 0 and steps < 2000:
			d.step(DT)
			steps += 1
		fx = null
		eq(d.history.size(), 1, "%s ended" % fm)
		if d.history.is_empty():
			_free_director(d)
			continue
		var rec: Dictionary = d.history.back()
		var fired := {}
		for c: Dictionary in d.cues.fired:
			if not fired.has(c.cue):
				fired[c.cue] = int(c.frame)
			eq(int(c.frame), int(c.want), "%s %s fires on its own frame, never late" % [fm, c.cue])
		var beats: Dictionary = rec.beats
		check(beats.has("release"), "%s has a release beat" % fm)
		eq(int(fired.get("release", -1)), int(beats.release.frame), "%s: the release sound on the release frame N" % fm)
		if beats.has("impact"):
			eq(int(fired.get("impact", -1)), int(beats.impact.frame), "%s: the impact sound on the impact frame I" % fm)
		if fm == "bolt":
			eq(int(fired.get("orb_seat", -1)), int(beats.orb.frame), "the orb's seat on its forming frame")
			check(int(beats.impact.frame) > int(beats.release.frame), "impact after release")
			report("bolt beats (director frames at 60 fps): %s; gaps (files not in this branch): %s" % [beats, d.cues.gaps.keys()])
		_free_director(d)
	# Slowed or coarse, every beat still fires once, in order.
	for dt: float in [1.0 / 240.0, 1.0 / 30.0]:
		var d := _director()
		d.play(_opts("earth", "bolt", 2))
		var steps := 0
		while d.live() > 0 and steps < int(10.0 / dt):
			d.step(dt)
			steps += 1
		eq(d.history.size(), 1, "the cast ended at dt %.4f" % dt)
		if d.history.is_empty():
			_free_director(d)
			continue
		var bt: Dictionary = d.history.back().beats
		check(bt.has("orb") and bt.has("release") and bt.has("impact"), "all beats at dt %.4f" % dt)
		eq(d.cues.fired.filter(func(c: Dictionary) -> bool: return String(c.cue).begins_with("release")).size(), 1, "the release cue once at dt %.4f" % dt)
		eq(d.cues.fired.filter(func(c: Dictionary) -> bool: return c.cue == "release_earth").size(), 1, "earth's release plays its own take")
		_free_director(d)


func test_every_school_and_form_plays_and_hits() -> void:
	var hits := {}
	for sc: String in SCHOOLS:
		for fm: String in FORMS:
			if fm == "wall":
				continue   # (a wall is a barrier: it strikes no blow of its own; it is played in the leak and load runs)
			var d := _director()
			var o := _opts(sc, fm, 0)
			o["to"] = Vector3(0, 1.0, -6.0) if fm != "burst" else Vector3(0, 1.2, -1.2)
			o["surface"] = "stone"
			o["on_impact"] = func(_fx: SpellFx, _at: Vector3, _n: Vector3, j: float) -> void: hits["%s.%s" % [sc, fm]] = j
			var fx := d.play(o)
			var max_parts := 0
			for k in 600:
				d.step(DT)
				max_parts = maxi(max_parts, fx.parts.size() if is_instance_valid(fx) else 0)
				if d.live() == 0:
					break
			eq(d.live(), 0, "%s %s ends" % [sc, fm])
			check(hits.has("%s.%s" % [sc, fm]), "%s %s reaches its target through on_impact (the damage path)" % [sc, fm])
			at_least(max_parts, 2, "%s %s is layered" % [sc, fm])
			_free_director(d)
	for v: String in ["perfect", "crumble", "backfire", "echo", "mix:ice"]:
		var d := _director()
		var o := _opts("fire", "bolt", 0)
		o["variant"] = v
		d.play(o)
		_run(d, 400)
		eq(d.live(), 0, "variant %s ends" % v)
		if v == "perfect":
			check(d.cues.fired.any(func(c: Dictionary) -> bool: return c.cue == "perfect"), "the perfect bell rings")
		if v == "backfire":
			check(d.cues.fired.any(func(c: Dictionary) -> bool: return c.cue == "misfire"), "a backfire misfires")
		_free_director(d)


# ------------------------------------------------------------------------------------------------ leaks

func test_no_leaks_after_200_plays() -> void:
	var d := _director()
	# The same 200 plays twice: the first warms the caches (materials, textures, shaders: made once per look and kept,
	# bible 6.11), the second must end exactly where it began.
	_plays_200(d)
	var objs0 := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var live0 := VoxelEmitter.live
	_plays_200(d)
	eq(d.live(), 0, "every effect ended")
	eq(d.lights.active(), 0, "no light left on")
	eq(d.decals.count(), 0, "no decal left")
	eq(VoxelEmitter.live, live0, "no emitter left")
	eq(d.governor.entries.size(), 0, "the governor holds nothing")
	var objs1 := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	eq(objs1, objs0, "object count back where it was after 200 plays")
	report("200 plays: live objects (ObjectDB: nodes, meshes, materials) %d -> %d, played %d" % [objs0, objs1, d.played])
	_free_director(d)


func _plays_200(d: VfxDirector) -> void:
	var plays := 0
	while plays < 200:
		for b in 10:
			d.play(_opts(SCHOOLS[plays % 6], FORMS[(plays / 6) % 5], plays + 2000))
			plays += 1
		_run(d, 240)
	_run(d, 600)
	_run_decal_life(d)


func _run_decal_life(d: VfxDirector) -> void:
	var longest := 0.0
	for kd: Dictionary in (VfxData.dict("vfx.decal.kinds") as Dictionary).values():
		longest = maxf(longest, float(kd.life_s))
	for k in int((longest + 1.0) / (1.0 / 30.0)):
		d.step(1.0 / 30.0)


# ------------------------------------------------------------------------------------------------ the bolt's beats

func test_bolt_hero_shapes_per_school() -> void:
	# Release and impact draw the school's own crisp shape (never a round flash), deterministically, fading by the
	# C1 cap, the impact brightest on its peak frame I (bible 4.1, 1.4, 8.5).
	var cap := VfxData.f("vfx.fade_max_drop")
	for sc: String in SCHOOLS + ["blades"]:
		for beat: String in ["release", "impact"]:
			var a0 := HeroFx.release(sc, 0.0, 1.0, 77) if beat == "release" else HeroFx.impact(sc, 0.0, 1.0, 77, Vector3(0, 0, -1))
			var a1 := HeroFx.release(sc, 0.0, 1.0, 77) if beat == "release" else HeroFx.impact(sc, 0.0, 1.0, 77, Vector3(0, 0, -1))
			at_least(a0.size(), 4, "%s %s draws a shape on its first frame" % [sc, beat])
			eq(str(a0), str(a1), "%s %s: the same seed, the same cubes" % [sc, beat])
			var prev := 1.0
			var life := HeroFx.life(sc, beat)
			for f in int(life) + 2:
				var fv := HeroFx.fade(sc, beat, float(f))
				at_most(fv, prev, "%s %s fade never rises (frame %d)" % [sc, beat, f])
				at_most(prev - fv, cap + 0.0001, "%s %s fade drops at most %.0f%% a frame (frame %d)" % [sc, beat, cap * 100.0, f])
				prev = fv
			eq(HeroFx.fade(sc, beat, life), 0.0, "%s %s has faded out by the end of its life" % [sc, beat])
		var peak := 0.0
		for c: Array in HeroFx.impact(sc, 0.0, 1.0, 5, Vector3(0, 0, -1)):
			peak = maxf(peak, float(c[3]))
		for f in range(1, int(HeroFx.life(sc, "impact"))):
			var e := 0.0
			for c: Array in HeroFx.impact(sc, float(f), 1.0, 5, Vector3(0, 0, -1)):
				e = maxf(e, float(c[3]))
			at_most(e * HeroFx.fade(sc, "impact", float(f)), peak + 0.0001, "%s: no impact frame outshines the peak I (frame %d)" % [sc, f])
	# Fire climbs: on a wall (normal +Z, world up = +Y of the world = local -Z of the impact frame here) its petals lean up it.
	var up_l := Vector3(0, 0, -1)
	var ys := 0.0
	for c: Array in HeroFx.impact("fire", 14.0, 1.0, 3, up_l):
		ys += (c[0] as Vector3).dot(up_l)
	check(ys > 0.0, "fire's petals climb the wall (%.2f)" % ys)
	# Ice's frost creep grows in steps: one segment per 4 frames.
	# (compared once the star flash and the core have gone, so only the creep is counted)
	check(HeroFx.impact("ice", 13.0, 1.0, 3, up_l).size() > HeroFx.impact("ice", 5.0, 1.0, 3, up_l).size(), "frost creeps outward")


func test_glyph_pours_into_the_orb() -> void:
	# Bible 3.2: the drawn glyph collapses into the wand tip, the last of it arriving on the orb's forming frame.
	var d := _director()
	var o := _opts("fire", "bolt", 1)
	o["glyph_at"] = Vector3(0.2, 1.45, -0.75)
	var fx := d.play(o)
	d.step(DT)
	check(fx._glyph_in != null and fx._glyph_in.count > 20, "the glyph is drawn on frame 1 (%d cells)" % (fx._glyph_in.count if fx._glyph_in != null else 0))
	var first := fx._glyph_in.count if fx._glyph_in != null else 0
	while fx.f < fx.form_frames - 2:
		d.step(DT)
	check(fx._glyph_in != null and fx._glyph_in.count < first, "cells pour in as the stroke order reaches them")
	while fx.f < fx.form_frames + 1:
		d.step(DT)
	check(fx._glyph_in == null or fx._glyph_in.count == 0, "the glyph is gone into the orb by its forming frame")
	check(fx.beats.has("orb"), "the orb formed")
	_free_director(d)


func test_variants_and_ward_read() -> void:
	# Perfect: a white pin-line on the nose for the spell's whole life; Ward: the burst spreads along the pane.
	var counts := {}
	for v: String in ["", "perfect"]:
		var d := _director()
		var o := _opts("ice", "bolt", 1)
		o["variant"] = v
		o["id"] = 4242
		var fx := d.play(o)
		while not fx.beats.has("release"):
			d.step(DT)
		d.step(DT)
		counts[v] = fx._body.count if fx._body != null else 0
		_free_director(d)
	eq(int(counts["perfect"]) - int(counts[""]), int(VfxData.dict("vfx.variant").perfect.pin_vox), "the Perfect pin-line rides the nose")
	var d2 := _director()
	var o2 := _opts("fire", "bolt", 1)
	o2["surface"] = "ward"
	var fx2 := d2.play(o2)
	while not fx2.beats.has("impact"):
		d2.step(DT)
	var flat := 0
	var spread := VfxData.f("vfx.ward.flatten_spread_deg")
	for p: Dictionary in fx2.parts:
		if p.node is VoxelEmitter:
			var pm := (p.node as VoxelEmitter).process_material as ShaderMaterial
			if pm != null and float(pm.get_shader_parameter("spread_deg")) >= spread - 0.01:
				flat += 1
	at_least(flat, 1, "the impact on a Ward spreads along the pane")
	_free_director(d2)
	# Every school names its wound surface, and each mode has its numbers.
	for sc: String in SCHOOLS:
		var modes: Array = (VfxData.dict("vfx.wound.modes") as Dictionary).get(sc, [])
		at_least(modes.size(), 1, "%s has a wound surface" % sc)
		for m: String in modes + ["flash"]:
			check(VfxData.has("vfx.wound." + m) and VfxData.dict("vfx.wound." + m).has("life_s") or m == "flash", "wound mode %s has its numbers" % m)


func test_air_never_draws_a_circle_and_water_never_a_clean_rim() -> void:
	# Bolt pass 2 (the lead's notes): air's rings read as a reticle and as telekinesis at 12 m; water's white rim read as
	# a letter. Air's release and its body are spirals (their cubes spread over many radii); telekinesis keeps its ring.
	var spread := func(cubes: Array) -> float:
		var lo := INF
		var hi := 0.0
		for c: Array in cubes:
			var p := c[0] as Vector3
			var r := Vector2(p.x, p.y).length()
			lo = minf(lo, r)
			hi = maxf(hi, r)
		return (hi - lo) / maxf(hi, 0.0001)
	at_least(float(spread.call(VoxelShape.release_ring("air", 1.0))), 0.5, "air's release gust spans radii (a spiral, not a ring)")
	at_most(float(spread.call(VoxelShape.release_ring("telekinesis", 1.0))), 0.45, "telekinesis keeps its ring (outer and inner ripple)")
	at_least(float(spread.call(VoxelShape.body("air", 0.45, "travel", VfxSeed.rng(3, "body", 0)))), 0.5, "the air bolt is a vortex tightening to its nose")
	# Water: the splat lip has gaps and uneven radii (counted on the first frames, while the splat lives).
	var radii := {}
	var n := 0
	for c: Array in HeroFx.impact("water", 2.0, 1.0, 11, Vector3(0, 0, -1)):
		var p := c[0] as Vector3
		if absf(p.y) > 0.0001 and Vector2(p.x, p.z).length() > 0.1:
			radii[snappedf(Vector2(p.x, p.z).length(), 0.01)] = true
			n += 1
	at_least(radii.size(), 4, "water's lip breaks into drops at several radii (%d cubes)" % n)
	# Earth's body glows faintly through its blocks and its seam (it read black in flight).
	var lit := 0
	for c: Array in VoxelShape.body("earth", 0.45, "travel", VfxSeed.rng(3, "body", 0)):
		if float(c[3]) > 0.0:
			lit += 1
	at_least(lit, 10, "earth's blocks carry the charge's faint glow")


# ------------------------------------------------------------------------------------------------ fix round 1

## A fading shape goes to nothing, never to a dark cube (bible 1.4 C1, C4): its energy cubes switch to the additive pass
## (a depth pass, then blend_add: energy x f^2 added to the frame), its matter cubes shrink out; at full strength both
## are drawn solid as before.
func test_fading_shapes_fade_to_nothing() -> void:
	var s := VoxelShape.new()
	s.set_cubes([VoxelShape.cube(Vector3.ZERO, 0.05, Color.WHITE, 2.0, 0.0), VoxelShape.cube(Vector3.ONE * 0.05, 0.05, Color.WHITE, 1.0, 0.0),
		VoxelShape.cube(Vector3.UP * 0.1, 0.05, Color(0.3, 0.2, 0.1), 0.0, 1.0), VoxelShape.cube(Vector3.DOWN * 0.1, 0.05, Color(0.1, 0.2, 0.6), 0.25, 1.0)])
	eq(s.light_count, 2, "emissive unbevelled cubes are energy")
	eq(s.matter_count, 2, "shaded and bevelled cubes are matter (a faint inner light stays matter)")
	s.set_fade(1.0)
	check(not s.fading and s.light.material_override == VoxelShape.shared_material(), "full strength: drawn solid")
	s.set_fade(0.1)
	check(s.fading and s.light.material_override == VoxelShape.fading_material(), "fading: the energy is on the additive material")
	var add: ShaderMaterial = VoxelShape.fading_material().next_pass
	check(add != null and add.shader.code.contains("blend_add") and add.shader.code.contains("fade * fade"), "the additive pass fades energy x f^2")
	check(VoxelShape.fading_material().shader.code.contains("ALPHA = 0.0") and VoxelShape.fading_material().shader.code.contains("depth_draw_always"), "the depth pass writes no colour")
	check(not add.shader.code.contains("EMISSION") and add.shader.code.contains("unshaded"), "nothing of a spent cube is lit or shaded: it adds 0")
	check(VoxelShape.shared_material().shader.code.contains("VERTEX *= s"), "matter shrinks out as its shape fades")
	s.set_fade(1.0)
	check(not s.fading, "back to solid at full strength")
	s.free()


## The charged orb carries its school's pattern code at orb scale (fix round 1): air its 3 arms with an empty middle and
## no specks, earth a seam outline on its edges, ice its 4-point star, telekinesis its rim without the halo; the fuse in
## the school's edge colour, under the orb.
func test_orb_pattern_codes() -> void:
	var pal := VfxPalette.get_default()
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var m := VfxData.at("vfx.size.orb_m", 1)
	var air := VoxelShape.body("air", m, "orb", r, pal)
	var empty := true
	for c: Array in air:
		if (c[0] as Vector3).length() < m * 0.5 * 0.2:
			empty = false
	check(empty, "air's orb: its middle is empty")
	eq((VfxData.arr("vfx.recipe.air.orb")).size(), 0, "air's orb throws no specks into its middle")
	var earth := VoxelShape.body("earth", m, "orb", r, pal)
	var seam := earth.filter(func(c: Array) -> bool: return float(c[1]) <= float(VfxData.arr("vfx.voxel_m")[0]) + 0.0001 and float(c[3]) > 0.0)
	at_least(seam.size(), 12 * 3, "earth's orb: a seam line along its edges")
	var ice := VoxelShape.body("ice", m, "orb", r, pal)
	var sv := float(VfxData.arr("vfx.voxel_m")[0])
	var eg := float(((VfxData.dict("vfx.hero.ice") as Dictionary).release as Dictionary).e_glint) * float(VfxData.dict("vfx.body.ice").star_hold_k)
	var glints := ice.filter(func(c: Array) -> bool: return (c[0] as Vector3).z < -m * 0.45 - sv * 0.5 and float(c[3]) >= eg * 0.5 - 0.001)
	at_least(glints.size(), 16, "ice's orb: a 4-point star on its nose")
	var tk := VoxelShape.body("telekinesis", m, "orb", r, pal)
	var far := tk.filter(func(c: Array) -> bool: return (c[0] as Vector3).length() > m * 0.5 * 1.2)
	eq(far.size(), 0, "telekinesis's orb: the rim alone, no outer halo")
	var d := _director()
	var fx := d.play(_opts("water", "bolt", 1))
	_run(d, int(VfxData.at("vfx.size.form_frames", 1)) + 4)
	check(fx._fuse != null and fx._fuse.count > 0, "the fuse is drawn")
	var want := pal.color("water", "edge")
	check(fx.fuse_color.is_equal_approx(want), "the fuse is in the school's edge colour")
	var fz := VoxelShape.fuse(0.2, 0.5, want)
	check(fz.all(func(c: Array) -> bool: return (c[2] as Color).is_equal_approx(want)), "every fuse voxel in that colour")
	at_most(float((VfxData.dict("vfx.orb.fuse_look") as Dictionary).lit), 1.0, "lit fuse voxels stay under the orb's step")
	_free_director(d)


## On the release frame the orb's own secondaries go with it: nothing orb-sized hangs at the wand after the bolt leaves.
func test_no_orb_remnant_after_release() -> void:
	for sc: String in SCHOOLS:
		var d := _director()
		var fx := d.play(_opts(sc, "bolt", 1))
		while fx.f < fx.fire_f and d.live() > 0:
			d.step(DT)
		d.step(DT)
		var left := fx.parts.filter(func(p: Dictionary) -> bool: return p.kind == "emitter" and String(p.data.get("follow", "")) == "orb")
		eq(left.size(), 0, "%s: no orb secondaries after N" % sc)
		check(fx._orb == null and fx._fuse == null, "%s: the orb and the fuse are gone at N" % sc)
		_free_director(d)


## The camera's kick and shake run on through an offline hitstop (bible 6.1): the stop dips the world, not the camera.
func test_camera_runs_through_the_hitstop() -> void:
	var d := _director()
	d.feel.drive_time_scale = true
	d.feel.victim_kick(4, Vector3.FORWARD)
	d.feel.hit(1000.0, {"great": true})
	check(d.feel.frozen, "a great hit freezes")
	var k0 := float((d.feel.kicks[0] as Dictionary).t)
	d.step(DT * Engine.time_scale)
	var k1 := float((d.feel.kicks[0] as Dictionary).t)
	check(d.feel.frozen, "still in the stop")
	near(k1 - k0, DT, DT * 0.1, "the kick's clock runs at full speed through the stop")
	d.feel.drive_time_scale = false
	Engine.time_scale = 1.0
	_free_director(d)


## The short release takes start on N. The old stand-in's 0.3 s lead-in was longer than either new take.
func test_release_sound_lands_on_its_frame() -> void:
	var cues: Dictionary = VfxData.dict("vfx.sound.cues")
	eq(float((cues.release as Dictionary).get("from_s", 0.0)), 0.0, "release plays from the beginning")
	for sc: String in ["earth", "ice"]:
		check(cues.has("release_" + sc), "%s has its own release" % sc)
	var gaps := str(VfxData.arr("vfx.sound.gaps"))
	for sc: String in ["fire", "water", "air", "telekinesis"]:
		eq(SoundBank.resolve("spell.%s.cast" % sc), "spell.%s.cast" % sc, sc + " has a real release")
		check(not gaps.contains("per-school release"), "no unresolved school release")


## Unknown names still get a fired record with an empty file. Check the actual
## resolver, including literal calls that never made it into the cue table.
func test_spell_cue_calls_have_bundled_sounds() -> void:
	var sound := SoundCues.new()
	sound.extra_dir = ""
	sound.muted = true
	var direct := RegEx.new()
	eq(direct.compile('(?<![a-zA-Z_])(?:_?cue|[a-zA-Z_]*cues[.]schedule)[(]"([a-z_0-9]+)"(?:,| if )'), OK, "literal cue matcher compiles")
	var seen := {}
	for folder: String in ["res://scripts/duel", "res://scripts/duel/pairs", "res://scripts/ordan/vfx"]:
		for file: String in DirAccess.get_files_at(folder):
			if not file.ends_with(".gd"):
				continue
			var path := folder.path_join(file)
			for hit: RegExMatch in direct.search_all(FileAccess.get_file_as_string(path)):
				seen[hit.get_string(1)] = path
	for cue: String in seen:
		check(sound.cues.has(cue), "%s calls unregistered cue %s" % [seen[cue], cue])
	for cue: String in ["blade_air", "rune_trigger", "mark_stamp", "mark_detonate", "mark_clear", "tether_strain", "tether_snap"]:
		check(seen.has(cue), "source scan covers %s" % cue)
		for take in maxi(sound.takes, 1):
			sound.schedule(cue, 0, Vector3.ZERO, take)
			sound.tick(0)
			var path := String(sound.fired.back().file)
			check(not path.is_empty(), "%s take %d must resolve" % [cue, take + 1])
			if path.is_empty():
				continue
			var clip := sound._one_shot(path)
			check(clip != null and clip.get_length() > 0.0, "%s loads a non-empty clip" % path)
			if clip is AudioStreamWAV:
				eq(clip.loop_mode, AudioStreamWAV.LOOP_DISABLED, "%s must be a one-shot" % path)
			elif clip is AudioStreamOggVorbis:
				check(not clip.loop, "%s must be a one-shot" % path)
	sound.free()


## A cue shares its playback offset across all takes, including alternate files and the take 1 fallback.
func test_sound_offsets_are_inside_every_playable_take() -> void:
	var sound := SoundCues.new()
	sound.extra_dir = ""  # Check shipped files even if a lab sound folder is set.
	for cue: String in sound.cues:
		var info: Dictionary = sound.cues[cue]
		var offset := float(info.get("from_s", 0.0))
		for take in range(1, maxi(sound.takes, 1) + 1):
			var found := false
			for source: String in [info.file] + (info.get("alt", []) as Array):
				var path := sound._resolve(source, take)
				if path.is_empty():
					continue
				found = true
				var stream := load(path) as AudioStream
				check(stream != null, "%s can load %s" % [cue, path])
				if stream != null:
					check(offset >= 0.0 and offset < stream.get_length(), "%s offset %s outside %s (%s s)" % [cue, offset, path, stream.get_length()])
			check(found, "%s take %d has a source" % [cue, take])
	sound.free()


## Fix round 1, second pass (measured from the foe's camera): no school's charged orb or body is a near-white ring or
## crest. Telekinesis's rim is violet with a near-white voxel every `core_every`, and its lens adds a violet rim, not the
## near-white core; water's crest and the ice star sit under the core rule's clipping energies.
func test_ladder_bright_shares() -> void:
	var pal := VfxPalette.get_default()
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var m := VfxData.at("vfx.size.orb_m", 1)
	var tk := VoxelShape.body("telekinesis", m, "orb", r, pal)
	var core := pal.color("telekinesis", "core")
	var n_core := tk.filter(func(c: Array) -> bool: return (c[2] as Color).is_equal_approx(core)).size()
	var te: Dictionary = VfxData.dict("vfx.body.telekinesis")
	at_most(float(n_core) / float(maxi(1, tk.size())), 1.0 / float(te.core_every) + 0.01, "telekinesis's rim: near-white on at most every %dth voxel" % int(te.core_every))
	check(String((VfxData.dict("vfx.distort.lens_rim") as Dictionary).layer) != "core", "the lens adds a coloured rim, not the near-white core")
	at_most(float((VfxData.dict("vfx.body.water") as Dictionary).crest), 1.0, "water's crest under clipping energy")
	var ice := VoxelShape.body("ice", m, "body", r, pal)
	var top := 0.0
	for c: Array in ice:
		top = maxf(top, float(c[3]))
	at_most(top, 2.0, "no ice voxel over 2.0 energy in flight (the held star and tip glints)")


## Broken ice on the floor is ice and no dark blue figure: its cubes are matter which the room lights (none only glows), its
## dark ridges have taken its clear blue, and a shard that stopped upright is drawn lying on the same ground.
func test_broken_ice_lies_and_is_lit_by_the_room() -> void:
	var sp := SolidPieces.new()
	var p := SolidPieces.Piece.new()
	p.id = 1
	p.school = "ice"
	p.mat = "ice_shard"
	p.state = SolidPieces.REST
	p.cubes = VoxelShape.body("ice", 0.45, "travel", VfxSeed.rng(1, "body", 0))
	p.basis = SolidPieces.basis_fwd(Vector3.DOWN)
	SolidPieces.fit(p)
	p.pos = Vector3(0, SolidPieces.reach(p, Vector3.UP), 0)
	p.prev = p.pos
	p.age = 2.0
	p.hit_age = 0.0
	sp.pieces.append(p)
	var d := SolidDraw.new()
	d.src = sp
	d._process(1.0)
	check(d.matter_count > 40 and d.light_count == 0, "all of it is matter: %d and %d that only glow" % [d.matter_count, d.light_count])
	var x := SolidDraw.lying(p, sp.world_xform(p), 1.0)
	var top := 0.0
	var low := INF
	for c: Array in p.cubes:
		top = maxf(top, (x * (c[0] as Vector3)).y)
		low = minf(low, (x * (c[0] as Vector3)).y)
	check(p.pos.y > 0.3 and top < 0.35 and low > -0.03, "it stood %.2f m high, lies between %.2f and %.2f" % [p.pos.y * 2.0, low, top])
	check(x.basis.is_conformal(), "and is the same shape")
	for c: Array in p.cubes:
		check(SolidDraw.cooled(c, true, 1.0, 0.1)[2] != VfxPalette.get_default().color("ice", "edge"), "no dark ridge")
	d.free()
	sp.free()
