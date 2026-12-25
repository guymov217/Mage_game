extends Node
## THE VFX TOOLKIT IS WIRED INTO PLAY (docs/style/spell_look_audit.md section 5 step 1; SpellPresenter): every cast drawn
## through the real path (StrokeSynth -> CasterInput -> recognizer -> Caster -> the executor) plays its form's effect from
## the toolkit, never the old placeholder art, and the effect is freed when the spell ends.
##   trials  the 7 launch schools x Bolt, Burst, Beam, Wall, Nova, Rune in the alchemy toad's room (CreatureSpells,
##           draw-only: the executor owns the blow): Bolt a SpellFx riding the executor's body, Burst a BurstFx cone, Beam a
##           BeamFx, Wall a WallFx curtain (fire, water, air, telekinesis; earth and ice are Breakable panels),
##           Nova a NovaFx wave, Rune a RuneFx; Blades Bolts use a steel crescent. Unmigrated forms have stand-ins.
##   duel    DuelSpells on the courtyard: the effect IS the spell (its live body strikes the foe and pushes him).
##   hooks   the forms with no look yet (Raise, Imbue, Mark, Tether, Orbit) go through SpellPresenter.form_hooks.
##   determinism  the same drawn casts twice: the same effects, schools and beat frames.

var t

const SYMBOL := {"fire": "M", "water": "wave", "earth": "square", "air": "spiral", "ice": "triangle", "telekinesis": "C", "blades": "barb"}
const SEVEN := ["fire", "water", "earth", "air", "ice", "telekinesis", "blades"]
const FORMS := ["bolt", "burst", "beam", "wall", "nova", "rune"]
const CLASS_OF := {"bolt": "SpellFx", "burst": "SpellFx", "beam": "BeamFx", "wall": "SpellFx", "nova": "NovaFx", "rune": "SpellFx"}
## (school, form) pairs the recognizer cannot read from StrokeSynth's strokes against the full launch + academy symbol set
## (the barb with the Nova ending reads as eye / two_bars + burst at every size and noise): reported to the casting owners.
const UNREADABLE := [["blades", "nova"]]
const DRAWS := 4           # strokes a bot may draw before the recognizer reads the spell it meant
const AIM_M := 7.0
const SIDE_M := 2.2
const SETTLE := 20
const DUEL_A := Vector3(6.0, 0.0, -7.5)
const DUEL_B := Vector3(6.0, 0.0, 4.5)
const AFTER := 60          # physics frames after the release before the look is read
const FREE_WAIT := 30      # frames for a dropped effect to be freed
const FREE_LIMIT := 1200   # frames for a spell's look to play out after the room is cleared (a burst's dust, a rune going out)


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _room() -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("alchemy_toad"), true)
	d.yard.caster.frame_clock = true
	d.caster.show_placeholder = false
	d.active.front().stagger = 12.0
	return d


func _hold(d: CreatureDirector) -> void:
	if d.active.size() > 0:
		d.active.front().stagger = 12.0


