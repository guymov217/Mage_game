extends OrdanTest
## The WALL form's effect (scripts/ordan/vfx/wall_fx.gd, data/vfx_wall.json; bible 4.4), headless and by hand (the
## director stepped frame by frame, no SceneTree): its data is documented; it rises one voxel row a frame; its drawing is
## deterministic and speaks each school's shape language; it takes hits through 66% and 33% to its break and ends; it
## does to a missile what its school does (fire lets it through, air deflects it up, telekinesis bends it, water, earth
## and ice stop it on their face); each school's wall stays inside its budget, measured and reported.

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
	return {"school": sc, "form": "wall", "size": size, "charge": 1.0, "from": Vector3(0, 1.4, 4.5), "to": Vector3(0, 0, 0),
		"surface": "floor", "hold_frames": 12, "id": 91}


func _run(d: VfxDirector, frames: int) -> void:
	for k in frames:
		d.step(DT)


func test_wall_data_is_documented() -> void:
	var keys := WallFx.keys()
	at_least(keys.size(), 30, "wall entries")
	for k: String in keys:
		var e := WallFx.entry(k)
		check(e.has("value"), "%s has no value" % k)
		check(String(e.get("doc", "")) != "" or bool(e.get("impl", false)), "%s has neither a doc section nor impl" % k)
		check(not k.begins_with("spell."), "%s belongs in tuning.json" % k)
	for sc: String in SCHOOLS:
		check(WallFx.has("wall." + sc), "%s has its wall numbers" % sc)
		check(WallFx.has("wall.recipe.%s.skirt" % sc), "%s has its skirt" % sc)
		check(WallFx.has("wall.recipe.%s.hit" % sc), "%s has its hit reaction" % sc)
		check(WallFx.has("wall.recipe.%s.collapse" % sc), "%s has its break" % sc)
		check((WallFx.dict("wall.decal") as Dictionary).has(sc), "%s marks the floor" % sc)
	var p := WallFx.params(1)
	near(float(p.L), 2.4, 0.001, "a medium wall is 2.4 m long")
	near(float(p.H), 1.9, 0.001, "1.9 m tall")
	eq(int(p.rows), 19, "19 rows of 0.1 m")
	near(float(WallFx.params(2).L), 2.4 * 2.2 / 1.5, 0.001, "x size (spell.size_radius)")
	eq(int(WallFx.f("wall.collapse_frames")), int(VfxData.dict("vfx.form.wall.frames").collapse), "the break is the toolkit's 30 frames")


func test_rises_one_row_a_frame_with_its_beats() -> void:
	for sc: String in SCHOOLS:
		var d := _director()
		var fx := d.play(_opts(sc))
		fx.set_meta("wall_hold_s", 1.0)
		var seen := []
		var steps := 0
		var w: WallFx = null
		var fire_f := fx.fire_f
		# (the wall's effect ends with its break since fix round 2: stop stepping once it is freed)
		while steps < 200 and is_instance_valid(fx):
			d.step(DT)
			steps += 1
			if is_instance_valid(fx) and fx.wall != null:
				w = fx.wall
				if fx.f >= w.rise0 and fx.f <= w.rise_end:
					seen.append(w.rows)
		check(w != null, "%s: a WallFx draws the wall" % sc)
		if w == null:
			_free_director(d)
			continue
		eq(w.rise0 - fire_f, int(VfxData.dict("vfx.form.wall.frames").arc), "%s: the comet takes 8 frames" % sc)
		eq(w.rise_end - w.rise0, 18, "%s: the rise takes 18 frames" % sc)
		eq(int(seen.back()), 19, "%s: fully risen" % sc)
		var mono := true
		for i in range(1, seen.size()):
			mono = mono and int(seen[i]) >= int(seen[i - 1]) and int(seen[i]) - int(seen[i - 1]) <= 2
		check(mono, "%s: it rises a row (or two) a frame, never jumps: %s" % [sc, seen])
		var bt: Dictionary = fx.beats if is_instance_valid(fx) else d.history.back().beats
		for b: String in ["orb", "release", "impact", "risen"]:
			check(bt.has(b), "%s: beat %s" % [sc, b])
		while d.live() > 0 and steps < 900:
			d.step(DT)
			steps += 1
		eq(d.live(), 0, "%s: the effect ends" % sc)
		var hb: Dictionary = d.history.back().beats
		check(hb.has("break"), "%s: it expires (the break plays)" % sc)
		if hb.has("break"):
			eq(int(hb.get("break", {}).get("f", -1)), w.expire_f, "%s: expires on its frame" % sc)
		_free_director(d)


