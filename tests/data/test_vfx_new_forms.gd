extends OrdanTest
## The three new forms' effects (bible 4.7 Mark, 4.8 Tether, 4.9 Orbit; scripts/ordan/vfx/mark_fx.gd, tether_fx.gd,
## orbit_fx.gd, data/vfx_new_forms.json), headless and by hand (the director stepped frame by frame, no SceneTree): every
## MVP school plays every beat in order; the Mark does no damage on landing and detonates once; the Tether's cord sags when
## slack, flows, strains and snaps into two halves; the Orbit forms its bodies, intercepts, strikes and re-spaces; drawings
## are deterministic; the data is documented; budgets hold.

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


func _run(d: VfxDirector, frames: int) -> void:
	for k in frames:
		d.step(DT)


## Steps until `fx` has ended (its tails and secondaries too), at most `cap` frames.
func _until_done(d: VfxDirector, fx: Variant, cap: int) -> void:
	for k in cap:
		if _ended(fx):
			return
		d.step(DT)


## An effect has ended when it says so or when its director has already freed it.
func _ended(fx: Variant) -> bool:
	return not is_instance_valid(fx) or (fx as SpellFx).done


func _play(d: VfxDirector, sc: String, fm: String, id: int, extra := {}) -> SpellFx:
	var o := {"school": sc, "form": fm, "size": 1, "charge": 1.0, "from": Vector3(0, 1.4, 6.0), "to": Vector3(1.2, 1.2, -6.0),
		"normal": Vector3(0, 0, 1), "surface": "body", "id": id, "hold_frames": 6}
	o.merge(extra, true)
	return d.play(o)


func _beat_order(fx: SpellFx, names: Array) -> bool:
	var last := -1
	for nm: String in names:
		if not fx.beats.has(nm):
			return false
		var f := int((fx.beats[nm] as Dictionary).f)
		if f < last:
			return false
		last = f
	return true


func test_new_forms_data_is_documented() -> void:
	var keys := NfData.keys()
	at_least(keys.size(), 25, "new-forms entries")
	for k: String in keys:
		var e := NfData.entry(k)
		check(e.has("value"), "%s has no value" % k)
		check(String(e.get("doc", "")) != "" or bool(e.get("impl", false)), "%s has neither a doc section nor impl" % k)
	for sc: String in SCHOOLS:
		check((NfData.dict("nf.mark.energy") as Dictionary).has(sc), "%s has a sigil energy" % sc)
		check((NfData.dict("nf.tether.school") as Dictionary).has(sc), "%s has a cord" % sc)
		check((NfData.dict("nf.rule.school_tether") as Dictionary).has(sc), "%s has its pull, break and reel" % sc)
		check((NfData.dict("nf.orbit.energy") as Dictionary).has(sc), "%s has an orbit energy" % sc)
	eq(NfData.arr("nf.mark.sigil_m"), [0.15, 0.22, 0.33], "the sigil's drawn sizes (DESIGN Mark, readability)")
	eq(float(NfData.dict("nf.rule.mark").detonate_mult), 2.0, "x2 on detonation")


func test_mark_lands_idles_detonates_once() -> void:
	for i in SCHOOLS.size():
		var sc: String = SCHOOLS[i]
		var d := _director()
		var fx := _play(d, sc, "mark", 300 + i)
		var landed_J := []
		fx.on_impact = func(_f: SpellFx, _a: Vector3, _n: Vector3, J: float) -> void: landed_J.append(J)
		_run(d, 70)
		check(fx.beats.has("release"), "%s mark released" % sc)
		check(fx.beats.has("land"), "%s mark landed" % sc)
		check(not fx.beats.has("impact"), "%s: a mark's landing is not an impact (no damage, no knock)" % sc)
		eq(landed_J.size(), 0, "%s: landing calls no hit" % sc)
		var m: MarkFx = fx.nf
		eq(m.state, "idle", "%s idles" % sc)
		check(m.sigil != null and m.sigil.count > 0, "%s sigil drawn" % sc)
		check(m.beacon != null and m.beacon.count > 0, "%s beacon drawn" % sc)
		_run(d, 30)
		m.detonate("fire", Vector3(0, 0, -1), 20.0)
		m.detonate("fire", Vector3(0, 0, -1), 20.0)
		_run(d, 4)
		check(_beat_order(fx, ["release", "land", "detonate"]), "%s beats in order" % sc)
		eq(m.state, "detonated", "%s detonated once" % sc)
		_until_done(d, fx, 60 * 8)
		check(_ended(fx), "%s mark ends after its detonation" % sc)
		_free_director(d)