## Draws `glyph` + `ending` through the real input path, locked on `aim`. Returns the cast's SpellSpec (or null).
func _draw(input: CasterInput, caster: Caster, glyph: String, ending: String, aim: Vector3, wiz: Wizard, hold := Callable(), salt := 0) -> SpellSpec:
	var synth := StrokeSynth.new(hash(glyph + ending + ("" if salt == 0 else str(salt))) & 0xffff)
	var drawn := synth.draw({"symbol": glyph, "ending": ending, "noise": 0.12, "size": 0.25,
			"events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
	return await _play_stroke(input, caster, drawn, aim, wiz, hold)


func _play_stroke(input: CasterInput, caster: Caster, drawn: Stroke, aim: Vector3, wiz: Wizard, hold := Callable()) -> SpellSpec:
	var count := caster.events.size()
	input.begin(input.wand_hand())
	input.lock_point = aim
	wiz.aim_point = aim
	for i in range(1, drawn.size()):
		while input.stroke_time() < drawn.times[i]:
			if hold.is_valid():
				hold.call()
			await _steps(1)
		input.pen_to(input.stroke.crosshair + drawn.points[i] - drawn.points[0])
	while input.stroke_time() < drawn.released_at:
		await _steps(1)
	input.release()
	if caster.events.size() > count:
		return caster.events.back().spec
	return null


func _aim(d: CreatureDirector, form: String) -> Vector3:
	var me := d.player()
	var toad: Vector3 = d.active.front().pos() if d.active.size() > 0 else me + Vector3.RIGHT * 9.0
	var fwd := Vector3(toad.x - me.x, 0.0, toad.z - me.z).normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	var p := Vector3(me.x, 0.0, me.z) + fwd * AIM_M + side * SIDE_M
	if form in ["bolt", "beam"]:
		p.y = 1.0
	return p


## SpellPresenter.played keeps its last LOG_KEEP entries: emptied before each cast, so an index counts from the cast.
static func _fresh_log() -> int:
	SpellPresenter.played.clear()
	return 0


## The effects played since `n0` for `form` (SpellPresenter.played).
static func _since(n0: int, form: String) -> Array:
	var out := []
	for i in range(n0, SpellPresenter.played.size()):
		var e: Dictionary = SpellPresenter.played[i]
		if String(e.form) == form:
			out.append(e)
	return out


## One drawn cast in the trial room: its look checked, then the room cleared and the look freed. Returns its signature.
func _trial_cast(d: CreatureDirector, sc: String, form: String) -> Dictionary:
	d.projectiles.clear()
	d.caster.pool.mana = Tuning.f("mana.max")
	d.caster.pool.focus = Tuning.f("focus.max")
	for i in SETTLE:
		_hold(d)
		await _steps(1)
	var n0 := _fresh_log()
	var spec: SpellSpec = null
	for attempt in DRAWS:
		# (a bot redraws a stroke the recognizer read as another spell, as a player would: the misread cast is cleared first)
		n0 = _fresh_log()
		spec = await _draw(d.yard.caster, d.caster, String(SYMBOL[sc]), form, _aim(d, form), d.wizard, _hold.bind(d), attempt)
		if spec != null and spec.form == form and spec.subject == sc and not spec.backfire:
			break
		d.projectiles.clear()
		d.caster.pool.mana = Tuning.f("mana.max")
		d.caster.pool.focus = Tuning.f("focus.max")
		for i in SETTLE:
			_hold(d)
			await _steps(1)
	var what := "%s %s" % [sc, form]
	if not t.check(spec != null and spec.form == form and spec.subject == sc and not spec.backfire, what + ": drawn and read (%s)" % ("none" if spec == null else "%s %s bf=%s" % [spec.subject, spec.form, spec.backfire])):
		return {}
	for i in AFTER:
		_hold(d)
		await _steps(1)
	var got := _since(n0, form)
	var solid_wall := form == "wall" and sc in ["earth", "ice"]
	var sig := {"what": what, "n": got.size(), "fx": [], "beats": []}
	if solid_wall:
		# (earth, ice: the executor's Breakable panels are the wall; WallFx draws the curtains)
		t.check(got.is_empty() or got.all(func(e: Dictionary) -> bool: return e.fx != null), what + ": the panels stand, no placeholder")
		d.projectiles.clear()
		return sig
	if not t.check(not got.is_empty(), what + ": its form's effect was played (SpellPresenter)"):
		print("  NOT PLAYED %s finished=%s victory=%s pending=%d last=%s" % [what, d.finished, d.victory, d._pending.size(), str(SpellPresenter.played.slice(-3).map(func(e): return [e.form, e.school, e.kind]))])
	var live: Array = []
	for e: Dictionary in got:
		var fx: SpellFx = e.fx
		t.check(String(e.kind) == "fx" and fx != null, what + ": the toolkit's look, not a hook or nothing")
		if fx == null:
			continue
		var cname := String((fx.get_script() as Script).get_global_name())
		t.eq(cname, String(CLASS_OF[form]), what + ": a %s" % CLASS_OF[form])
		t.check(String(e.fx_school) in SEVEN, what + ": drawn in a launch look (%s)" % e.fx_school)
		if form == "burst":
			t.check(fx.burst != null, what + ": BurstFx's cone")
		elif form == "wall":
			t.check(fx.wall != null, what + ": WallFx's curtain")
		elif form == "rune":
			t.check(fx.rune != null, what + ": RuneFx")
		t.check(fx.draw_only, what + ": draw-only in the trials (the executor owns the blow)")
		t.check(fx.f >= fx.fire_f, what + ": released on the cast")
		(sig.fx as Array).append("%s/%s/%s" % [e.form, e.fx_school, (fx.get_script() as Script).get_global_name()])
		(sig.beats as Array).append(fx.beats.keys())
		live.append(weakref(fx))
	if form == "bolt":
		var shots: Array = d.projectiles._shots
		t.check(shots.all(func(s: Dictionary) -> bool: return s.get("visual") == null), what + ": no placeholder missile art")
	d.projectiles.clear()
	var freed := func() -> bool: return live.all(func(w: WeakRef) -> bool: return w.get_ref() == null)
	for i in FREE_LIMIT:
		if freed.call():
			break
		await _steps(1)
	if not t.check(freed.call(), what + ": its effect freed when the spell ended"):
		for w: WeakRef in live:
			var x: SpellFx = w.get_ref()
			if x != null:
				print("  UNFREED %s f=%d fire=%d end=%d done=%s phase=%s beats=%s" % [what, x.f, x.fire_f, x.end_f, x.done, x.phase, x.beats.keys()])
	return sig


func test_every_school_and_form_cast_in_the_trials_plays_its_fx() -> void:
	var d := _room()
	await _steps(45)
	t.check(not d.projectiles.has_method("_missile_art") and not d.projectiles.has_method("_sigil"), "the placeholder art is gone")
	for sc: String in SEVEN:
		for form: String in FORMS:
			if [sc, form] in UNREADABLE:
				continue
			await _trial_cast(d, sc, form)
	# (the blades' Nova cannot be drawn yet (UNREADABLE): its look through the same path, the presenter's, at the room)
	var vd0 := SpellPresenter.director(d.yard)
	var me := d.player()
	_fresh_log()
	var nv := SpellPresenter.play(vd0, "nova", SpellPresenter.opts_bare("blades", me + Vector3.UP, me + Vector3(1, 1, 0),
		{"draw_only": true, "origin": Vector3(me.x, 0.0, me.z), "targets": []}))
	t.check(nv is NovaFx and nv.school == "blades" and String(SpellPresenter.played[0].kind) == "fx", "blades nova uses its own cutting ring")
	SpellPresenter.drop(nv)
	var vd := SpellPresenter.director(d.yard)
	await _steps(FREE_WAIT)
	t.check(vd.live() <= 2, "the director holds no leaked effects (%d live)" % vd.live())
	t.check(vd.governor != null and vd.lights != null, "the budgets (governor, light pool) are the director's")
	d.yard.queue_free()
	Physique.forced = ""


func test_bolt_impact_plays_at_the_contact() -> void:
	var d := _room()
	await _steps(45)
	var toad := d.active[0]
	# The bestiary toad swallows only through its open mouth. Count physical
	# impacts on this creature, including any second blow from the drawing.
	var blows := []
	Knockback.current.pushed.connect(func(f: Fighter, info: Dictionary) -> void:
		if f == toad:
			blows.append(info))
	var n0 := _fresh_log()
	var spec := await _draw(d.yard.caster, d.caster, "M", "bolt", toad.pos(), d.wizard, _hold.bind(d))
	t.check(spec != null and spec.form == "bolt", "a drawn fire bolt")
	await _steps(2)
	var got := _since(n0, "bolt")
	t.check(not got.is_empty() and got[0].fx != null, "its SpellFx rides the executor's body")
	if got.is_empty() or got[0].fx == null:
		d.yard.queue_free()
		return
	var fx: SpellFx = got[0].fx
	var hit_f := -1
	for i in 140:
		_hold(d)
		await _steps(1)
		if hit_f < 0 and is_instance_valid(fx) and fx.beats.has("impact"):
			hit_f = i
			var dd := fx.struck_at.distance_to(toad.pos()) if fx.struck_at.is_finite() else INF
			t.check(dd < 1.6, "the impact plays where the body met the toad (%.2f m)" % dd)
	t.check(hit_f >= 0, "the school's impact played at the contact")
	t.eq(blows.size(), 1, "one blow, the executor's (the picture adds none)")
	if blows.size() == 1:
		t.check(blows[0].school == "fire" and blows[0].P > 0.0, "the drawn fire bolt pushed the toad")
	d.yard.queue_free()
	Physique.forced = ""


func test_forms_with_no_look_go_through_the_hooks() -> void:
	var d := _room()
	await _steps(45)
	var called := []
	SpellPresenter.form_hooks["raise"] = func(vd: VfxDirector, o: Dictionary) -> SpellFx:
		called.append(String(o.get("spell_school", "")))
		return null
	d.caster.pool.mana = Tuning.f("mana.max")
	var n0 := _fresh_log()
	var spec := await _draw(d.yard.caster, d.caster, "square", "raise", _aim(d, "raise"), d.wizard, _hold.bind(d))
	await _steps(10)
	SpellPresenter.form_hooks.erase("raise")
	if t.check(spec != null and spec.form == "raise", "a drawn earth Raise"):
		t.eq(called, ["earth"], "Raise's look plugs in through SpellPresenter.form_hooks")
		var got := _since(n0, "raise")
		t.check(got.size() == 1 and String(got[0].kind) == "none", "no look yet: nothing drawn, never the old art")
	d.projectiles.clear()
	await _steps(SETTLE)
	d.caster.pool.mana = Tuning.f("mana.max")
	n0 = _fresh_log()
	spec = await _draw(d.yard.caster, d.caster, "M", "imbue", _aim(d, "imbue"), d.wizard, _hold.bind(d))
	await _steps(10)
	if t.check(spec != null and spec.form == "imbue", "a drawn fire Imbue"):
		var got := _since(n0, "imbue")
		t.check(got.size() == 1 and String(got[0].kind) == "hook" and got[0].fx is NovaFx and (got[0].fx as NovaFx).aura,
			"Imbue's temporary look: the school's aura on the caster (TODO ImbueFx)")
	d.yard.queue_free()
	Physique.forced = ""


func _duel_yard() -> Courtyard:
	var c := Courtyard.new()
	add_child(c)
	c.build(true)
	# (two wizards 12 m apart on a clear lane of the courtyard, as tests/test_spell_through.gd's: the fountain stands mid-yard)
	c.wizards.append(Wizard.spawn(c, DUEL_A, DUEL_B, Color(0.2, 0.3, 0.5), 0, "ice", "Wizard A", "adept"))
	c.wizards.append(Wizard.spawn(c, DUEL_B, DUEL_A, Color(0.5, 0.2, 0.2), 1, "fire", "Wizard B", "adept"))
	c.play()
	c.caster.frame_clock = true
	return c


## The duel: DuelSpells plays each drawn cast as the physical spell (the effect's own body and law).
func test_duel_casts_play_the_physical_spell() -> void:
	var c := _duel_yard()
	var ds := DuelSpells.attach(c)
	await _steps(60)
	var me: Wizard = c.wizards[0]
	var foe: Wizard = c.wizards[1]
	var aim := foe.f.torso.global_position
	var n := 0
	for sc: String in SEVEN:
		for form: String in FORMS:
			if [sc, form] in UNREADABLE:
				continue
			n += 1
			await _duel_cast(c, me, foe, aim, sc, form)
	t.check(ds.casts >= n, "duel: every cast went through the executor (%d of %d)" % [ds.casts, n])
	c.queue_free()


## The same two glyphs in both orders exercise an energy missile and a water blob.
## A successful picture alone used to pass through the defender without striking him.
func test_mixed_bolts_hit_once_or_stop_at_cover() -> void:
	for covered in [false, true]:
		await _mixed_bolt("fire", "water", false, covered)
		await _mixed_bolt("water", "fire", true, covered)
		await _mixed_bolt("fire", "air", false, covered)
		await _mixed_bolt("air", "fire", false, covered)


func _mixed_bolt(first: String, second: String, perfect: bool, covered: bool) -> void:
	var what := "%s + %s, cover=%s" % [first, second, covered]
	var c := _duel_yard()
	DuelSpells.attach(c)
	var wall: Breakable
	var hp0 := 0.0
	if covered:
		wall = Breakable.make(c, "sp_wall_stone", "stone", Vector3(6, 0, 2.5), 0.0,
				Courtyard._box(Vector3(1.8, 2.4, 0.45)), Vector3(0, 1.2, 0), [], {}, false, 6.0)
		hp0 = wall.hp
	await _steps(60)
	var me: Wizard = c.wizards[0]
	var foe: Wizard = c.wizards[1]
	var hits := [0]
	foe.f.hit_taken.connect(func(_f: Fighter, _res: Dictionary): hits[0] += 1)
	var drawn := StrokeSynth.new(5 if second == "air" else 2).draw({"symbols": [SYMBOL[first], SYMBOL[second]], "ending": "bolt",
			"noise": 0.25 if perfect else (0.8 if second == "water" else 0.62), "size": 0.23, "speed": 1.2, "comma_s": 0.55,
			"events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
	var n0 := _fresh_log()
	var spec := await _play_stroke(c.caster, c.casting, drawn, foe.f.torso.global_position, me)
	t.check(spec != null and spec.subject == first and spec.payload == second and spec.perfect == perfect,
			what + ": both symbols and quality read")
	await _steps(4)
	var played := _since(n0, "bolt")
	var mixture: Variant
	if t.check(played.size() == 1 and is_instance_valid(played[0].fx), what + ": one Bolt"):
		var fx: SpellFx = played[0].fx
		t.eq(fx.variant, "perfect" if perfect else "mix:" + second, what + ": cast variant")
		t.eq(fx.school2, second, what + ": second school visible")
		mixture = fx.get_meta("mixed_cast")
		t.check(fx.piece != null, what + ": live missile")
	await _steps(144)
	t.eq(hits[0], 0 if covered else 1, what + ": blows on defender")
	if t.check(is_instance_valid(mixture), what + " has a physical reaction"):
		var expected := {"fire+water":"steam_cloud", "water+fire":"steam_lane", "fire+air":"blastfire", "air+fire":"firestorm"}
		t.eq(mixture.kind, expected[first + "+" + second], what + " order selects the reaction")
		if t.check(mixture.record.size() == 1, what + " one contact"):
			t.eq(mixture.record[0].body, not covered, what + " cover intercepts the reaction")
		if "water" in [first, second]:
			t.eq(mixture.heat, 0.0, what + " no auto-ignition")
	if covered:
		t.check(wall.hp < hp0, what + ": stone took the blow")
	c.queue_free()
	await _steps(4)


## One drawn duel cast: its effect is the physical spell (not draw-only); fire's Bolt is followed to the foe it pushes.
func _duel_cast(c: Courtyard, me: Wizard, foe: Wizard, aim: Vector3, sc: String, form: String) -> void:
	var what := "duel: %s %s" % [sc, form]
	var spec: SpellSpec = null
	var n0 := 0
	for attempt in DRAWS:
		c.casting.pool.mana = Tuning.f("mana.max")
		c.casting.pool.focus = Tuning.f("focus.max")
		n0 = _fresh_log()
		# (fire's bolt and beam at the foe; the other schools' past his shoulder, so 40 casts do not fell him mid-test)
		var at := aim if form in ["bolt", "beam"] else me.f.torso.global_position.lerp(aim, 0.5) * Vector3(1, 0, 1)
		if form in ["bolt", "beam"] and sc != "fire":
			at += Vector3.RIGHT * SIDE_M
		spec = await _draw(c.caster, c.casting, String(SYMBOL[sc]), form, at, me, Callable(), attempt)
		if spec != null and spec.form == form and spec.subject == sc and not spec.backfire:
			break
		await _steps(30)
		SpellPresenter.director(c).clear()
	if not t.check(spec != null and spec.form == form and spec.subject == sc, what + ": drawn and read"):
		return
	await _steps(4)
	var got := _since(n0, form)
	if not t.check(not got.is_empty() and got[0].fx != null and not (got[0].fx as SpellFx).draw_only, what + ": its effect is the physical spell"):
		return
	var fx: SpellFx = got[0].fx
	t.eq(String((fx.get_script() as Script).get_global_name()), String(CLASS_OF[form]), what + ": a %s" % CLASS_OF[form])
	t.check(fx.school in SEVEN, what + ": drawn in a launch look (%s), never the placeholder" % fx.school)
	if sc == "blades":
		t.eq(fx.school, "blades", "the duel shows the actual cutting crescent")
	if form == "bolt" and sc == "fire":
		var rec0 := c.knock.record.size()
		for i in 200:
			await _steps(1)
			if not fx.solid_hit.is_empty():
				break
		t.check(fx.piece != null or not fx.solid_hit.is_empty(), what + ": a live body")
		t.check(not fx.solid_hit.is_empty() and bool(fx.solid_hit.get("body", false)), what + ": it struck the foe (%s)" % str(fx.solid_hit))
		await _steps(4)
		t.check(c.knock.record.size() > rec0, what + ": and pushed him")
	await _steps(90)
	var live := weakref(fx)
	SpellPresenter.director(c).clear()
	await _steps(FREE_WAIT)
	t.check(live.get_ref() == null, what + ": its effect freed")


## The same drawn casts twice, in fresh rooms: the same effects, looks and beats.
func test_wired_looks_are_deterministic() -> void:
	var runs := []
	for r in 2:
		var d := _room()
		await _steps(45)
		var sigs := []
		for sc: String in ["fire", "blades"]:
			for form: String in ["bolt", "burst", "beam", "rune"]:
				sigs.append(await _trial_cast(d, sc, form))
		runs.append(sigs)
		d.yard.queue_free()
		Physique.forced = ""
		await _steps(4)
	t.eq(var_to_str(runs[0]), var_to_str(runs[1]), "the same casts play the same looks and beats")
