extends Node
## The Alchemy Toad on the framework (docs/bestiary/alchemy_toad.md 9; scripts/creatures/bestiary/alchemy_toad.gd), in the real trial
## room (Courtyard, Jolt, the director's impact path):
## - test_toad_swallow: a water bolt then a fire bolt into the open mouth: the spit is subject fire, payload water, power x1.15; the jar
##   is not a mouth (a hit on the glass cracks it, nothing swallowed); time, arcane and psychic are never swallowed; a shut mouth is flesh
## - test_toad_overload: three swallows in the window: the told burst (no interrupt) kills it and throws a wizard at 1 m (knockdown);
##   a time hit between the 2nd and 3rd swallow defuses it
## - test_toad_tongue: the tip's push is 4.8 N s (m v); the tether pulls a standing wizard toward it; a cut while the tongue is out severs it
## - test_toad_slam: the slam's J is the effective-mass rule (99.2 N s at 31 kg, 4.43 m/s, e 0.1)
## - test_toad_moves: it hops, lashes and slams on its own in the trial (the brain runs its moves)

var t


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _room() -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("alchemy_toad"), true)
	d.yard.caster.frame_clock = true
	d.caster.show_placeholder = false
	await _steps(3)
	return d


func _toad(d: CreatureDirector) -> Creature:
	return d.active.front()


## A spell of `school` lands on section `part` of the toad through the director's impact path (SpellHits, then its brain).
func _hit(d: CreatureDirector, a: Creature, part: String, school: String, id: int, power := 0.2) -> void:
	var at := a.part_target(part)
	d.impact(a, school, "bolt", power, at, (at - d.player()).normalized(), "", part, id)


func test_toad_swallow() -> void:
	var d := await _room()
	var a := _toad(d)
	a.stagger = 600.0   # (its AI held: only the rules act)
	a.memory.gape_until = a.age + 60.0
	_hit(d, a, "head", "water", 101)
	_hit(d, a, "head", "fire", 102)
	_hit(d, a, "head", "fire", 102)   # (one spell id counts once)
	var jar: Array = a.memory.jar
	t.eq(jar.map(func(e): return String(e.school)), ["water", "fire"], "a water bolt then a fire bolt into the open mouth fill the jar in order")
	a.brain.target = d.wizard.f
	a.brain.call("_spit")
	var sp: Dictionary = a.memory.get("last_spit", {})
	t.eq([sp.get("school"), sp.get("payload")], ["fire", "water"], "the spit is subject fire, payload water (the grammar's order)")
	t.check(absf((float(sp.get("power", 0.0))) - (0.2 * 1.15)) <= 0.0001, "the spit's power is x1.15 of what it swallowed")
	var n := (a.memory.jar as Array).size()
	_hit(d, a, "head", "time", 201)
	t.eq((a.memory.jar as Array).size(), n - 1, "a time hit is never swallowed: it takes the last layer back")
	_hit(d, a, "head", "earth", 202)
	n = (a.memory.jar as Array).size()
	for s: String in ["arcane", "psychic"]:
		_hit(d, a, "head", s, 210 + n)
	var schools: Array = (a.memory.jar as Array).map(func(e): return String(e.school))
	t.check(not "time" in schools and not "arcane" in schools and not "psychic" in schools and schools.size() == n, "arcane and psychic are never swallowed (%s)" % [schools])
	var glass := int(a._remaining.get("jar", 0)) + int(a._remaining.get("jar_rim", 0))
	_hit(d, a, "jar", "earth", 301, 1.0)
	t.eq((a.memory.jar as Array).size(), n, "a bolt on the jar's glass is not swallowed")
	t.check(int(a._remaining.get("jar", 0)) + int(a._remaining.get("jar_rim", 0)) < glass, "it cracks the jar (glass cells lost)")
	a.memory.gape_until = -1.0
	a.memory.gape = false
	_hit(d, a, "head", "ice", 302)
	t.eq((a.memory.jar as Array).size(), n, "a bolt at the shut mouth hits flesh, nothing is swallowed")
	d.yard.queue_free()


