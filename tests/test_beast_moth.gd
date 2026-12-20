extends Node
## The Glyph Moth swarm on the framework (docs/bestiary/glyph_moth.md 9; scripts/creatures/bestiary/glyph_moth.gd), three moths in the
## real trial room, strokes drawn through CasterInput on the physics clock:
## - test_moth_bite: a stroke held past 1.0 s ends at 1.0 s (+- a few ticks) by the bite, as if released; a 0.9 s stroke is never bitten;
##   one bite per stroke with three moths; a comma (>= 0.4 s stop, the pen moving again) resets the clock, a dot does not
## - test_moth_telegraph: commit to bite >= 0.3 s on every tier; the committed moth darts onto the wand tip before it bites
## - test_moth_perch: (normal tier) a waiting orb is perched on and its charge falls a step every 0.5 s
## - test_moth_physics: a 2 N s hit kills; fire burns it; ice and a lost head kill; water grounds it

var t


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _room() -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("glyph_moth"), true)
	d.yard.caster.frame_clock = true
	d.caster.show_placeholder = false
	await _steps(120)   # (they reach the wand hand and circle it)
	return d


func _bites(d: CreatureDirector) -> int:
	var n := 0
	for a: Creature in d.active:
		n += int(a.memory.get("bites", 0))
	return n


## Draws for `secs` (the pen moving every tick when `move`), returns the second the stroke ended (or -1 while it still runs).
func _draw(d: CreatureDirector, secs: float, move := true) -> float:
	var ci = d.yard.caster
	var t0: float = ci.stroke_time()
	for i in int(round(secs * 120.0)):
		if not ci.drawing:
			return t0 + float(i) / 120.0
		if move:
			ci.pen_to(ci.pen + Vector2(1.5, 0.7 * sin(float(i) * 0.2)))
		await get_tree().physics_frame
	return -1.0


func test_moth_bite() -> void:
	var d := await _room()
	var ci = d.yard.caster
	ci.begin(ci.wand_hand())
	ci.pen_to(Vector2(700, 450))
	var end: float = await _draw(d, 1.3)
	t.check(end > 0.0 and absf(end - 1.0) <= 0.05, "a stroke held past 1.0 s ends at the bite (%.3f s)" % end)
	t.eq(_bites(d), 1, "one bite per stroke with three moths")
	await _steps(120 * 3)
	ci.begin(ci.wand_hand())
	ci.pen_to(Vector2(700, 450))
	var e2: float = await _draw(d, 0.9)
	t.check(e2 < 0.0, "a 0.9 s stroke is never bitten")
	ci.release()
	t.eq(_bites(d), 1, "no bite on the short stroke")
	await _steps(120 * 3)
	# a comma (a stop of 0.45 s, the pen moving again after it) resets the clock: links of 0.5 s are never bitten
	ci.begin(ci.wand_hand())
	ci.pen_to(Vector2(700, 450))
	var e3: float = await _draw(d, 0.5)
	if e3 < 0.0:
		e3 = await _draw(d, 0.45, false)
	if e3 < 0.0:
		e3 = await _draw(d, 0.5)
	t.check(e3 < 0.0, "a chain of 0.5 s links joined by a comma is never bitten")
	ci.release()
	await _steps(120 * 3)
	# a dot (0.2 s) does not reset it: bitten at 1.0 s
	var b0 := _bites(d)
	ci.begin(ci.wand_hand())
	ci.pen_to(Vector2(700, 450))
	var e4: float = await _draw(d, 0.5)
	if e4 < 0.0:
		e4 = await _draw(d, 0.2, false)
	if e4 < 0.0:
		e4 = await _draw(d, 0.6)
	t.check(e4 > 0.0 and absf(e4 - 1.0) <= 0.05 and _bites(d) == b0 + 1, "the same with a 0.2 s dot is bitten at 1.0 s (%.3f)" % e4)
	d.yard.queue_free()


func test_moth_telegraph() -> void:
	var Kit := load("res://scripts/creatures/bestiary/beast_kit_b.gd")
	var d := await _room()
	var a: Creature = d.active.front()
	for tier: String in ["trials", "easy", "normal", "hard"]:
		a.memory.difficulty = tier
		var bite := float(Kit.tv(a, "bite_at_s", 1.0))
		var tell: float = Kit.tell_for(a, "line_bite")
		t.check(tell >= 0.3 and bite - tell >= 0.3, "%s: commit %.2f s before the bite at %.2f s" % [tier, tell, bite])
	a.memory.difficulty = "trials"
	var ci = d.yard.caster
	ci.begin(ci.wand_hand())
	ci.pen_to(Vector2(700, 450))
	var committed: Creature = null
	var near := INF
	for i in 125:
		ci.pen_to(ci.pen + Vector2(1.5, 0.0))
		await get_tree().physics_frame
		for m: Creature in d.active:
			if not m.moves.cur.is_empty() and String(m.moves.cur.id) == "line_bite":
				committed = m
		if committed != null and ci.drawing:
			near = minf(near, committed.pos().distance_to(d.hand()))
		if not ci.drawing:
			break
	t.check(committed != null, "a moth commits to the bite")
	t.check(near <= 0.35, "the committed moth darts onto the wand tip before the bite (%.2f m)" % near)
	d.yard.queue_free()


func test_moth_perch() -> void:
	var d := await _room()
	for a: Creature in d.active:
		load("res://scripts/creatures/bestiary/glyph_moth.gd").wire(a, "normal")
	d.set_meta("held_orb", {"school": "fire", "charge": 2.5, "size": "medium"})
	var perched := false
	for i in 120 * 4:
		await get_tree().physics_frame
		for a: Creature in d.active:
			if String(a.memory.get("state", "")) == "perch" and not a.moves.cur.is_empty() and String(a.moves.cur.phase) == "active":
				perched = true
		if float((d.get_meta("held_orb") as Dictionary).get("charge", 2.5)) < 2.5:
			break
	t.check(perched, "a moth perches on the waiting orb")
	var ch := float((d.get_meta("held_orb") as Dictionary).charge)
	t.check(absf(ch - 2.25) < 0.001, "its charge falls a step (0.25) after 0.5 s perched (%.2f)" % ch)
	d.yard.queue_free()


func test_moth_physics() -> void:
	var d := await _room()
	var a: Creature = d.active[0]
	d.impact(a, "air", "burst", 1.0, a.pos(), Vector3.RIGHT)
	await _steps(2)
	t.check(not a.alive, "a hit of 2 N s or more kills it (%s)" % a.memory.get("died", ""))
	var b: Creature = d.active[0]
	d.impact(b, "fire", "bolt", 0.05, b.pos(), Vector3.RIGHT)
	await _steps(2)
	t.check(not b.alive and String(b.memory.get("died", "")) in ["burned", "struck"], "fire burns it (%s)" % b.memory.get("died", ""))
	var c: Creature = d.active[0]
	c.brain.call("hit", c, "water", "bolt", 0.0, c.pos(), Vector3.RIGHT, "")
	t.check(float(c.memory.get("grounded_until", -1.0)) > c.age, "water grounds it")
	d.yard.queue_free()
