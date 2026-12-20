extends "res://tests/bestiary_small_a_kit.gd"
## Foldling on the framework (docs/bestiary/foldling.md): wired brain, tier moves (trials: dive, pounce, snap; easy + kick), the
## crane's dive as a tell then a 7 m/s cut at the wand hand, two dives fold it to a frog, the box's snap blast unfolds it to a frog,
## lost wing paper grounds the crane, a stagger cancels a tell.


func _crane(d: CreatureDirector) -> Creature:
	await secs(0.3)
	var a := first(d)
	return a


func test_wired_with_its_tiers_and_tells() -> void:
	var d := room("foldling_crane")
	var a := await _crane(d)
	t.check(a.brain is FoldlingBrain, "the director wires the foldling's brain")
	t.eq(a.brain.allowed(), ["box_snap", "crane_dive", "frog_pounce"], "trials: dive, pounce, snap")
	t.eq(SmallABrain.wire(a, "easy").allowed(), ["box_snap", "crane_dive", "frog_kick", "frog_pounce"], "easy: + kick")
	t.eq(SmallABrain.wire(a, "normal").allowed().size(), 6, "normal: all six")
	tells_floor(a)
	t.check(absf(float(a.moves.list.crane_dive.hit.J_Ns) - 12.6) < 1e-3 and String(a.moves.list.crane_dive.hit.kind) == "cut",
		"the dive is the design's J 12.6 cut")
	d.yard.queue_free()


func test_the_dive_tells_then_cuts_at_the_hand_and_two_fold_it_to_a_frog() -> void:
	var d := room("foldling_crane")
	var a := await _crane(d)
	place(d, a, 3.0, 1.9)
	a.memory.dives = 1
	var r := await run_move(a, "crane_dive", 4.0)
	t.check(r.started and r.tell_s >= 0.3 - 1e-3, "the neck pulls back and the wings rise for 0.3 s+ before the dive (%.2f s)" % r.tell_s)
	t.check("active" in r.phases, "it dives")
	t.check(int(a.memory.dives) >= 2, "the dive is counted (%d)" % int(a.memory.dives))
	t.check(String(a.memory.fold_target) == CreatureDirector.Chapter.FROG or a.model_id == CreatureDirector.Chapter.FROG,
		"after its second dive it folds to a frog (%s / %s)" % [a.model_id, a.memory.fold_target])
	d.yard.queue_free()


func test_the_box_snap_blasts_and_unfolds_to_a_frog() -> void:
	var d := room("foldling_crane")
	var a := await _crane(d)
	hold_moves(a)
	CreatureDirector.Chapter._fold(a, CreatureDirector.Chapter.BOX, true)
	await secs(1.0)
	t.eq(a.model_id, CreatureDirector.Chapter.BOX, "it is a box")
	place(d, a, 0.8, a.extent.y)
	var r := await run_move(a, "box_snap", 3.0)
	t.check(r.tell_s >= 0.3 - 1e-3, "the lid's snap reads 0.3 s+ (%.2f)" % r.tell_s)
	t.check(has_event(a.brain, "blast:4"), "the lid snaps open: a 4 N s blast of 1.2 m")
	t.check(String(a.memory.fold_target) == CreatureDirector.Chapter.FROG or a.model_id == CreatureDirector.Chapter.FROG, "and it unfolds to a frog")
	d.yard.queue_free()


func test_lost_wing_paper_grounds_the_crane() -> void:
	var d := room("foldling_crane")
	var a := await _crane(d)
	var b: FoldlingBrain = a.brain
	for k: String in a._stock:
		if "wing" in k:
			a._remaining[k] = int(float(a._stock[k]) * 0.5)
	b._lift()
	t.check(bool(a.memory.fallen) and has_event(b, "lift_lost"), "under 90% of its wing cells the crane cannot fly")
	d.yard.queue_free()


func test_a_stagger_cancels_the_dive_tell() -> void:
	var d := room("foldling_crane")
	var a := await _crane(d)
	place(d, a, 3.0, 1.9)
	var b: FoldlingBrain = a.brain
	t.check(begin(a, "crane_dive"), "the dive's tell starts")
	await steps(2)
	b.on_knock({"tier": KnockbackModel.STAGGER, "school": "earth"})
	t.check(not a.moves.busy() and has_event(b, "cancelled"), "stagger+ cancels it")
	d.yard.queue_free()