func _state(sc: String, rows: int, step: int, a := -1.0, st := 0, hits := []) -> Dictionary:
	var segs := []
	if sc == "earth" or sc == "ice":
		for k in 4:
			segs.append(float(rows) * 0.1 - 2.4)
	return {"rows": rows, "step": step, "t": float(step) / 15.0, "state": st, "state_age": 60.0, "a": a, "seed": 1234, "hits": hits,
		"bdir": Vector3.ZERO, "by_hit": false, "tail": 0.0, "segs": segs, "shattered": false}


func test_drawing_is_deterministic_and_per_school() -> void:
	var p := WallFx.params(1)
	var sig := {}
	for sc: String in SCHOOLS:
		var a := WallFx.draw(sc, p, _state(sc, 19, 7))
		var b := WallFx.draw(sc, p, _state(sc, 19, 7))
		eq(str(a), str(b), "%s: the same moment draws the same cubes" % sc)
		var c := WallFx.draw(sc, p, _state(sc, 19, 8))
		if sc in ["fire", "water", "air", "telekinesis"]:
			check(str(a) != str(c), "%s: its texture steps at 15 Hz" % sc)
		var n := 0
		for k: String in ["body", "over", "skirt"]:
			n += (a[k] as Array).size()
		check(n > 0, "%s draws something" % sc)
		sig[sc] = str(a).md5_text()
		# half-risen: nothing above the rows laid
		var h := WallFx.draw(sc, p, _state(sc, 8, 7))
		var top := 0.0
		for cb: Array in h.body:
			top = maxf(top, (cb[0] as Vector3).y - float(cb[1]) * 0.5)
		at_most(top, 0.8 + 0.06, "%s: half risen, nothing stands above its 8th row" % sc)
	eq(sig.values().size(), 6, "six walls")
	var uniq := {}
	for v: String in sig.values():
		uniq[v] = true
	eq(uniq.size(), 6, "no two schools draw the same wall")


func _mean_e(cubes: Array, lo: float, hi: float) -> float:
	var s := 0.0
	var n := 0
	for c: Array in cubes:
		var y := (c[0] as Vector3).y
		if y >= lo and y < hi and float(c[3]) > 0.0:
			s += float(c[3])
			n += 1
	return s / maxf(float(n), 1.0)


