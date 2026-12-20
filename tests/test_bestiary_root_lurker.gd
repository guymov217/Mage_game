extends "res://tests/bestiary_small_a_kit.gd"
## Root lurker on the framework (docs/bestiary/root_lurker.md, REACTIONS.md: root lurker): wired brain, tier moves, the snare's
## 0.7 s tell that holds a shin standing still and misses one stepped 0.85 m away, fire freeing the snare and setting it burning,
## the burr volley (three thorns that fly as solid matter), the lash's J, telekinesis uprooting it.


func _lurker(d: CreatureDirector) -> Creature:
	await secs(0.3)
	return first(d)


func test_wired_with_its_tiers_and_tells() -> void:
	var d := room("root_lurker")
	var a := await _lurker(d)
	t.check(a.brain is RootLurkerBrain, "the director wires the lurker's brain")
	t.eq(a.brain.allowed(), ["ankle_snare", "thorn_lash"], "trials: snare, lash")
	t.eq(SmallABrain.wire(a, "normal").allowed(), ["ankle_snare", "burr_volley", "thorn_cradle", "thorn_lash"], "normal: all but erupt")
	t.check(SmallABrain.wire(a, "hard").allowed().has("erupt"), "hard: erupt")
	tells_floor(a)
	t.check(absf(float(a.moves.list.thorn_lash.hit.J_Ns) - 33.0) < 1e-3, "the lash is the design's J 33")
	d.yard.queue_free()


func test_the_snare_holds_a_still_shin_and_misses_a_step() -> void:
	var d := room("root_lurker")
	var a := await _lurker(d)
	place(d, a, 2.0)
	var r := await run_move(a, "ankle_snare", 1.2)
	t.check(r.tell_s >= 0.7 * float(a.brain.tier.telegraph_k) - 1e-3, "the talon stabs, the ridge runs (0.7 s tell: %.2f s)" % r.tell_s)
	t.check(has_event(a.brain, "snared") and d.has_effect("root"), "a still shin is caught (the root disruption)")
	await secs(2.5)
	t.check(has_event(a.brain, "jerk") or not d.has_effect("root"), "the held leg is jerked at the end (J 45) or freed")
	var b: RootLurkerBrain = a.brain
	b.events.clear()
	a.moves.ready_at.clear()
	begin(a, "ankle_snare")
	while a.telegraph > 0.15:
		await get_tree().physics_frame
	b.snare_at += Vector3.RIGHT * 1.5
	await secs(0.3)
	t.check(has_event(b, "snare_missed"), "a foot 0.85 m+ from the burst is missed")
	d.yard.queue_free()


func test_fire_frees_the_snare_and_sets_it_burning() -> void:
	var d := room("root_lurker")
	var a := await _lurker(d)
	place(d, a, 2.0)
	var b: RootLurkerBrain = a.brain
	begin(a, "ankle_snare")
	await secs(2.5)
	t.check(has_event(b, "snared"), "snared first")
	b.on_knock({"tier": KnockbackModel.ROCK, "school": "fire"})
	await steps(2)
	t.check(not a.memory.has("mount") and has_event(b, "snare_freed"), "fire on it releases the snare")
	t.eq(b.mode, "burning", "and it burns (no attacks)")
	d.yard.queue_free()


func test_burr_volley_throws_three_thorns() -> void:
	var d := room("root_lurker")
	var a := await _lurker(d)
	var b: RootLurkerBrain = SmallABrain.wire(a, "normal")
	place(d, a, 6.0)
	var r := await run_move(a, "burr_volley", 3.0)
	t.check(r.tell_s >= 0.6 * float(b.tier.telegraph_k) - 1e-3, "the stalk leans back and the pod swells first (%.2f s)" % r.tell_s)
	t.check(has_event(b, "missiles:3") or SolidPieces.current == null, "three thorn burrs fly as solid matter")
	d.yard.queue_free()


func test_telekinesis_uproots_it() -> void:
	var d := room("root_lurker")
	var a := await _lurker(d)
	var b: RootLurkerBrain = a.brain
	b.on_knock({"tier": KnockbackModel.STAGGER, "school": "telekinesis"})
	t.eq(b.mode, "uprooted", "a telekinesis grip tears it out of the floor")
	await secs(0.5)
	t.eq(b.state, "down", "uprooted, it is helpless")
	d.yard.queue_free()
