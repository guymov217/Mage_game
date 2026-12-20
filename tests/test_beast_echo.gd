extends Node
## The Wandering Echo on the framework (docs/bestiary/wandering_echo.md 9; scripts/creatures/bestiary/wandering_echo.gd), in the real
## trial room with real casts (a stroke synthesised and released through the Caster):
## - test_echo_recast: a fire bolt released within 10 m comes back as a fire bolt at its caster 1.0 s after the release (listen 0.4 s
##   + the re-draw 0.6 s), power x0.8, the same spell form
## - test_echo_telegraph: the re-draw (the tier's redraw_s) is >= 0.3 s on every tier and the last anticipation key equals it
## - test_echo_unravel: a deliberate cancel within 7 m kills it; a forced one does not
## - test_echo_counters: a time hit erases the pending copy; arcane silences it (copy lost); a sound Nova shatters it
## - test_echo_fooled: an illusory cast wastes 2.8 s and leaves no copy; psychic confuses it 6 s (a seeded random wizard)

var t


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _room() -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("wandering_echo"), true)
	d.yard.caster.frame_clock = true
	d.caster.show_placeholder = false
	await _steps(3)
	return d


func _release(d: CreatureDirector, a: Creature, at := Vector3.INF) -> void:
	var synth := StrokeSynth.new(112)
	var stroke := synth.draw({"symbol": "M", "ending": "bolt", "noise": 0.2, "size": 0.25,
			"events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
	d.caster._on_released(stroke, at if at.is_finite() else a.pos())


func test_echo_recast() -> void:
	var d := await _room()
	var a: Creature = d.active[0]
	_release(d, a, a.pos() + Vector3(0.0, 0.0, 6.0))   # (aimed away from it: a plain echo at x0.8)
	await _steps(2)
	t.check(d.last_cast != null and a.brain.get("pending") == d.last_cast, "it hears the real release")
	var heard := String(d.last_cast.spec.subject)
	var power := float(d.last_cast.spec.power)
	var t0 := a.age
	var fired := -1.0
	for i in 160:
		await get_tree().physics_frame
		if not (a.memory.echoes as Array).is_empty():
			fired = (a.memory.echoes as Array).back().at
			break
	t.check(fired > 0.0 and absf(fired - t0 - 1.0) <= 0.05, "the copy leaves 1.0 s after the release (%.3f s)" % (fired - t0))
	var e: Dictionary = (a.memory.echoes as Array).back() if not (a.memory.echoes as Array).is_empty() else {}
	t.eq([e.get("school"), e.get("form")], [heard, String(d.last_cast.spec.form)], "the copy keeps the school and the form")
	t.check(absf(float(e.get("power", 0.0)) - power * 0.8) < 0.001, "power x0.8 (%.3f of %.3f)" % [float(e.get("power", 0.0)), power])
	var shot: Dictionary = d.projectiles._shots.back() if not d.projectiles._shots.is_empty() else {}
	t.check(bool(shot.get("enemy", false)) and String(shot.get("school", "")) == heard, "a hostile bolt of that school flies back at its caster")
	d.yard.queue_free()
	# resonance: the same spell aimed at it strikes it first; the copy comes back at full power
	var d2 := await _room()
	var b: Creature = d2.active[0]
	_release(d2, b)
	for i in 200:
		await get_tree().physics_frame
		if not (b.memory.echoes as Array).is_empty() or not b.alive:
			break
	var e2: Dictionary = (b.memory.echoes as Array).back() if not (b.memory.echoes as Array).is_empty() else {}
	t.check(not e2.is_empty() and absf(float(e2.get("k", 0.0)) - 1.0) < 0.001, "a spell that strikes it comes back at full power (x%.2f)" % float(e2.get("k", 0.0)))
	d2.yard.queue_free()


func test_echo_telegraph() -> void:
	var Kit := load("res://scripts/creatures/bestiary/beast_kit_b.gd")
	var d := await _room()
	var a: Creature = d.active[0]
	for tier: String in ["trials", "easy", "normal", "hard"]:
		a.memory.difficulty = tier
		var T: float = Kit.tell_for(a, "echo")
		var raw: Dictionary = Kit.dig(a.def.raw, "attacks.echo.anim")
		var tr: Dictionary = Kit.stretch(raw, T)
		var want := float(Kit.tv(a, "redraw_s", 0.6))
		t.check(T >= 0.3 and absf(T - want) < 0.0001 and absf(float((tr.anticipation as Array).back().t) - T) < 0.0001,
			"%s: the re-draw is redraw_s %.2f s and the last anticipation key equals it" % [tier, T])
		t.check(float(tr.hold[1]) >= float(tr.hold[0]), "%s: the hold survives" % tier)
	d.yard.queue_free()


func test_echo_unravel() -> void:
	var d := await _room()
	var a: Creature = d.active[0]
	d.yard.caster.begin(d.yard.caster.wand_hand())
	d.cancel()
	await _steps(2)
	t.check(a.alive, "a forced interruption does not unravel it")
	d.yard.caster.begin(d.yard.caster.wand_hand())
	d.yard.caster.cancel("button")
	await _steps(2)
	t.check(not a.alive and String(a.memory.get("died", "")) == "unravelled", "a deliberate cancel within 7 m unravels it")
	d.yard.queue_free()


func test_echo_counters() -> void:
	var d := await _room()
	var a: Creature = d.active[0]
	_release(d, a)
	await _steps(2)
	a.brain.call("hit", a, "time", "bolt", 0.2, a.pos(), Vector3.RIGHT, "")
	t.check(a.brain.get("pending") == null, "a time hit erases the pending copy")
	await _steps(140)
	t.check((a.memory.echoes as Array).is_empty(), "no copy comes back")
	_release(d, a)
	await _steps(2)
	a.brain.call("hit", a, "arcane", "bolt", 0.2, a.pos(), Vector3.RIGHT, "")
	t.check(a.brain.get("pending") == null and float(a.memory.get("silenced_until", -1.0)) > a.age + 2.5, "arcane silences it 3 s and the copy is lost")
	a.brain.call("hit", a, "sound", "nova", 0.2, a.pos(), Vector3.RIGHT, "")
	t.check(not a.alive and String(a.memory.get("died", "")) == "shattered", "a sound Nova shatters it")
	d.yard.queue_free()


func test_echo_fooled() -> void:
	var d := await _room()
	var a: Creature = d.active[0]
	_release(d, a, a.pos() + Vector3(0.0, 0.0, 6.0))
	await _steps(2)
	a.brain.set("pending", null)
	a.brain.set("listen_left", -1.0)
	a.moves.ready_at["echo"] = 0.0
	a.brain.call("cast", a, "illusion", "bolt", 1.0, a.pos(), "")
	t.check(a.brain.get("pending") == null and absf(float(a.moves.ready_at["echo"]) - a.moves.clock - 2.8) < 0.01,
		"an illusory cast fools it: no copy, 2.8 s wasted")
	a.brain.call("hit", a, "psychic", "bolt", 1.0, a.pos(), Vector3.RIGHT, "")
	t.check(absf(float(a.memory.get("confused_until", -1.0)) - a.age - 6.0) < 0.01, "psychic confuses it 6 s")
	d.yard.queue_free()