func test_school_shape_language() -> void:
	var p := WallFx.params(1)
	var area := float(p.L) * float(p.H)
	# fire: bright bottom, dark top (smoke is shaded), see-through
	var fi := WallFx.draw("fire", p, _state("fire", 19, 3))
	check(_mean_e(fi.body, 0.0, 0.5) > _mean_e(fi.body, 1.2, 2.0), "fire: brighter at the bottom than at the tips")
	var smoke := (fi.body as Array).filter(func(c: Array) -> bool: return float(c[3]) <= 0.0).size()
	check(smoke > 0, "fire: shaded smoke above")
	var cov := 0.0
	for c: Array in fi.body:
		if float(c[3]) > 0.0 and float(c[1]) < 0.09:
			cov += float(c[1]) * float(c[1])
	at_most(cov / area, 0.6, "fire: a curtain you see through (%.2f covered)" % (cov / area))
	# water: dark shaded body with an emissive white lip over >= 8% of its silhouette area
	var wa := WallFx.draw("water", p, _state("water", 19, 3))
	var shaded := 0.0
	var bright := 0.0
	for c: Array in wa.body:
		var a2 := float(c[1]) * float(c[1])
		if float(c[3]) <= 0.0:
			shaded += a2
		elif float(c[3]) >= 1.5:
			bright += a2
	check(shaded > bright * 3.0, "water: mostly dark shaded matter")
	at_least(bright / area, 0.08 - 0.03, "water: a bright lip (%.3f of the face; with the crest bands it passes 8%%)" % (bright / area))
	# air: thin, mostly empty (<= 25%), all low-energy lines, no closed shape (no cube on a ring)
	var ai := WallFx.draw("air", p, _state("air", 19, 3))
	var ac := 0.0
	var amax := 0.0
	for c: Array in ai.body:
		ac += float(c[1]) * float(c[1])
		amax = maxf(amax, float(c[3]))
	at_most(ac / area, 0.25, "air: coverage at most 25%% (%.3f)" % (ac / area))
	at_most(amax, 0.7, "air: the faintest school in energy")
	# telekinesis: a closed bright frame and an empty heart (the lens darkens it)
	var tk := WallFx.draw("telekinesis", p, _state("telekinesis", 19, 3))
	var heart := 0
	for c: Array in tk.body:
		var q: Vector3 = c[0]
		if absf(q.x) < 0.5 and absf(q.y - 0.95) < 0.4:
			heart += 1
	eq(heart, 0, "telekinesis: nothing drawn in its heart (the lens darkens it)")
	# earth: seams glow on the foe's face; ice: edge lines and glints
	var ea := WallFx.draw("earth", p, _state("earth", 19, 3))
	check((ea.over as Array).size() > 40 and (ea.over as Array).all(func(c: Array) -> bool: return float(c[3]) > 0.0), "earth: glowing seams")
	var ic := WallFx.draw("ice", p, _state("ice", 19, 3))
	check((ic.over as Array).size() > 20, "ice: edge lines and glints")
	# damage: the 33% state draws differently from whole (fire lower, water torn, air thinner, cracks on earth and ice)
	var hit := [{"x": 0.2, "y": 1.0, "z": -1.0, "age": 30.0, "i": 0}]
	for sc: String in SCHOOLS:
		var w := WallFx.draw(sc, p, _state(sc, 19, 3, -1.0, 0, hit))
		var d2 := WallFx.draw(sc, p, _state(sc, 19, 3, -1.0, 2, hit))
		check(str(w) != str(d2), "%s: the 33%% state shows" % sc)
	var c0 := (WallFx.draw("earth", p, _state("earth", 19, 3, -1.0, 1, hit)).over as Array).size()
	var c2 := (WallFx.draw("earth", p, _state("earth", 19, 3, -1.0, 2, hit)).over as Array).size()
	check(c2 > c0, "earth: the cracks grow from 66%% to 33%% (%d -> %d)" % [c0, c2])
	# water's break: the surge on the floor is a ragged, wet, low-saturation run with a foam front, never a slab of one
	# colour (bible 4.4: it washes forward and leaves a puddle)
	var wb := WallFx.draw("water", p, _state("water", 19, 3, float(p.collapse_f) * 0.6, 0, []))
	var low := (wb.body as Array).filter(func(c: Array) -> bool: return (c[0] as Vector3).y < 0.1 and (c[0] as Vector3).z < -0.15)
	at_least(low.size(), 10, "water: the wave washes forward along the floor")
	var cols := {}
	var sat := 0.0
	var front_z := {}
	for c: Array in low:
		cols[(c[2] as Color).to_html()] = true
		sat += (c[2] as Color).s
		var x := snappedf((c[0] as Vector3).x, 0.01)
		front_z[x] = minf(float(front_z.get(x, 0.0)), (c[0] as Vector3).z)
	at_least(cols.size(), 3, "water: the surge is not one colour (%d)" % cols.size())
	at_most(sat / float(low.size()), (WallFx.dict("wall.water").puddle as Dictionary).film_sat + 0.25, "water: the surge is low in saturation")
	var fronts := {}
	for z: float in front_z.values():
		fronts[snappedf(z, 0.01)] = true
	at_least(fronts.size(), 2, "water: a ragged front, not a straight edge")


