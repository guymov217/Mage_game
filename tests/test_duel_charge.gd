extends "res://tests/duel_a_kit.gd"
## Draw-then-aim, the charge (docs/DESIGN.md "צייר, ואז כוון"; docs/tech/duel_core.md 4.2, package A): every stroke DRAWN
## by a player's hand model through the virtual controller. A fired form charges at the release and leaves at the click or
## by itself at casting.charge_max_s on the physics clock, toward the crosshair's point then; an instant form leaves at
## the release; the mana is paid at the release and never refills while charged; the walk is x0.7; the manual fire is
## refused under the Ward while the auto-fire leaves anyway and never strikes its caster; a tap is an Echo only with
## nothing charged; a dash keeps the charge; losing the wand hand fizzles it; the standing power is the release's and the
## running momentum the fire's; a form outside the duel's crumbles; draw-then-aim off is the phase-2 behaviour; the same
## strokes give the same events.


func _events(c: Courtyard) -> Dictionary:
	var rec := {"cast": [], "charged": [], "ended": [], "refused": []}
	c.casting.cast.connect(func(ev: CastEvent) -> void: rec.cast.append(ev))
	c.casting.charged.connect(func(ev: CastEvent) -> void: rec.charged.append(ev))
	c.casting.charge_ended.connect(func(ev: CastEvent, how: String) -> void: rec.ended.append([ev, how]))
	c.casting.refused.connect(func(ev: CastEvent) -> void: rec.refused.append(ev))
	return rec


func test_fired_forms_charge_and_instant_forms_leave_at_the_release() -> void:
	var c := court()
	await frames(60)
	var cs := c.casting
	var ci := c.caster
	var rec := _events(c)
	var T := Tuning.f("casting.charge_max_s")
	for form: String in ["bolt", "beam", "wall", "rune"]:
		var n_cast: int = rec.cast.size()
		await charge_bolt(c, form)
		var ok: bool = t.check(cs.charge != null and rec.charged.size() > 0 and rec.cast.size() == n_cast, "%s: charged at the release, nothing left the wand" % form)
		if not ok:
			continue
		var ev: CastEvent = rec.charged[rec.charged.size() - 1]
		t.check(cs.charge.form == form and ev.spec.form == form, "%s: the charge is the drawn form (%s)" % [form, ev.spec.form])
		t.check(ev.charged_at >= 0.0 and ev.fired_at < 0.0, "%s: charged_at set, not fired" % form)
		t.check(ev.mana_after < ev.mana_before and is_equal_approx(cs.pool.mana, ev.mana_after), "%s: the mana is paid at the release (%.1f -> %.1f)" % [form, ev.mana_before, ev.mana_after])
		t.check(cs.pool.charged, "%s: the pool knows a spell waits" % form)
		t.eq(float(ci.walk_mods.get("charged", 1.0)), Tuning.f("casting.walk_speed_while_charged"), "%s: walk x0.7 while charged" % form)
		ci.keys.w = true
		await frames(2)
		var charged_walk: float = c.wizards[0].move_world.length()
		ci.keys.w = false
		near(charged_walk, Tuning.f("casting.walk_speed_while_charged"), 0.02, "%s: he walks at 70%% (%.2f)" % [form, charged_walk])
		# no refill while charged, past mana.regen_delay_s (the fuse is longer)
		var m0 := cs.pool.mana
		await frames(int((Tuning.f("mana.regen_delay_s") + 0.25) * 120.0))
		t.check(cs.charge != null, "%s: still charged before casting.charge_max_s" % form)
		near(cs.pool.mana, m0, 1e-4, "%s: no mana refill while charged" % form)
		# the click fires it
		var mana_fire := cs.pool.mana
		ci.press(R)
		await frames(1)
		t.check(rec.cast.size() == n_cast + 1 and rec.cast[rec.cast.size() - 1] == ev, "%s: the click sends it out (the same event)" % form)
		t.check(not ev.auto_fired and ev.fired_at > ev.charged_at and ev.fired_at - ev.charged_at < T, "%s: fired by hand at %.2f s" % [form, ev.fired_at - ev.charged_at])
		t.check(cs.pool.mana >= mana_fire - 1e-4, "%s: nothing is paid at the fire (%.3f -> %.3f; the refill resumes)" % [form, mana_fire, cs.pool.mana])
		t.check(cs.charge == null and not cs.pool.charged and not ci.walk_mods.has("charged"), "%s: the charge is gone, the walk back" % form)
		ci.unpress(R)
		await frames(40)
	# an instant form leaves at the release
	var n: int = rec.cast.size()
	await charge_bolt(c, "burst")
	t.check(rec.cast.size() == n + 1 and cs.charge == null, "a Burst leaves at the release, never charged")
	if rec.cast.size() == n + 1:
		var bev: CastEvent = rec.cast[n]
		t.check(bev.charged_at < 0.0 and is_equal_approx(bev.fired_at, bev.time), "the Burst's event: never charged, out at its release")
	done(c)