func test_mark_clears_and_times_out() -> void:
	for i in SCHOOLS.size():
		var sc: String = SCHOOLS[i]
		var d := _director()
		var fx := _play(d, sc, "mark", 400 + i)
		_run(d, 80)
		var m: MarkFx = fx.nf
		m.clear("water" if sc == "fire" else "")
		_run(d, 2)
		eq(m.state, "cleared", "%s cleared" % sc)
		m.detonate("earth", Vector3.FORWARD, 10.0)
		check(not fx.beats.has("detonate"), "%s: a cleared mark never detonates" % sc)
		_until_done(d, fx, 60 * 8)
		check(_ended(fx), "%s mark gone after clearing" % sc)
		_free_director(d)
	# Time: 8 s and it unravels by itself.
	var d2 := _director()
	var f2 := _play(d2, "ice", "mark", 450)
	var b2: Dictionary = f2.beats   # (the beats outlive the effect, which its director frees when it ends)
	_run(d2, 60 * 9 + 60)
	check(b2.has("clear"), "an unexploded mark clears at its time")
	_free_director(d2)


func test_mark_sigil_sizes_and_determinism() -> void:
	var pal := VfxPalette.get_default()
	for sc: String in SCHOOLS:
		var c0 := MarkFx.glyph_upright(sc, 0.15)
		var c2 := MarkFx.glyph_upright(sc, 0.33)
		check(c2.size() > c0.size(), "%s: a great sigil has more cells than a small one" % sc)
		var span := 0.0
		for c: Array in c2:
			span = maxf(span, absf((c[0] as Vector3).x))
			check(absf((c[0] as Vector3).z) < 0.001, "%s sigil is flat" % sc)
		at_most(span, 0.33 * 0.5 + 0.03, "%s great sigil within its size" % sc)
		var a := MarkFx.sigil_cubes(sc, c2, 0.33, 5, 77, pal)
		var b := MarkFx.sigil_cubes(sc, c2, 0.33, 5, 77, pal)
		eq(a.size(), b.size(), "%s sigil deterministic" % sc)
		eq(str(a), str(b), "%s sigil deterministic (cubes)" % sc)
		var be := MarkFx.beacon_cubes(sc, 1.3, 77, pal)
		check(be.size() > 0, "%s beacon has motes" % sc)
		var top := 0.0
		for c: Array in be:
			top = maxf(top, (c[0] as Vector3).y)
		at_least(top, 0.5, "%s beacon stands at least 0.5 m over the sigil (12 m read)" % sc)
	# Only telekinesis has a dark heart (bible 2.3).
	for sc: String in SCHOOLS:
		var dark := 0
		for c: Array in MarkFx.sigil_cubes(sc, MarkFx.glyph_upright(sc, 0.22), 0.22, 0, 1, pal):
			if (c[2] as Color).get_luminance() < 0.06 and float(c[3]) == 0.0 and float(c[4]) == 0.0:
				dark += 1
		if sc == "telekinesis":
			check(dark > 10, "telekinesis's sigil has its dark lens heart")
		else:
			eq(dark, 0, "%s sigil has no dark lens heart" % sc)


func test_tether_latches_pulls_strains_snaps() -> void:
	for i in SCHOOLS.size():
		var sc: String = SCHOOLS[i]
		var d := _director()
		var fx := _play(d, sc, "tether", 500 + i)
		_run(d, 90)
		var t: TetherFx = fx.nf
		check(fx.beats.has("latch"), "%s head latched" % sc)
		eq(t.state, "latched", "%s waits for its second end" % sc)
		t.anchor_b(null, Vector3(-3.0, 1.2, -6.0))
		_run(d, 12)
		eq(t.state, "tied", "%s tied after the lash" % sc)
		t.set_pull(0.2, 1.5)
		_run(d, 2)
		var slack_n := t.cord.count
		var sag_slack := t._sag()
		t.set_pull(0.5, 0.0)
		_run(d, 2)
		at_most(t._sag(), sag_slack, "%s: a taut cord sags no more than a slack one" % sc)
		check(t.cord.count > 0 and slack_n > 0, "%s cord drawn" % sc)
		if sc == "telekinesis" or sc == "air":
			eq(sag_slack, 0.0, "%s never sags (a rod / a draft line)" % sc)
		else:
			check(sag_slack > 0.0, "%s sags when slack" % sc)
		t.set_pull(0.9, 0.0)
		_run(d, 8)
		check(fx.beats.has("strain"), "%s strains over 70%%" % sc)
		t.snap(0.5)
		_run(d, 4)
		check(_beat_order(fx, ["release", "latch", "second", "tied", "strain", "snap"]), "%s beats in order" % sc)
		check(t.halves != null and t.halves.count > 0, "%s halves drawn after the snap" % sc)
		_until_done(d, fx, 60 * 8)
		check(_ended(fx), "%s tether ends after its snap" % sc)
		_free_director(d)


