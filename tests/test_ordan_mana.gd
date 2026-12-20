extends Node
## Build step 7 in the game (docs/DESIGN.md "מאנה, ריכוז וסיכון": "המספרים הפותחים", "עלות קסם", "כשל הטלה", "פציעות
## משנות את ההטלה"; "הטלה מעבר לשרביט": עמידה, ביטול; "ידיים: יד אחת ממשיכה, בלי ידיים מפסידים"). Every stroke is DRAWN
## through the real input path (Input.parse_input_event of the wand hand's button and relative mouse motion into
## CasterInput) from a player's hand model (StrokeSynth: a crooked stroke is its sloppy hand, seeded), read by the
## Recognizer and composed by the Grammar at the release (Caster). Wounds are Wrecksmith's real blows (Fighter.apply_hit).
## The phase gate: "ציור עקום מוציא תערובת, וביטול משאיר עקבה אפורה".

var t

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _court() -> Courtyard:
	var c := Courtyard.open(self, true)
	c.caster.frame_clock = true
	c.casting.show_placeholder = true
	return c

func _done(c: Courtyard) -> void:
	if c.caster != null and c.caster.drawing:
		c.caster.cancel()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	c.queue_free()
	Physique.forced = ""

func _win_k() -> float:
	var vs := get_viewport().get_visible_rect().size
	var ws := Vector2(get_window().size)
	return ws.x / vs.x if vs.x > 0.0 else 1.0