func near(a: float, b: float, tol: float, what: String) -> void:
	t.check(absf(a - b) <= tol, "%s (got %.4f, want %.4f +- %.4f)" % [what, a, b, tol])


func test_auto_fire_at_charge_max_on_the_physics_clock_to_the_crosshair_then() -> void:
	var c := court()
	await frames(60)
	var cs := c.casting
	var rec := _events(c)
	var at_fire := {}
	cs.cast.connect(func(_ev: CastEvent) -> void:
		at_fire["point"] = c.magister.aim_hit().point
		at_fire["clock"] = cs.clock)
	await charge_bolt(c)
	t.check(cs.charge != null, "charged")
	# free aim: the camera turns while it waits
	c.caster.look(turn_px(35.0) + Vector2(0.0, 60.0))
	var waited := 0
	while rec.cast.is_empty() and waited < 300:
		await frames(1)
		waited += 1
	if not t.check(rec.cast.size() == 1, "it left by itself"):
		done(c)
		return
	var ev: CastEvent = rec.cast[0]
	var T := Tuning.f("casting.charge_max_s")
	var dt := 1.0 / 120.0
	t.check(ev.auto_fired, "auto_fired")
	t.check(ev.fired_at - ev.charged_at >= T - 1e-6 and ev.fired_at - ev.charged_at <= T + dt + 1e-6, "at casting.charge_max_s on the physics clock (%.4f s)" % (ev.fired_at - ev.charged_at))
	t.check(ev.lock_point.distance_to(at_fire.point) < 0.05, "toward the crosshair's point at the fire (%s vs %s)" % [ev.lock_point, at_fire.point])
	t.check(ev.lock_point.distance_to(ev.press_point) > 0.5, "not the point the stroke was locked on (%.2f m apart)" % ev.lock_point.distance_to(ev.press_point))
	t.check(ev.tip.distance_to(c.wizards[0].tip()) < 0.3 and absf(ev.aim_dir.length() - 1.0) < 1e-4, "from the tip then, along a unit aim")
	t.eq(String(rec.ended[0][1]), "auto", "charge_ended: auto")
	done(c)