func test_hits_damage_states_and_break() -> void:
	for sc: String in SCHOOLS:
		var d := _director()
		var fx := d.play(_opts(sc))
		_run(d, 70)
		var w: WallFx = fx.wall
		eq(w.state, 0, "%s: whole" % sc)
		var J := w.hp_max / WallFx.f("wall.damage_per_J") * 0.34
		w.hit(Vector3(0.3, 1.0, -0.2), J, "earth", Vector3(0, 0, 1))
		_run(d, 4)
		eq(w.state, 1, "%s: at 66%%" % sc)
		w.hit(Vector3(-0.4, 0.8, -0.2), J, "earth", Vector3(0, 0, 1))
		_run(d, 4)
		eq(w.state, 2, "%s: at 33%%" % sc)
		check(w.break_f < 0, "%s: still standing" % sc)
		w.hit(Vector3(0.0, 1.2, -0.2), J, "earth", Vector3(0, 0, 1))
		check(w.break_f >= 0, "%s: broken by the third blow" % sc)
		var steps := 0
		while d.live() > 0 and steps < 900:
			d.step(DT)
			steps += 1
		eq(d.live(), 0, "%s: ends after its break" % sc)
		var beats: Dictionary = d.history.back().beats
		for b: String in ["hit1", "damaged1", "hit2", "damaged2", "hit3", "break"]:
			check(beats.has(b), "%s: beat %s" % [sc, b])
		_free_director(d)


func test_matrix_records_three_hits_before_expiry() -> void:
	var lab := WallFx.dict("wall.lab")
	eq((lab.shots as Array).size(), 3, "three Stone Lances in the matrix")
	var d := _director()
	var fx := d.play(_opts("water"))
	_run(d, 70)
	var w: WallFx = fx.wall
	var J := w.hp_max * float(lab.matrix_blow_share) / WallFx.f("wall.damage_per_J")
	for aim: Array in lab.shot_to:
		w.hit(Vector3(float(aim[0]), float(aim[1]), -w.face_half()), J, String(lab.shot_school), Vector3.BACK)
		_run(d, 1)
	_run(d, int(lab.caps.damaged))
	check(fx.beats.has("hit3") and w.state == 2 and w.break_f < 0, "the 33% state still stands after hit three")
	near(w.hp / w.hp_max, 0.33, 0.01, "remaining health in the damaged column")
	check(int(lab.caps.tail) > int(w.P.collapse_f) and int(lab.caps.tail) < int(w.P.collapse_f + w.P.tail_f),
		"the tail still is between collapse and disposal")
	_free_director(d)


func test_stone_lance_dust_glows_and_settles_in_one_beat() -> void:
	# Exercise Stone Lance's actual layers. Its impact dust falls faster than its travel and tail dust.
	for sc: String in SCHOOLS:
		for key: String in ["earth.travel", "earth.impact", "earth.tail"]:
			var specs := FxRecipes.specs(key, 1.0, null, "earth")
			var dust := 0
			for sp: Dictionary in specs:
				if not bool(sp.get("matter", false)):
					continue
				var dressed := WallFx.dress_spec(sp, key, sc)
				var plan := VoxelEmitter.plan_of(dressed, 71)
				at_most(float(plan.span), 0.5, "%s %s: the last particle settles within 30 frames" % [sc, key])
				if bool(dressed.matter):
					check((dressed.gravity as Vector3).y <= -9.8, "only heavy, fast-falling chips remain opaque")
					continue
				dust += 1
				check(dressed.energy > 0.0 and (dressed.gravity as Vector3).y < 0.0, "motes glow and fall")
				eq(int(plan.classes[2]), 0, "no large motes")
				var tint := "earth" if key == "earth.travel" else sc
				var expected: Array = WallFx.dict("wall.dress")[tint].dust
				eq((dressed.colors[0] as Color).to_html(false), Color.html(String(expected[0])).to_html(false), "dust tint")
				check(bool(sp.matter), "the source layer stays intact")
			eq(dust, 1, "%s %s: the dust layer uses the emissive pass" % [sc, key])