func test_tether_cords_differ_by_school_and_flow() -> void:
	var pal := VfxPalette.get_default()
	var a := Vector3(0, 1.2, 0)
	var b := Vector3(4, 1.2, 0)
	var counts := {}
	for sc: String in SCHOOLS:
		var c0 := TetherFx.cord_cubes(sc, a, b, 0.0, 0.3, 0.0, 0, 9, pal)
		var c1 := TetherFx.cord_cubes(sc, a, b, 0.0, 0.3, 0.2, 3, 9, pal)
		check(c0.size() > 0, "%s cord has cubes" % sc)
		check(str(c0) != str(c1), "%s cord moves (flows) with time" % sc)
		counts[sc] = c0.size()
		at_most(c0.size(), 900, "%s 4 m cord within its voxel budget" % sc)
		eq(str(c0), str(TetherFx.cord_cubes(sc, a, b, 0.0, 0.3, 0.0, 0, 9, pal)), "%s cord deterministic" % sc)
	# Air is the emptiest (mostly empty, bible 2.2), earth among the heaviest.
	for sc: String in SCHOOLS:
		if sc != "air":
			check(int(counts.air) < int(counts[sc]), "air's draft line is emptier than %s's cord" % sc)


func test_orbit_forms_intercepts_strikes() -> void:
	for i in SCHOOLS.size():
		var sc: String = SCHOOLS[i]
		var d := _director()
		var fx := _play(d, sc, "orbit", 600 + i, {"to": Vector3(0, 1.2, 0)})
		_run(d, 60)
		var o: OrbitFx = fx.nf
		check(fx.beats.has("form"), "%s bodies formed" % sc)
		eq(o.alive().size(), 3, "%s: three bodies" % sc)
		for b: Dictionary in o.alive():
			var c := o.centre()
			var p: Vector3 = b.at
			at_most(absf(Vector2(p.x - c.x, p.z - c.z).length() - o.R), 0.05, "%s body on its circle" % sc)
		var bolt := d.play({"school": "earth", "form": "bolt", "size": 0, "charge": 1.0, "from": Vector3(0, 1.3, -10.0), "to": Vector3(0, 1.3, 6.0),
			"surface": "none", "id": 700 + i, "hold_frames": 1})
		_run(d, 20)
		check(o.intercept(bolt), "%s intercepts" % sc)
		_run(d, 10)
		check(fx.beats.has("intercept"), "%s intercept beat" % sc)
		eq(o.alive().size(), 2, "%s: one body spent on the missile" % sc)
		if sc == "air":
			check(not bolt.beats.has("impact"), "air turns the missile away: it never strikes")
		else:
			check(bolt.beats.has("impact"), "%s stops the missile where they meet" % sc)
		var hits := []
		check(o.strike(func() -> Vector3: return Vector3(1.6, 1.2, 0.5), func(_f: SpellFx, _a: Vector3, _n: Vector3, J: float) -> void: hits.append(J)), "%s strikes" % sc)
		_run(d, 14)
		check(fx.beats.has("strike"), "%s strike beat" % sc)
		eq(hits.size(), 1, "%s strike lands one blow through the hit path" % sc)
		eq(o.alive().size(), 1, "%s one body left" % sc)
		var bt: Dictionary = fx.beats
		_run(d, 60 * 9)
		check(bt.has("expire"), "%s expires" % sc)
		_until_done(d, fx, 60 * 8)
		check(_ended(fx), "%s orbit ends" % sc)
		_free_director(d)


func test_orbit_bodies_by_copies_and_size() -> void:
	var d := _director()
	var fx := _play(d, "fire", "orbit", 800, {"size": 2})
	fx.set_meta("nf_copies", 2)
	_run(d, 70)
	var o: OrbitFx = fx.nf
	eq(o.bodies.size(), 5, "two copies: five bodies (DESIGN orbit.bodies)")
	eq(o.R, 1.6, "a great orbit's radius")
	_free_director(d)


func test_no_leaks() -> void:
	var d := _director()
	for k in 30:
		var fm: String = ["mark", "tether", "orbit"][k % 3]
		var fx := _play(d, SCHOOLS[k % 6], fm, 900 + k)
		_run(d, 40)
		if fm == "mark" and fx.nf != null:
			(fx.nf as MarkFx).detonate("fire", Vector3.FORWARD, 5.0)
		if fm == "tether" and fx.nf != null:
			(fx.nf as TetherFx).snap()
	_run(d, 60 * 20)
	eq(d.live(), 0, "every new-form effect ended")
	eq(d.lights.active(), 0, "no light left")
	_free_director(d)