func test_the_ward_refuses_the_click_but_not_the_auto_fire_and_it_never_strikes_its_caster() -> void:
	var c := court()
	await frames(60)
	var cs := c.casting
	var w: Wizard = c.wizards[0]
	var rec := _events(c)
	var lost := [0]
	w.f.voxels_lost.connect(func(_f: Fighter, _pi: int, idx: Array, _v: Array) -> void: lost[0] += idx.size())
	# an executor when this branch has the duel's (vfx/spell-look's DuelSpells): the spell is really played
	var ds_script := class_script("DuelSpells")
	if ds_script != null:
		ds_script.call("attach", c)
	var ward := DuelWard.attach(w, c.caster, cs.pool)
	# the click fires earlier than the fuse
	await charge_bolt(c)
	await frames(36)
	await tap(c)
	t.check(rec.cast.size() == 1 and not (rec.cast[0] as CastEvent).auto_fired, "the click fired it")
	if rec.cast.size() == 1:
		var e0: CastEvent = rec.cast[0]
		t.check(absf(e0.fired_at - e0.charged_at - 37.0 / 120.0) <= 2.0 / 120.0, "earlier than the fuse (%.3f s)" % (e0.fired_at - e0.charged_at))
	await frames(40)
	# under the Ward: the click is refused, the auto-fire leaves anyway (Guy, 20 Dec), its mana never lost
	await charge_bolt(c)
	ward.up = true
	t.check(not cs.fire(), "fire() is refused while the Ward is up")
	await tap(c)
	t.check(rec.cast.size() == 1 and cs.charge != null, "the click under the Ward fires nothing")
	var waited := 0
	while rec.cast.size() < 2 and waited < 300:
		await frames(1)
		waited += 1
	t.check(rec.cast.size() == 2 and (rec.cast[1] as CastEvent).auto_fired and ward.up, "the auto-fire leaves with the Ward held")
	ward.up = false
	await frames(60)
	# fired 90 and 180 degrees off his facing (the camera turned, the click at once, before his body follows)
	var lost0: int = lost[0]
	for deg: float in [90.0, 180.0]:
		await charge_bolt(c)
		var face := w.face_yaw
		c.caster.look(turn_px(deg))
		await tap(c)
		var ev: CastEvent = rec.cast[rec.cast.size() - 1]
		var off := rad_to_deg(absf(angle_difference(face, atan2(ev.aim_dir.x, ev.aim_dir.z))))
		t.check(off > deg - 30.0, "fired %.0f deg off his facing (aim %.0f deg off)" % [deg, off])
		t.check(ev.caster == w and ev.slot == w.slot, "the event names its caster (the executor never strikes him)")
		await frames(90)
	if ds_script != null:
		t.eq(lost[0] - lost0, 0, "fired 90 and 180 deg off his facing, his own spells took no voxel of his")
		t.check(is_equal_approx(ward.hp, Tuning.f("defense.ward_durability")), "nor his own Ward's durability")
	else:
		print("   (no DuelSpells on this branch: the self-hit is checked by the executor after the vfx/spell-look merge)")
	done(c)


func test_a_tap_is_an_echo_only_with_nothing_charged() -> void:
	var c := court()
	await frames(60)
	var cs := c.casting
	var rec := _events(c)
	await charge_bolt(c)
	await tap(c)
	t.check(rec.cast.size() == 1 and not (rec.cast[0] as CastEvent).result.echo, "charged: a tap fires the charge, never an Echo")
	t.check(not cs.echo_pending(), "no Echo waits")
	await frames(int(Tuning.f("casting.fire_grace_s") * 120.0) + 10)
	var mana0 := cs.pool.mana
	await tap(c)
	t.check(cs.echo_pending() or (cs.events.size() > 0 and cs.events[cs.events.size() - 1].result.echo), "nothing charged: a tap is an Echo")
	t.check(cs.pool.mana < mana0, "the Echo is paid")
	await frames(int(Tuning.f("casting.echo_preview_s") * 120.0) + 5)
	t.check(rec.cast.size() == 2 and (rec.cast[1] as CastEvent).result.echo and cs.charge == null, "the Echo goes out after its preview, uncharged")
	done(c)