func test_toad_overload() -> void:
	var d := await _room()
	var a := _toad(d)
	a.stagger = 600.0
	# the toad 1.0 m from the wizard, facing him
	var w := d.wizard.f
	var to := w.torso.global_position + Vector3(1.0, 0.0, 0.0)
	a.set_pose(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(to.x, a.pos().y, to.z)))
	await _steps(2)
	a.memory.gape_until = a.age + 60.0
	_hit(d, a, "head", "water", 11)
	_hit(d, a, "head", "earth", 12)
	t.check(float(a.brain.get("overload_t")) < 0.0, "two swallows: no overload yet")
	_hit(d, a, "head", "fire", 13)
	t.check(float(a.brain.get("overload_t")) >= 0.0 and bool(a.memory.get("no_interrupt", false)), "the third swallow in the window starts the overload; it cannot be interrupted")
	a.stagger = 0.0
	Knockback.current.record.clear()
	await _steps(int(0.75 * 120))
	t.check(a.alive, "the 0.8 s tell is still running at 0.75 s")
	await _steps(int(0.15 * 120))
	t.check(not a.alive and String(a.memory.get("died", "")) == "overload", "the jar bursts after the tell (died: %s)" % a.memory.get("died", ""))
	var best := 0.0
	for r: Dictionary in Knockback.current.record:
		if r.get("f") == w:
			best = maxf(best, float(r.dv))
	t.check(best >= 2.5, "a wizard about a metre off is knocked down (dv %.2f m/s >= 2.5)" % best)
	t.eq((a.memory.get("mixture", []) as Array).size(), 3, "the burst carries its three layers")
	d.yard.queue_free()

	var d2 := await _room()
	var b := _toad(d2)
	b.stagger = 600.0
	b.memory.gape_until = b.age + 60.0
	_hit(d2, b, "head", "water", 21)
	_hit(d2, b, "head", "earth", 22)
	_hit(d2, b, "head", "time", 23)
	_hit(d2, b, "head", "fire", 24)
	t.check(float(b.brain.get("overload_t")) < 0.0, "a time hit between the 2nd and 3rd swallow defuses it")
	d2.yard.queue_free()


func test_toad_tongue() -> void:
	var d := await _room()
	var a := _toad(d)
	t.check(absf((float(a.moves.list.tongue_lash.hit.J_Ns)) - (0.4 * 12.0)) <= 0.001, "the tongue's tip push is 0.4 kg x 12 m/s = 4.8 N s")
	a.stagger = 600.0
	var w := d.wizard.f
	var p0 := w.torso.global_position
	a.brain.target = w
	a.brain.set("tongue_out", 0.5)
	a.brain.call("on_landed", "tongue_lash", w, w.arm[d.wizard.wand_side()].fore, 4.8)
	for i in 60:
		a.brain.call("_pull", 1.0 / 120.0)
		await get_tree().physics_frame
	var toward := (a.pos() - p0)
	toward.y = 0.0
	var moved := (w.torso.global_position - p0).dot(toward.normalized())
	t.check(moved >= 0.8 and moved <= 2.0, "the tether pulls the standing wizard about 1.4 m toward it (%.2f m in 0.5 s)" % moved)
	a.brain.set("tongue_out", 0.5)
	_hit(d, a, "head", "blades", 31)
	t.check(bool(a.memory.get("no_tongue", false)) and not a.moves.list.has("tongue_lash"), "a cut while the tongue is out severs it: no more lashes")
	d.yard.queue_free()


func test_toad_slam() -> void:
	var d := await _room()
	var a := _toad(d)
	var J := float(a.moves.list.belly_slam.hit.J_Ns)
	t.check(absf((J) - (99.2)) <= 0.5, "the slam's blow is the effective-mass rule: (1 + 0.1) mu 4.43 m/s at 31 kg on 59.3 kg = %.1f N s" % J)
	t.check(a.moves.telegraph_of("belly_slam") >= 0.3, "the slam is telegraphed >= 0.3 s")
	d.yard.queue_free()


func test_toad_moves() -> void:
	var d := await _room()
	var a := _toad(d)
	var p0 := a.pos()
	var seen := {}
	for i in 120 * 8:
		await get_tree().physics_frame
		if not a.alive:
			break
		if not a.moves.cur.is_empty():
			seen[String(a.moves.cur.id)] = true
	t.check(a.pos().distance_to(p0) > 0.5, "it hops on its own (%.2f m)" % a.pos().distance_to(p0))
	t.check(seen.size() >= 1, "its brain runs its moves in the trial (%s)" % [seen.keys()])
	var tracks: Dictionary = a.memory.get("tracks", {})
	t.check(tracks.has("belly_slam") and tracks.has("tongue_lash") and tracks.has("swallow_spit"), "every attack has its pose track")
	d.yard.queue_free()
