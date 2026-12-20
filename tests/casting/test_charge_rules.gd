extends OrdanTest
## Draw-then-aim's pure rules (docs/DESIGN.md "צייר, ואז כוון"; docs/tech/duel_core.md 4.2, package A): which forms charge
## and which leave at the release, the duel's forms, what the fire re-takes of a charged spell (the running momentum and
## the airborne launch AT THE FIRE, the power as the release paid it), the charged spell's fuse and what the foe may see
## of it, the reticle per form and the fuse ring's ticks. Strokes are DRAWN (StrokeSynth) and read by the Recognizer.

const ENDINGS := "res://data/endings.json"


func _endings() -> Array:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(ENDINGS))
	var out: Array = []
	for e: Dictionary in (d as Dictionary).get("endings", []):
		out.append(String(e.id))
	return out


func _bolt(seed_v: int, stance: String, vel := Vector3.ZERO, aim := Vector3(0, 0, 1)) -> SpellSpec:
	var st := StrokeSynth.new(seed_v).draw({"symbol": "M", "ending": "bolt", "noise": 0.3, "size": 0.25, "hz": 120})
	var r := Recognizer.new().recognize(st, {"symbols": Caster.mvp_symbols()})
	var ctx := CastContext.new()
	ctx.stance = stance
	ctx.caster_velocity = vel
	ctx.aim_dir = aim
	return Grammar.compose(r, ctx)


func test_fired_and_instant_forms_split_every_ending() -> void:
	var fired: Array = Tuning.arr("casting.fired_forms")
	var instant: Array = Tuning.arr("casting.instant_forms")
	for e: String in _endings():
		if e == "echo":
			continue
		check(fired.has(e) != instant.has(e), "%s is either fired or instant, never both nor neither" % e)
		eq(Caster.is_fired_form(e), fired.has(e), "is_fired_form(%s)" % e)
	for e: String in ["bolt", "beam", "wall", "rune", "raise", "mark", "tether"]:
		check(Caster.is_fired_form(e), "%s charges at the tip (DESIGN: קסם שיורים)" % e)
	for e: String in ["burst", "nova", "imbue", "orbit"]:
		check(not Caster.is_fired_form(e), "%s leaves at the release (DESIGN: קסם שלא יורים)" % e)


func test_duel_forms() -> void:
	var forms: Array = Tuning.arr("duel.forms")
	var all := _endings()
	for f: String in forms:
		check(all.has(f), "duel.forms: %s is an ending" % f)
	for f: String in ["burst", "bolt", "beam", "wall", "rune"]:
		check(forms.has(f), "the DESIGN MVP table's %s has power in a duel" % f)
	for f: String in ["raise", "imbue", "mark", "tether", "orbit"]:
		check(not forms.has(f), "%s has no executor in the duel yet: it crumbles there" % f)


func test_running_momentum_is_taken_at_the_fire() -> void:
	var v := Vector3(0, 0, 4.0)
	var aim := Vector3(0, 0, 1)
	# what the grammar makes for a Bolt released running at v (no draw-then-aim: carried at the release)
	var ref := _bolt(11, CastContext.RUNNING, v, aim)
	# draw-then-aim: released running but composed with no carried velocity (Caster._fill_ctx), carried at the fire
	var sp := _bolt(11, CastContext.RUNNING, Vector3.ZERO, aim)
	var ex := Grammar.extras(sp)
	var speed0 := sp.speed_mps
	near(float(ex.get("carry", 1.0)), 1.0, 1e-6, "released: nothing carried yet")
	Caster.retake_motion(sp, CastContext.RUNNING, v, aim)
	near(sp.speed_mps, ref.speed_mps, 1e-4, "fired running: the speed carries his momentum as the grammar's own")
	near(float(ex.momentum), float(Grammar.extras(ref).momentum), 1e-4, "and the momentum")
	near(sp.mass_kg, ref.mass_kg, 1e-4, "and the mass")
	near(float(ex.carry), float(Grammar.extras(ref).carry), 1e-5, "and the carry factor")
	near(sp.power, ref.power, 1e-6, "the power is the release's")
	# fired standing after running: the carry goes, the uncarried missile is back
	Caster.retake_motion(sp, CastContext.STANDING, Vector3.ZERO, aim)
	near(sp.speed_mps, speed0, 1e-5, "fired standing: no carry (the second fire-time take starts from the uncarried missile)")
	check(not ex.has("carry"), "and no carry recorded")
	# running away from the aim only slows it
	Caster.retake_motion(sp, CastContext.RUNNING, -v, aim)
	check(sp.speed_mps < speed0 and float(ex.momentum) <= float(ex.momentum0) + 1e-6, "running away from the aim slows it (%.2f < %.2f)" % [sp.speed_mps, speed0])