func test_a_dash_keeps_the_charge_and_losing_the_wand_hand_fizzles_it() -> void:
	var c := court()
	await frames(60)
	var cs := c.casting
	var w: Wizard = c.wizards[0]
	var rec := _events(c)
	var dashed := []
	c.caster.dodge_pressed.connect(func(d: Vector3) -> void: dashed.append(d))
	await charge_bolt(c)
	var ch := cs.charge
	await frames(20)
	c.caster.dodge()
	await frames(2)
	t.check(dashed.size() == 1 and cs.charge == ch, "a dash keeps the charge")
	var waited := 0
	while rec.cast.is_empty() and waited < 300:
		await frames(1)
		waited += 1
	t.check(rec.cast.size() == 1 and (rec.cast[0] as CastEvent).auto_fired, "and its time ran on: it left by itself")
	if rec.cast.size() == 1:
		var e: CastEvent = rec.cast[0]
		t.check(absf(e.fired_at - e.charged_at - Tuning.f("casting.charge_max_s")) <= 1.0 / 120.0 + 1e-6, "at the fuse's end")
	await frames(40)
	# the wand hand cut off: the charge fizzles, its mana stays paid
	await charge_bolt(c)
	var mana := cs.pool.mana
	var n: int = rec.cast.size()
	var f := w.f
	var fo: VoxelPart = f.arm.R.fore
	var kb := 0
	while not fo.fractured and kb < 8:
		fo.hp = 1000.0
		var g0 := fo.global_transform
		var bz := g0.basis.orthonormalized() * Vector3(0, 0, 1)
		f.apply_hit(fo, {"impulse": 28.0, "type": "blunt", "hardness": 0.9, "heavy": 1.0, "point": g0 * Vector3(0, 0, fo.half_ext.z), "dir": -bz})
		kb += 1
		await frames(4)
	var j := 0
	while not fo.severed and j < 16:
		fo.hp = 1000.0
		var gt := fo.global_transform
		var bx := gt.basis.orthonormalized()
		f.apply_hit(fo, {"impulse": 60.0, "type": "edge", "hardness": 0.9, "sharpness": 1.0, "point": gt * Vector3(fo.half_ext.x, 0.0, 0.0), "dir": -bx.x, "axis": bx.z, "edge": -bx.x, "weapon": true})
		j += 1
		await frames(4)
	await frames(2)
	t.check(fo.severed, "the wand forearm is off")
	t.check(cs.charge == null and rec.cast.size() == n, "the charge fizzled: nothing left the wand")
	t.check(rec.ended.size() > 0 and String(rec.ended[rec.ended.size() - 1][1]) == "fizzled", "charge_ended: fizzled")
	t.check(cs.pool.mana <= mana + 1e-4, "its mana is not given back")
	done(c)


func test_the_standing_power_is_the_releases_and_the_running_momentum_the_fires() -> void:
	var c := court()
	await frames(90)
	var cs := c.casting
	var ci := c.caster
	var w: Wizard = c.wizards[0]
	var rec := _events(c)
	# released standing, fired running
	await charge_bolt(c)
	t.check(cs.charge != null and cs.charge.ev.stance == CastContext.STANDING, "released standing")
	ci.keys.w = true
	var k := 0
	while CastBody.stance(w, cs.velocity_avg) != CastContext.RUNNING and k < 150:
		await frames(1)
		k += 1
	await tap(c)
	ci.keys.w = false
	if t.check(rec.cast.size() == 1, "fired"):
		var ev: CastEvent = rec.cast[0]
		var ex := Grammar.extras(ev.spec)
		t.eq(ev.fire_stance, CastContext.RUNNING, "fired running")
		near(float(ex.power_channels), Tuning.f("casting.standing_power"), 1e-4, "the power keeps the standing +15% paid at the release")
		t.check(ex.has("carry") and ev.velocity.length() > 0.0, "the missile carries his running momentum, taken at the fire (carry %.3f)" % float(ex.get("carry", 0.0)))
	await frames(150)
	# released running, fired standing
	ci.keys.w = true
	k = 0
	while CastBody.stance(w, cs.velocity_avg) != CastContext.RUNNING and k < 150:
		await frames(1)
		k += 1
	await charge_bolt(c)
	ci.keys.w = false
	k = 0
	while CastBody.stance(w, cs.velocity_avg) != CastContext.STANDING and k < 150 and cs.charge != null:
		await frames(1)
		k += 1
	var was_running := cs.charge != null and cs.charge.ev.stance == CastContext.RUNNING
	await tap(c)
	if t.check(rec.cast.size() == 2 and was_running, "released running, fired"):
		var ev2: CastEvent = rec.cast[1]
		var ex2 := Grammar.extras(ev2.spec)
		near(float(ex2.power_channels), 1.0, 1e-4, "released running: no standing power")
		if ev2.fire_stance == CastContext.STANDING:
			t.check(not ex2.has("carry") and ev2.velocity == Vector3.ZERO, "fired standing: nothing carried")
		else:
			print("   (he had not stopped by the fuse's end: the standing fire is checked in tests/casting/test_charge_rules.gd)")
	done(c)


