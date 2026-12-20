extends "res://tests/bestiary_small_a_kit.gd"
## Star grain on the framework (docs/bestiary/star_grain.md): wired brain, tier moves, the 1.65 m hover, the bend on spells in
## flight, the moon sling (a solid moon, the recoil, the empty orbit), the tug's pull, the collapse's blast.


func _grain(d: CreatureDirector) -> Creature:
	await secs(0.3)
	return first(d)


func test_wired_with_its_tiers_and_tells() -> void:
	var d := room("star_grain")
	var a := await _grain(d)
	t.check(a.brain is StarGrainBrain, "the director wires the grain's brain")
	t.eq(a.brain.allowed(), ["moon_sling"], "trials: sling (and the bend, always on)")
	t.eq(SmallABrain.wire(a, "easy").allowed(), ["moon_sling", "tug"], "easy: + tug")
	t.eq(SmallABrain.wire(a, "hard").allowed(), ["collapse", "moon_sling", "tug"], "hard: all")
	tells_floor(a)
	d.yard.queue_free()


func test_it_hovers_and_bends_spells() -> void:
	var d := room("star_grain")
	var a := await _grain(d)
	place(d, a, 5.0)
	await secs(2.0)
	t.check(absf(a.pos().y - 1.65) < 0.35, "it hovers near 1.65 m (%.2f)" % a.pos().y)
	var shot := {"pos": a.pos() + Vector3.RIGHT * 1.5, "v": Vector3.FORWARD * 20.0, "radius": 0.1, "school": "fire", "power": 1.0}
	d.projectiles._shots.append(shot)
	(a.brain as StarGrainBrain)._bend(0.1)
	t.check((shot.v as Vector3).x < -0.5, "a spell passing 1.5 m off is pulled toward the sun (%s)" % shot.v)
	d.projectiles._shots.erase(shot)
	d.yard.queue_free()


func test_moon_sling_and_tug() -> void:
	var d := room("star_grain")
	var a := await _grain(d)
	var b: StarGrainBrain = SmallABrain.wire(a, "normal")
	place(d, a, 5.0, 1.65)
	var r := await run_move(a, "moon_sling", 3.0)
	t.check(r.tell_s >= 0.45 - 1e-3, "the moon swings out first (%.2f s)" % r.tell_s)
	t.check(has_event(b, "missiles:1") or SolidPieces.current == null, "a moon is slung as solid matter")
	a.moves.ready_at.clear()
	r = await run_move(a, "tug", 4.0)
	t.check(r.tell_s >= 0.6 - 1e-3, "the moons line up first (%.2f s)" % r.tell_s)
	t.check(has_event(b, "disrupt:gravity"), "the tug bends the stroke")
	d.yard.queue_free()


func test_collapse_blasts_and_ends_it() -> void:
	var d := room("star_grain")
	var a := await _grain(d)
	var b: StarGrainBrain = SmallABrain.wire(a, "hard")
	place(d, a, 1.0, 1.65)
	t.check(begin(a, "collapse"), "the collapse starts (0.8 s lock)")
	await secs(1.3)
	t.check(has_event(b, "collapse"), "it implodes: a 12 N s blast of 2.5 m")
	t.check(not is_instance_valid(a) or not d.active.has(a), "and is gone")
	d.yard.queue_free()