func _button(b: int, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = b
	ev.pressed = down
	ev.position = Vector2(800, 450)
	Input.parse_input_event(ev)
	await _frames(1)

func _key(code: int, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	await _frames(1)

func _motion(rel_vp: Vector2) -> void:
	if rel_vp.length_squared() < 1e-10:
		return
	var ev := InputEventMouseMotion.new()
	ev.relative = rel_vp * _win_k()
	ev.position = Vector2(get_window().size) * 0.5
	Input.parse_input_event(ev)

## A stroke drawn through the real input with `button` (the wand's hand), each sample in the frame its time falls in.
## `upto` < 1: stop drawing at that share of the samples and leave the button down (a cancel follows).
func _play(st: Stroke, button := MOUSE_BUTTON_RIGHT, upto := 1.0) -> void:
	await _button(button, true)
	var end_t := maxf(st.released_at, st.times[st.size() - 1])
	var last_i := int(float(st.size() - 1) * upto)
	var i := 1
	var fr := 0
	while true:
		fr += 1
		var tt := float(fr) / 120.0
		while i <= last_i and i < st.size() and st.times[i] <= tt:
			_motion(st.points[i] - st.points[i - 1])
			i += 1
		await _frames(1)
		if upto < 1.0 and i > last_i:
			return
		if tt >= end_t and i >= st.size():
			break
	await _button(button, false)

## A player's stroke for `symbol` ending in `ending`, from the hand model seeded `seed_v` (noise 0.4 a clean hand, 2.8 a
## crooked one), sized as a share of this screen's height (headless: 1600 x 1600).
func stroke(symbol: String, ending: String, size: float, noise: float, seed_v: int, extra := {}) -> Stroke:
	var syn := StrokeSynth.new(seed_v)
	var spec := {"symbol": symbol, "ending": ending, "noise": noise, "size": size, "events": true, "hz": 120,
		"screen": get_viewport().get_visible_rect().size}
	spec.merge(extra, true)
	return syn.draw(spec)

func clean(symbol: String, ending := "bolt") -> Stroke:
	return stroke(symbol, ending, 0.25, 0.4, hash(symbol + ending) & 0xffff)

## Seeds CHOSEN to show each band once on screen and in this suite (a crooked M that reads between fire's M and ice's
## triangle; one worse, below 0.45; one past reading, below 0.3). That crooked strokes from seeds nobody chose do mix is
## tests/casting/test_failure_bands.gd and test_verify_phase2.test_v_crooked_unpicked_seeds.
const CROOKED := ["M", 5048, 2.8]
const BACKFIRE := ["M", 5040, 3.5]
const CRUMBLE_SEEDS := [5021, 5005, 5073, 5074, 5050, 6003, 6033, 6037, 6044]   # (6xxx: seed 5xxx at noise 4.0)

func _flashes(c: Courtyard) -> Array:
	var out := []
	for n in c.wizards[0].get_parent().get_children():
		if n is CastFlash and not n.is_queued_for_deletion():
			out.append(n)
	return out

func _cast(c: Courtyard, st: Stroke, button := MOUSE_BUTTON_RIGHT) -> CastEvent:
	var n := c.casting.events.size()
	await _play(st, button)
	await _frames(2)
	if c.casting.events.size() == n + 1:
		return c.casting.last_event
	return null

func _near(a: float, b: float, eps := 0.01) -> bool:
	return absf(a - b) <= eps

func _col_near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.03


func test_a_cast_spends_its_cost_and_mana_and_focus_refill() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	var p := cs.pool
	t.check(_near(p.mana, Tuning.f("mana.max")) and _near(p.focus, Tuning.f("focus.max")), "he starts full: mana %.1f, focus %.1f" % [p.mana, p.focus])
	var st := clean("M")
	var f0 := p.focus
	var ev := await _cast(c, st)
	t.check(ev != null and ev.spec.subject == "fire" and ev.spec.quality == RecognitionResult.Quality.CLEAN, "a clean M flicked: a clean fire cast")
	if ev == null:
		_done(c)
		return
	var cost := ev.spec.mana_cost
	t.check(cost > 5.0 and _near(ev.mana_before - ev.mana_after, cost, 1e-4), "the mana spent is the SpellSpec's cost (%.3f spent, cost %.3f)" % [ev.mana_before - ev.mana_after, cost])
	var parts: Dictionary = Grammar.extras(ev.spec)["cost_parts"]
	var prod := 1.0
	for k: String in parts:
		prod *= float(parts[k])
	t.check(_near(prod, cost, 1e-4) and _near(float(parts["base"]), 12.0, 1e-6), "the cost is the doc's product (base 12 x size x charge x copies ...): %.3f" % prod)
	var drawn := ev.result.duration_s
	t.check(ev.focus_before < f0 - 0.5 * drawn * Tuning.f("focus.drain_drawing_per_s"), "drawing drained focus (%.1f -> %.1f in %.2f s)" % [f0, ev.focus_before, drawn])
	# no mana back for mana.regen_delay_s after the cast, then mana.regen_per_s
	var m_after := p.mana
	var t_cast := p.last_cast_time
	while p.time < t_cast + Tuning.f("mana.regen_delay_s") - 0.05:
		await get_tree().physics_frame
	t.check(_near(p.mana, m_after, 1e-4), "no refill in the first second after a cast (%.3f -> %.3f)" % [m_after, p.mana])
	while p.time < t_cast + Tuning.f("mana.regen_delay_s") + 1.5:
		await get_tree().physics_frame
	var want := minf(Tuning.f("mana.max"), m_after + Tuning.f("mana.regen_per_s") * (p.time - t_cast - Tuning.f("mana.regen_delay_s")))
	t.check(_near(p.mana, want, 0.05) and p.mana > m_after + 10.0, "then 8 a second (%.2f, expected %.2f)" % [p.mana, want])
	t.check(_near(p.focus, Tuning.f("focus.max"), 0.01), "focus refilled while he does not draw (%.1f)" % p.focus)
	_done(c)


func test_short_of_mana_the_spell_goes_out_in_debt_and_bleeds_and_at_zero_a_spark() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	var p := cs.pool
	var fore: VoxelPart = c.wizards[0].f.arm.R.fore
	p.mana = 4.0
	var b0 := fore.bleed
	var ev := await _cast(c, clean("M"))
	t.check(ev != null and ev.spec.subject == "fire", "short of mana, the fire spell still goes out (\"הטלה בחוב\")")
	if ev == null:
		_done(c)
		return
	var debt := ev.spec.mana_cost - ev.mana_before
	t.check(debt > 5.0 and _near(ev.blood_debt, debt, 1e-4) and _near(ev.spec.blood_debt, debt, 1e-4), "the shortfall is the blood debt (%.2f)" % ev.blood_debt)
	t.check(_near(p.mana, 0.0, 1e-4) or p.mana < 0.2, "all the mana went into it (%.3f left)" % p.mana)
	t.check(_near(fore.bleed - b0, debt * Tuning.f("blood.debt_bleed_per_mana"), 0.05) and fore.bleed > b0 + 0.1, "a bleeding wound opened on the casting forearm (bleed %.2f -> %.2f)" % [b0, fore.bleed])
	t.check(CastBody.bleeding(c.wizards[0]) and p.bleeding, "he is bleeding: focus refills slower")
	# at zero mana: a small Burst is the spark, paid in focus ("רצפה של ניצוץ")
	await _frames(30)
	p.mana = 0.0
	var focus0 := p.focus
	var spark := await _cast(c, stroke("M", "burst", 0.1, 0.4, 77))
	t.check(spark != null and spark.spec.form == "burst" and spark.spec.size_class == RecognitionResult.Size.SMALL, "a small M released on the glyph: a small burst")
	if spark != null:
		var ex := Grammar.extras(spark.spec)
		t.check(bool(ex.get("spark", false)) and spark.spec.mana_cost == 0.0 and spark.blood_debt == 0.0, "at zero mana it is the spark: no mana, no debt")
		t.check(spark.focus_after < spark.focus_before - 0.5 * Tuning.f("focus.spark_cost"), "it is paid in focus (%.1f -> %.1f)" % [spark.focus_before, spark.focus_after])
		t.check(focus0 > spark.focus_after, "focus went down")
	_done(c)


func test_a_crooked_stroke_mixes_and_a_clean_one_does_not() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	# clean strokes of every MVP school: never a failure
	var schools := [["fire", "M"], ["water", "wave"], ["earth", "square"], ["air", "spiral"], ["ice", "triangle"], ["telekinesis", "C"]]
	for sc: Array in schools:
		cs.pool.mana = Tuning.f("mana.max")
		var ev := await _cast(c, clean(String(sc[1])))
		t.check(ev != null and ev.spec.subject == String(sc[0]) and ev.spec.quality == RecognitionResult.Quality.CLEAN and not bool(Grammar.extras(ev.spec).get("discovery", false)), "a clean %s: a clean %s cast (%s)" % [sc[1], sc[0], ("q%d %.2f" % [ev.spec.quality, ev.result.accuracy]) if ev != null else "none"])
		await _frames(40)
	# the crooked M: between fire and ice
	cs.pool.mana = Tuning.f("mana.max")
	var crooked := stroke(String(CROOKED[0]), "bolt", 0.25, float(CROOKED[2]), int(CROOKED[1]))
	var ev2 := await _cast(c, crooked)
	t.check(ev2 != null, "the crooked M casts something (\"ציור עקום אף פעם לא מוציא כלום\")")
	if ev2 != null:
		var g := ev2.result.subject()
		t.check(ev2.result.quality == RecognitionResult.Quality.MIXTURE and g.confidence < Tuning.f("quality.clean_min") and g.confidence >= Tuning.f("quality.mixture_min"), "read with low confidence (%.2f, runner-up %s %.2f): a MIXTURE" % [g.confidence, g.runner_up, g.runner_up_confidence])
		t.check(ev2.spec.subject == "fire" and ev2.spec.payload == "ice" and bool(Grammar.extras(ev2.spec).get("discovery", false)), "the two closest symbols combine: fire with ice, a discovery (%s + %s, '%s')" % [ev2.spec.subject, ev2.spec.payload, ev2.spec.name])
		var fl := _flashes(c)
		var two := fl.filter(func(f: CastFlash) -> bool: return f.two())
		t.check(two.size() == 1 and _col_near((two[0] as CastFlash).color, Caster.school_color("fire")) and _col_near((two[0] as CastFlash).second, Caster.school_color("ice")), "the flash shows both schools: fire's orange and ice's blue")
		var tr: WandTrace = c.caster.last_trace
		t.check(is_instance_valid(tr) and tr.part_ends[0].a > 0.0 and _col_near(tr.line_color(0), Caster.school_color("fire")) and _col_near(tr.line_color(tr.pts.size() - 1), Caster.school_color("ice")), "and the trace runs from orange into blue")
	await _frames(60)
	# a worse one crumbles: half the effect, the whole cost
	cs.pool.mana = Tuning.f("mana.max")
	# (the first of a few very crooked M's that reads below 0.45 through the input: the hand model's seeds give a
	# reading the recognizer alone predicts only roughly, the pen's samples arriving frame by frame)
	var ev3: CastEvent = null
	for sd: int in CRUMBLE_SEEDS:
		cs.pool.mana = Tuning.f("mana.max")
		ev3 = await _cast(c, stroke("M", "bolt", 0.25, 3.5 if sd < 6000 else 4.0, sd % 6000 + 5000 if sd >= 6000 else sd))
		await _frames(20)
		if ev3 != null and ev3.spec.quality == RecognitionResult.Quality.CRUMBLE:
			break
	t.check(ev3 != null and ev3.spec.quality == RecognitionResult.Quality.CRUMBLE and ev3.result.accuracy < Tuning.f("quality.clean_min"), "a worse M (below 0.45) crumbles (%s)" % (("q%d %.2f" % [ev3.spec.quality, ev3.result.accuracy]) if ev3 != null else "none"))
	if ev3 != null:
		t.check(_near(ev3.mana_before - ev3.mana_after, ev3.spec.mana_cost, 1e-4) and ev3.spec.mana_cost > 5.0, "at the full cost (%.2f)" % ev3.spec.mana_cost)
	await _frames(60)
	# the worst backfires on the wand: it loses a voxel off its tip
	cs.pool.mana = Tuning.f("mana.max")
	var wand: Weapon = c.wizards[0].held_wand()
	var n0 := wand.alive_count()
	var ev4 := await _cast(c, stroke(String(BACKFIRE[0]), "bolt", 0.25, float(BACKFIRE[2]), int(BACKFIRE[1])))
	t.check(ev4 != null and ev4.spec.quality == RecognitionResult.Quality.BACKFIRE and ev4.spec.backfire and ev4.spec.form == "burst" and ev4.result.accuracy < Tuning.f("quality.crumble_min"), "scrawled past reading: a backfire, a burst at the wand's tip (%s)" % (("q%d %.2f %s" % [ev4.spec.quality, ev4.result.accuracy, ev4.spec.form]) if ev4 != null else "none"))
	if ev4 != null:
		t.check(ev4.wand_voxels_lost == Tuning.i("wand.backfire_voxels") and wand.alive_count() == n0 - Tuning.i("wand.backfire_voxels") and c.wizards[0].held_wand() == wand, "the wand loses its tip's voxel and stays in his hand (%d -> %d)" % [n0, wand.alive_count()])
		var smoke := _flashes(c).filter(func(f: CastFlash) -> bool: return f.smoke != null)
		t.check(smoke.size() == 1 and (smoke[0] as CastFlash).sparks.direction.dot(-ev4.aim_dir) > 0.9, "its flash blows back at him, with smoke")
	_done(c)


func test_a_cancel_leaves_a_grey_trace_that_fades_and_costs_per_the_doc() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	var p := cs.pool
	var grey := Color.hex((Tuning.i("trace.cancel_hex") << 8) | 0xff)
	for way: String in ["button", "esc"]:
		p.mana = Tuning.f("mana.max")
		p.focus = Tuning.f("focus.max")
		await _frames(30)
		var n := cs.events.size()
		var st := clean("wave", "wall")
		await _play(st, MOUSE_BUTTON_RIGHT, 0.7)
		var tr: WandTrace = c.caster.trace
		var m0 := p.mana
		var f0 := p.focus
		if way == "button":
			await _button(MOUSE_BUTTON_MIDDLE, true)
			await _button(MOUSE_BUTTON_MIDDLE, false)
		else:
			await _key(KEY_ESCAPE, true)
			await _key(KEY_ESCAPE, false)
		await _button(MOUSE_BUTTON_RIGHT, false)
		await _frames(2)
		t.check(cs.events.size() == n and not c.caster.drawing and c.caster.cancel_reason == way, "%s: the stroke is dropped, no spell" % way)
		t.check(is_instance_valid(tr) and tr.released and _col_near(tr.part_color(0), grey) and _col_near(tr.line_color(tr.pts.size() - 1), grey) and is_equal_approx(tr.dim, Tuning.f("trace.cancel_energy")) and tr.dim < 1.0, "%s: the trace turns grey and dull (\"העקבה הופכת אפורה\")" % way)
		t.check(is_instance_valid(tr) and tr.get_parent() == c.wizards[0].get_parent() and tr.core.layers == 1, "%s: in the world, where the foe sees the feint" % way)
		var info := cs.last_cancel
		var est: SpellSpec = info.get("estimate")
		t.check(est != null and est.subject == "water", "%s: what it would have cast is read from the stroke drawn so far (%s)" % [way, est.name if est != null else "-"])
		var want := est.mana_cost * (1.0 - Tuning.f("casting.cancel_mana_refund")) if est != null else 0.0
		t.check(est != null and est.mana_cost > 5.0 and _near(float(info.get("mana_lost", -1.0)), want, 0.05) and _near(m0 - p.mana, want, 0.05), "%s: 30%% of the mana comes back (%.2f lost of %.2f)" % [way, m0 - p.mana, est.mana_cost if est != null else 0.0])
		t.check(_near(float(info.get("focus_cost", -1.0)), Tuning.f("casting.cancel_focus_cost"), 0.01) and f0 - p.focus > Tuning.f("casting.cancel_focus_cost") - 1.5, "%s: and it costs focus (\"כל ביטול עולה ריכוז\": %.1f)" % [way, f0 - p.focus])
		var fade := 0.0
		var seen_fading := false
		while is_instance_valid(tr) and fade < Tuning.f("trace.fade_s") + 0.5:
			if tr.fade < 0.9 and tr.fade > 0.1:
				seen_fading = true
			await get_tree().process_frame
			fade += 1.0 / 120.0
		t.check(seen_fading and not is_instance_valid(tr), "%s: it fades and is gone after trace.fade_s (%.2f s)" % [way, fade])
	_done(c)


func test_a_hit_drains_focus_low_focus_shakes_the_line_a_head_blow_reads_stricter() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	var p := cs.pool
	var f: Fighter = (c.wizards[0] as Wizard).f
	var f0 := p.focus
	var gt := f.torso.global_transform
	var bz := gt.basis.orthonormalized() * Vector3(0, 0, 1)
	var res := f.apply_hit(f.torso, {"impulse": 30.0, "type": "blunt", "hardness": 0.9, "heavy": 1.0, "point": gt * Vector3(0, 0, f.torso.half_ext.z), "dir": -bz})
	await _frames(1)
	var rng := Tuning.arr("focus.hit_severity")
	var sev := clampf(float(res.get("dmg", 0.0)) / Tuning.f("focus.hit_ref_dmg"), float(rng[0]), float(rng[1]))
	print("   a blow of J 30 on the trunk: dmg %.2f, severity %.2f" % [float(res.get("dmg", 0.0)), sev])
	t.check(cs.focus_hits == 1 and _near(f0 - p.focus, Tuning.f("focus.hit_drain") * sev, 0.5), "a blow drains focus (%.1f -> %.1f)" % [f0, p.focus])
	t.check(not cs.head_hit(), "a blow to the trunk leaves the reading as it was")
	var hg := f.head.global_transform
	f.apply_hit(f.head, {"impulse": 8.0, "type": "blunt", "hardness": 0.5, "heavy": 0.5, "point": hg * Vector3(0, 0, f.head.half_ext.z), "dir": -(hg.basis.orthonormalized() * Vector3(0, 0, 1))})
	await _frames(1)
	t.check(cs.head_hit() and cs.read_opts().get("head_hit", false), "a blow to the head: the reading is stricter")
	t.check(_near(cs.head_hit_until - cs.clock, Tuning.f("injury.head_hit_s"), 0.1), "for 15 s")
	# focus at zero: the line shakes
	p.focus = 0.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	var want := Tuning.f("focus.tremor_amplitude_frac") * (1.0 - Tuning.f("injury.tremor_filter"))
	t.check(_near(c.caster.tremor_frac, want, 2e-4), "at zero focus the hand shakes (%.4f of the screen, after the filter)" % c.caster.tremor_frac)
	var st := clean("M")
	var ev := await _cast(c, st)
	t.check(ev != null, "and he still casts")
	if ev != null:
		var dev := 0.0
		var s2 := ev.stroke
		var k := mini(s2.size(), st.size())
		for i in k:
			dev = maxf(dev, s2.points[i].distance_to(st.points[i]))
		t.check(dev > 2.0, "the drawn line is shaken off the hand's path (by up to %.1f px)" % dev)
	_done(c)


## A blunt blow that breaks the forearm's bone (Wrecksmith: J past BREAK_J) without crushing it thin enough to hang.
func _break_forearm(f: Fighter, side: String, impulse := 28.0) -> int:
	var fo: VoxelPart = f.arm[side].fore
	var k := 0
	while not fo.fractured and k < 8:
		fo.hp = 1000.0
		var gt := fo.global_transform
		var bz := gt.basis.orthonormalized() * Vector3(0, 0, 1)
		f.apply_hit(fo, {"impulse": impulse, "type": "blunt", "hardness": 0.9, "heavy": 1.0, "point": gt * Vector3(0, 0, fo.half_ext.z), "dir": -bz})
		k += 1
		for i in 4:
			await get_tree().physics_frame
	return k

func _cut_forearm(f: Fighter, side: String) -> void:
	await _break_forearm(f, side)
	var fo: VoxelPart = f.arm[side].fore
	var j := 0
	while not fo.severed and j < 16:
		fo.hp = 1000.0
		var gt2 := fo.global_transform
		var bx := gt2.basis.orthonormalized()
		f.apply_hit(fo, {"impulse": 60.0, "type": "edge", "hardness": 0.9, "sharpness": 1.0, "point": gt2 * Vector3(fo.half_ext.x, 0.0, 0.0), "dir": -bx.x, "axis": bx.z, "edge": -bx.x, "weapon": true})
		j += 1
		for i in 4:
			await get_tree().physics_frame


func test_a_broken_wand_arm_shakes_the_line_still_casts_and_J_moves_the_wand() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	var w: Wizard = c.wizards[0]
	var f := w.f
	var wand := w.held_wand()
	var k := await _break_forearm(f, "R")
	await _frames(10)
	t.check(f.arm.R.fore.fractured and not f.arm.R.fore.severed and not f.arm.R.fore.hanging, "the wand arm is broken (%d blows)" % k)
	t.check(f.weapons.R == wand, "and still holds the wand (\"זרוע שבורה עדיין מטילה\")")
	cs.pool.focus = Tuning.f("focus.max")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var want := Tuning.f("injury.broken_tremor_frac") * (1.0 - Tuning.f("injury.tremor_filter"))
	t.check(c.caster.tremor_frac >= want - 1e-4, "a broken bone shakes the line hard (%.4f of the screen)" % c.caster.tremor_frac)
	var st := clean("M")
	var ev := await _cast(c, st)
	t.check(ev != null and ev.hand == Stroke.Hand.RIGHT and ev.spec.subject != "", "the broken arm casts (%s)" % (ev.spec.name if ev != null else "nothing"))
	if ev != null:
		var dev := 0.0
		for i in mini(ev.stroke.size(), st.size()):
			dev = maxf(dev, ev.stroke.points[i].distance_to(st.points[i]))
		t.check(dev > 0.5 * want * ev.stroke.screen_height(), "its line shakes (by up to %.1f px)" % dev)
	# J: the wand goes over to the good hand in casting.hand_swap_s
	await _frames(30)
	await _key(KEY_J, true)
	await _key(KEY_J, false)
	t.check(f.weapons.R == wand and c.caster.swap_t >= 0.0, "J: the wand is on its way")
	await _frames(int(Tuning.f("casting.hand_swap_s") * 120.0) + 4)
	t.check(f.weapons.L == wand and f.weapons.R == null, "after %.1f s it is in his left hand" % Tuning.f("casting.hand_swap_s"))
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.check(c.caster.tremor_frac < want * 0.5, "the left hand does not shake (%.4f)" % c.caster.tremor_frac)
	var ev2 := await _cast(c, stroke("M", "bolt", 0.25, 0.4, 31, {"hand": Stroke.Hand.LEFT, "dominant": Stroke.Hand.RIGHT}), MOUSE_BUTTON_LEFT)
	t.check(ev2 != null and ev2.hand == Stroke.Hand.LEFT and ev2.spec.subject == "fire", "the left button draws now, from the left hand")
	if ev2 != null:
		var g := ev2.result.subject()
		var off := 1.0 - (1.0 - g.confidence) * (1.0 + Tuning.f("casting.offhand_accuracy_penalty"))
		t.check(g.confidence < 1.0 and _near(ev2.result.accuracy, off, 1e-3), "as the off hand: 30%% less accurate (%.3f of %.3f)" % [ev2.result.accuracy, g.confidence])
	_done(c)


func test_a_cut_off_wand_hand_drops_the_wand_the_other_catches_it_and_no_hands_lose_the_round() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	var w: Wizard = c.wizards[0]
	var f := w.f
	var wand := w.held_wand()
	var lost := []
	c.round_lost.connect(func(slot: int, why: String) -> void: lost.append([slot, why]))
	await _cut_forearm(f, "R")
	t.check(f.arm.R.fore.severed and f.weapons.R == null, "the wand hand is cut off and the wand falls")
	var waited := 0
	while f.weapons.L != wand and waited < 240:
		await get_tree().physics_frame
		waited += 1
	t.check(f.weapons.L == wand and waited <= int((Tuning.f("casting.one_hand_catch_s") + 0.1) * 120.0), "the other hand catches it (%.2f s)" % (waited / 120.0))
	t.check(lost.is_empty() and c.lost_slot < 0 and c.caster.can_cast, "one hand left: the duel goes on")
	await _frames(30)
	var n := cs.events.size()
	await _play(clean("M"), MOUSE_BUTTON_RIGHT)
	await _frames(2)
	t.check(cs.events.size() == n, "the cut-off hand's button draws nothing")
	var ev := await _cast(c, stroke("M", "bolt", 0.25, 0.4, 31, {"hand": Stroke.Hand.LEFT, "dominant": Stroke.Hand.RIGHT}), MOUSE_BUTTON_LEFT)
	t.check(ev != null and ev.hand == Stroke.Hand.LEFT, "the hand that is left casts")
	await _cut_forearm(f, "L")
	await _frames(4)
	t.check(lost.size() == 1 and int(lost[0][0]) == w.slot and c.lost_slot == w.slot and not c.caster.can_cast, "both hands gone: the round is lost (\"הפסד באיבוד שתי הידיים\")")
	n = cs.events.size()
	await _play(clean("M"), MOUSE_BUTTON_LEFT)
	await _play(clean("M"), MOUSE_BUTTON_RIGHT)
	await _frames(2)
	t.check(cs.events.size() == n and not c.caster.drawing, "and nothing casts any more")
	_done(c)


func test_stance_at_the_release_goes_to_the_spell() -> void:
	var c := _court()
	await _frames(60)
	var ev := await _cast(c, clean("M"))
	t.check(ev != null and ev.stance == CastContext.STANDING and _near(float(Grammar.extras(ev.spec)["power_channels"]), Tuning.f("casting.standing_power"), 1e-4), "standing still: +15%% power")
	await _frames(30)
	await _key(KEY_W, true)
	await _frames(90)
	var v := CastBody.velocity(c.wizards[0])
	var ev2 := await _cast(c, clean("M"))
	await _key(KEY_W, false)
	print("   walking: %.2f m/s at the press, %.2f at the release" % [v.length(), ev2.velocity.length() if ev2 != null else -1.0])
	t.check(ev2 != null and ev2.stance == CastContext.RUNNING, "walking on: he is running (%s)" % (ev2.stance if ev2 != null else "-"))
	if ev2 != null:
		var ex := Grammar.extras(ev2.spec)
		t.check(_near(float(ex["power_channels"]), 1.0, 1e-4) and (ex.get("carry_velocity", Vector3.ZERO) as Vector3).length() > Tuning.f("casting.moving_min_mps"), "no standing bonus, and the Lance carries his speed")
	_done(c)


func test_the_hud_draws_mana_and_focus_without_text() -> void:
	var c := _court()
	await _frames(30)
	var h := c.hud
	t.check(h != null and h.pool == c.casting.pool, "the courtyard's player has the HUD on his pool")
	var texts := h.find_children("*", "Label", true, false) + h.find_children("*", "RichTextLabel", true, false) + h.find_children("*", "Label3D", true, false)
	t.check(texts.is_empty(), "no text in it")
	var rs := h.rects()
	var vs := get_viewport().get_visible_rect().size
	var screen := Rect2(Vector2.ZERO, vs)
	t.check(screen.encloses(rs["mana"]) and screen.encloses(rs["focus"]) and (rs["mana"] as Rect2).size.x > (rs["mana"] as Rect2).size.y * 10.0, "two slim bars on the screen")
	var ev := await _cast(c, clean("M"))
	await _frames(3)
	t.check(ev != null and _near(float(h.shown["mana"]), c.casting.pool.mana, 0.01) and float(h.ghost["mana"]) > float(h.shown["mana"]) + 5.0, "a cast: the bar drops and what it took stays pale a moment (%.1f / ghost %.1f)" % [float(h.shown["mana"]), float(h.ghost["mana"])])
	_done(c)


## A sequence of strokes (crooked and cancelled ones among them) as numbers.
func _run_all() -> Array:
	var c := _court()
	await _frames(60)
	c.casting.show_placeholder = false
	var out := []
	var seq := [clean("M"), stroke(String(CROOKED[0]), "bolt", 0.25, float(CROOKED[2]), int(CROOKED[1])), clean("wave", "wall")]
	for st: Stroke in seq:
		await _cast(c, st)
		await _frames(20)
		var ev: CastEvent = c.casting.last_event
		out.append(_numbers(ev))
	await _play(clean("square", "rune"), MOUSE_BUTTON_RIGHT, 0.6)
	await _button(MOUSE_BUTTON_MIDDLE, true)
	await _button(MOUSE_BUTTON_MIDDLE, false)
	await _button(MOUSE_BUTTON_RIGHT, false)
	out.append("cancel %.4f %.4f" % [float(c.casting.last_cancel.get("mana_lost", -1.0)), float(c.casting.last_cancel.get("focus_cost", -1.0))])
	c.casting.pool.focus = 0.0
	await get_tree().physics_frame
	await _cast(c, clean("spiral"))
	out.append(_numbers(c.casting.last_event))
	out.append("pool %.4f %.4f" % [c.casting.pool.mana, c.casting.pool.focus])
	_done(c)
	await _frames(5)
	return out


## What a cast decided, as numbers: the spec, the reading, the resources (not the lock point: the bodies it was taken on
## sway in the physics, a millimetre differently in each world).
func _numbers(ev: CastEvent) -> String:
	if ev == null:
		return "none"
	var d := ev.to_dict()
	d.erase("lock")
	d.erase("aim")
	return JSON.stringify(d)


func test_the_same_strokes_cost_and_fail_the_same() -> void:
	var a: Array = await _run_all()
	var b: Array = await _run_all()
	t.check(a.size() == 6 and a == b, "two courtyards, the same strokes (a crooked one, a cancel, a shaking hand): the same specs, costs and resources")
	if a != b:
		for i in mini(a.size(), b.size()):
			if a[i] != b[i]:
				print("   differs at %d:\n     %s\n     %s" % [i, a[i], b[i]])