func test_standing_power_is_the_releases() -> void:
	var standing := _bolt(12, CastContext.STANDING)
	var running := _bolt(12, CastContext.RUNNING)
	near(standing.power / running.power, Tuning.f("casting.standing_power"), 1e-4, "standing at the release: +15%")
	var p := standing.power
	Caster.retake_motion(standing, CastContext.RUNNING, Vector3(0, 0, 3.0), Vector3(0, 0, 1))
	near(standing.power, p, 1e-6, "running at the fire keeps the standing power paid at the release")
	check(float(Grammar.extras(standing).momentum) > float(Grammar.extras(standing).momentum0), "and adds his running momentum")


func test_airborne_launch_is_taken_at_the_fire() -> void:
	var sp := _bolt(13, CastContext.STANDING)
	eq(String(Grammar.extras(sp).launch), "forward", "released standing: forward")
	Caster.retake_motion(sp, CastContext.AIRBORNE, Vector3.ZERO, Vector3(0, 0, 1))
	eq(String(Grammar.extras(sp).launch), "diagonal_down", "fired in the air: diagonally down")
	eq(String(Grammar.extras(sp).fire_stance), CastContext.AIRBORNE, "the fire's stance is recorded")
	Caster.retake_motion(sp, CastContext.STANDING, Vector3.ZERO, Vector3(0, 0, 1))
	eq(String(Grammar.extras(sp).launch), "forward", "landed before the fire: forward again")


func test_charged_spell_fuse_and_what_is_seen() -> void:
	var ch := ChargedSpell.new()
	ch.t0 = 2.0
	ch.school = "fire"
	ch.hand = Stroke.Hand.RIGHT
	ch.form = "bolt"
	ch.ev = CastEvent.new()
	var T := Tuning.f("casting.charge_max_s")
	near(ch.left_s(2.0), T, 1e-6, "charged: the full fuse")
	near(ch.frac_left(2.0 + T * 0.5), 0.5, 1e-6, "half way")
	near(ch.left_s(2.0 + T + 1.0), 0.0, 1e-6, "never below zero")
	var seen := ch.seen()
	eq(seen.keys().size(), 2, "the foe sees two things")
	eq(String(seen.school), "fire", "the orb's school")
	eq(int(seen.hand), Stroke.Hand.RIGHT, "and the hand it waits in")
	check(not seen.has("ev") and not seen.has("form"), "never the event or the form")


func test_reticle_per_form_and_fuse_ticks() -> void:
	eq(RuneCrosshair.reticle_of("bolt"), "bolt", "Bolt: dot and ticks")
	eq(RuneCrosshair.reticle_of("mark"), "bolt", "Mark: a shot")
	eq(RuneCrosshair.reticle_of("tether"), "bolt", "Tether: a shot")
	eq(RuneCrosshair.reticle_of("beam"), "beam", "Beam: open ring")
	eq(RuneCrosshair.reticle_of("wall"), "wall", "Wall: bar")
	eq(RuneCrosshair.reticle_of("rune"), "rune", "Rune: circle")
	eq(RuneCrosshair.reticle_of("raise"), "summon", "a summon: chevron")
	eq(RuneCrosshair.reticle_of(""), "", "nothing charged: the crosshair")
	var n := Tuning.i("hud.fuse_ticks")
	eq(RuneCrosshair.fuse_lit(1.0, n).count(true), n, "charged: every tick lit")
	eq(RuneCrosshair.fuse_lit(0.0, n).count(true), 0, "out: none")
	var half := RuneCrosshair.fuse_lit(0.5, n)
	eq(half.count(true), n / 2, "half the fuse: half the ticks")
	check(not bool(half[0]) and bool(half[n - 1]), "they go out clockwise from the top")
	var lit := 99
	for k in 21:
		var c := RuneCrosshair.fuse_lit(1.0 - float(k) / 20.0, n).count(true)
		check(c <= lit, "the fuse never relights as it burns")
		lit = c
	for r: String in ["", "bolt", "beam", "wall", "rune", "summon"]:
		var sh := RuneCrosshair.reticle_shapes(r, Vector2(800, 450), 1.0, Tuning.f("aim.crosshair_px"))
		check((sh.lines as Array).size() + (sh.arcs as Array).size() > 0, "the %s reticle draws something" % r)
	check(RuneCrosshair.reticle_shapes("beam", Vector2.ZERO, 1.0, 22.0).arcs.size() == 2, "the beam's ring is open (two arcs)")