func test_a_form_outside_the_duel_crumbles_and_plays_with_none_set() -> void:
	var c := court()
	await frames(60)
	var cs := c.casting
	var rec := _events(c)
	cs.forms_allowed = Tuning.arr("duel.forms")
	cs.pool.mana = Tuning.f("mana.max")
	var st := stroke("M", "raise", 0.25, 0.4, 4242)
	await draw(c, st)
	t.check(rec.refused.size() == 1 and rec.cast.is_empty() and cs.charge == null, "a Raise in the duel: refused, no spell, no charge")
	if rec.refused.size() == 1:
		var ev: CastEvent = rec.refused[0]
		t.eq(ev.spec.quality, RecognitionResult.Quality.CRUMBLE, "it reads as a crumble")
		t.check(ev.mana_after < ev.mana_before, "its crumble price is paid (%.1f -> %.1f)" % [ev.mana_before, ev.mana_after])
		t.eq(String(Grammar.extras(ev.spec).get("intended_form", "")), "raise", "the form drawn was a Raise")
	await frames(40)
	cs.forms_allowed = []
	cs.pool.mana = Tuning.f("mana.max")
	await draw(c, st)
	t.check(rec.refused.size() == 1 and cs.charge != null and cs.charge.form == "raise", "with no ruleset the Raise charges (a fired form)")
	await tap(c)
	t.check(rec.cast.size() == 1 and (rec.cast[0] as CastEvent).spec.form == "raise", "and leaves at the click")
	done(c)


func _sequence(c: Courtyard) -> Array:
	var out: Array = []
	c.casting.cast.connect(func(ev: CastEvent) -> void: out.append(ev.to_dict()))
	await charge_bolt(c)
	await frames(30)
	await tap(c)
	await frames(60)
	await charge_bolt(c, "wall")
	var waited := 0
	while c.casting.charge != null and waited < 300:
		await frames(1)
		waited += 1
	await frames(40)
	await charge_bolt(c, "burst")
	await frames(10)
	return out


func test_off_is_the_phase2_behaviour_and_the_same_strokes_give_the_same_events() -> void:
	var c := court(false)
	await frames(60)
	var rec := _events(c)
	await charge_bolt(c)
	t.check(rec.cast.size() == 1 and rec.charged.is_empty() and c.casting.charge == null, "draw-then-aim off: the Bolt leaves at the release (the trials)")
	if rec.cast.size() == 1:
		var ev: CastEvent = rec.cast[0]
		t.check(ev.charged_at < 0.0 and ev.lock_point.is_equal_approx(ev.press_point), "never charged, out to the locked point")
	done(c)
	await frames(2)
	var runs: Array = []
	for k in 2:
		seed(77)
		var cc := court()
		await frames(60)
		runs.append(await _sequence(cc))
		done(cc)
		await frames(2)
	t.check((runs[0] as Array).size() == 3, "three casts (%d)" % (runs[0] as Array).size())
	# (the points are compared to a centimetre: two courts in one process differ by the standing body's millimetre sway)
	var pts: Array = [[], []]
	for k in 2:
		for d: Dictionary in runs[k]:
			for key: String in ["lock", "aim"]:
				pts[k].append(Vector3(d[key][0], d[key][1], d[key][2]))
				d.erase(key)
	t.check(str(runs[0]) == str(runs[1]), "the same strokes give the same events (spells, mana, fire times and stances)")
	if str(runs[0]) != str(runs[1]):
		print("   run 1: ", runs[0])
		print("   run 2: ", runs[1])
	var worst := 0.0
	for i in mini(pts[0].size(), pts[1].size()):
		worst = maxf(worst, (pts[0][i] as Vector3).distance_to(pts[1][i]))
	t.check(pts[0].size() == pts[1].size() and worst <= 0.02, "and the same points (worst %.4f m)" % worst)


## (pure, but ChargedSpell holds a CastEvent, which names the Wizard: the headless pure runner has no autoloads)
func test_the_charged_spells_fuse_and_what_the_foe_sees() -> void:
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
	t.eq(seen.keys().size(), 2, "the foe sees two things")
	t.eq(String(seen.school), "fire", "the orb's school")
	t.eq(int(seen.hand), Stroke.Hand.RIGHT, "and the hand it waits in")
	t.check(not seen.has("ev") and not seen.has("form"), "never the event or the form")