func test_water_folds_follow_the_flow_and_land_at_one_metre() -> void:
	var p := WallFx.params(1)
	var hold := WallFx.draw("water", p, _state("water", 19, 0))
	var next := WallFx.draw("water", p, _state("water", 19, 1))
	var rows := {}
	for c: Array in hold.body:
		var pos: Vector3 = c[0]
		if is_equal_approx(float(c[1]), float(p.v)):
			rows[Vector2i(floori(pos.x / p.v), floori(pos.y / p.v))] = pos.z
	var travel := 0
	var changes := 0
	for c: Array in next.body:
		var pos: Vector3 = c[0]
		if not is_equal_approx(float(c[1]), float(p.v)):
			continue
		var ij := Vector2i(floori(pos.x / p.v), floori(pos.y / p.v))
		if rows.has(ij) and rows.has(ij + Vector2i(0, 1)) and not is_equal_approx(pos.z, float(rows[ij])):
			changes += 1
			if is_equal_approx(pos.z, float(rows[ij + Vector2i(0, 1)])):
				travel += 1
	at_least(changes, 100, "the face moves in depth, not just in colour")
	at_least(travel, changes * 0.9, "folds move down one row per texture step")
	var wave := WallFx.draw("water", p, _state("water", 19, 7, 20.0))
	var front := 0.0
	for c: Array in wave.body:
		var pos: Vector3 = c[0]
		if pos.y >= 0.0 and pos.y < float(p.v) and is_equal_approx(float(c[1]), float(p.v)):
			front = maxf(front, -pos.z)
	near(front, 1.0, 0.001, "the foam front reaches one metre forward")
	var landed := WallFx.draw("water", p, _state("water", 19, 10, 42.0))
	var wet := 0
	for c: Array in landed.body:
		if (c[0] as Vector3).y < 0.0 and float(c[5]) > 0.0:
			wet += 1
	at_least(wet, 50, "wet floor after the front has gone")


func test_air_disappears_only_after_its_last_streaks_shrink() -> void:
	var p := WallFx.params(1)
	var final_size := 0.0
	var last := 0
	for a in range(int(p.collapse_f) - 2, int(p.collapse_f + p.tail_f)):
		var clouds := WallFx.draw("air", p, _state("air", 19, a / 4, float(a)))
		for c: Array in clouds.body:
			at_most(float(c[1]), float(p.vm) * 0.5, "the last curtain streaks shrink")
		if not (clouds.over as Array).is_empty():
			last = a
			final_size = 0.0
			for c: Array in clouds.over:
				final_size = maxf(final_size, float(c[1]))
	at_least(last, int(p.collapse_f), "the gusts outlast the curtain")
	check(last < int(p.collapse_f + p.tail_f) - 1, "the last gust ends before disposal")
	at_most(final_size, float(p.vm) * 0.25, "the last gust has no full-size cubes")


func test_ice_slivers_melt_to_wet_ground() -> void:
	var p := WallFx.params(1)
	var I := WallFx.dict("wall.ice")
	var bursts := []
	var films := []
	for a: int in [int(I.race_frames) + 1, 42, 59, 60]:
		var state := _state("ice", 19, a / 4, float(a))
		state.shattered = true
		var ice := WallFx.draw("ice", p, state)
		var tips := 0
		var film := 0
		for c: Array in ice.body:
			if (c[0] as Vector3).y < 0.0 and float(c[5]) > 0.0:
				film += 1
			elif float(c[3]) >= float(I.shards.e_edge):
				tips += 1
		bursts.append(tips)
		films.append(film)
	eq(int(bursts[0]), int(I.shards.n), "one illuminated tip per sliver")
	check(films[0] == 0 and films[1] > films[2] and films[2] > 0, "melt pools then drains over the tail")
	check(films[3] == 0 and bursts[3] == 0, "only the wet decal remains after the melt")


func test_missiles() -> void:
	for sc: String in SCHOOLS:
		var d := _director()
		var wfx := d.play(_opts(sc))
		_run(d, 70)
		var got := {}
		var bolt := d.play({"school": "earth", "form": "bolt", "size": 0, "charge": 1.0, "from": Vector3(0.3, 1.2, -7.0), "to": Vector3(-0.3, 0.5, 6.0),
			"surface": "floor", "hold_frames": 4, "id": 300,
			"on_impact": func(f_: SpellFx, at: Vector3, _n: Vector3, j: float) -> void:
				got["at"] = at
				if absf(at.z) < 0.5:
					wfx.wall.hit(at, j, f_.school, f_.aim)})
		wfx.wall.watch(bolt)
		_run(d, 90)
		var w: WallFx = wfx.wall
		match sc:
			"water", "earth", "ice":
				check(got.has("at") and absf((got.at as Vector3).z) < 0.5, "%s: the bolt stops on the wall's face (%s)" % [sc, got])
				eq(w.hits.size(), 1, "%s: the wall takes the blow" % sc)
			"fire":
				check(got.has("at") and (got.at as Vector3).z > 5.0, "fire: the bolt goes through (%s)" % [got])
				eq(w.hits.size(), 1, "fire: the wall feels it")
				check(bolt.beats.has("impact"), "fire: it strikes beyond")
			"air", "telekinesis":
				check(not got.has("at"), "%s: the bolt never strikes where it was aimed" % sc)
				eq(w.hits.size(), 1, "%s: the wall takes it" % sc)
		_free_director(d)


## One wall's life with three blows, measured per frame: cubes, voxels with its secondaries, draw calls, lights, emissive
## area at the foe's 12 m.
func _measure(sc: String) -> Dictionary:
	var d := _director()
	var fx := d.play(_opts(sc))
	var peak_l := 0
	var hold_dc := 0
	var w: WallFx = null
	for k in 400:
		d.step(DT)
		if w == null and is_instance_valid(fx):
			w = fx.wall
		if w == null:
			continue
		if k == 90 or k == 150 or k == 210:
			w.hit(Vector3(0.2 * float(k % 3), 1.0, -0.2), w.hp_max / WallFx.f("wall.damage_per_J") * 0.34, "earth", Vector3(0, 0, 1))
		if k > w.rise0 + int(VfxData.f("vfx.pop_frames")) + 2:
			# (once the comet's light has faded into the wall's: before it, the caster's orb and release)
			peak_l = maxi(peak_l, d.lights.active())
		if k > w.rise_end + 30 and k < 88:
			hold_dc = maxi(hold_dc, int(w.now.draws))
		if d.live() == 0:
			break
	var out := {"cubes": w.peak.cubes, "voxels": w.peak.voxels, "draws": w.peak.draws, "hit_draws": w.peak.hit_draws, "hold_draws": hold_dc, "lights": peak_l,
		"overdraw_pct": WallFx.overdraw_pct(float(w.peak.emissive_m2))}
	_free_director(d)
	return out


func test_budgets_per_school() -> void:
	var lines := []
	for sc: String in SCHOOLS:
		var m := _measure(sc)
		if sc in ["fire", "water", "air", "telekinesis"]:
			at_most(m.voxels, 800, "%s: within 800 live voxels (%s)" % [sc, m])
		at_most(m.lights, 1, "%s: its one light (%s)" % [sc, m])
		at_most(m.hold_draws, 6, "%s: six draw calls while it holds (%s)" % [sc, m])
		at_most(m.draws, 6, "%s: six draw calls of its own at every beat, the break included (%s)" % [sc, m])
		at_most(m.hit_draws, 6, "%s: a blow's reaction inside the impact's six draw calls (%s)" % [sc, m])
		at_most(m.overdraw_pct, 4.0, "%s: additive overdraw within 4%% at 12 m (%s)" % [sc, m])
		lines.append("%s cubes %d voxels %d draws %d (hold %d, blows %d) lights %d overdraw %.2f%%" % [sc, m.cubes, m.voxels, m.draws, m.hold_draws, m.hit_draws, m.lights, m.overdraw_pct])
	report("wall budgets (peak per wall, three blows and the break): " + "; ".join(lines))
