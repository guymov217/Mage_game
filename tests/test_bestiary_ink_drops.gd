extends "res://tests/bestiary_small_a_kit.gd"
## Ink drops on the framework (docs/bestiary/ink_drops.md, REACTIONS.md: ink drops): wired brain, tier moves, the leap's coil as a
## 0.45 s tell that lands on the wand, the wave and the drip, a cut that splits it, stagger+ that cancels a coil, a hit that
## breaks a merge, the hop's squash keys.


func _drop(d: CreatureDirector) -> Creature:
	await secs(0.2)
	var a := first(d)
	for b: Creature in d.active.duplicate():
		if b != a:
			d.defeat(b, false)
	a.memory.state = "seek"
	return a


func test_wired_with_its_tiers_and_tells() -> void:
	var d := room("ink_drops")
	var a := await _drop(d)
	t.check(a.brain is InkDropsBrain, "the director wires the ink drop's brain")
	t.eq(a.brain.allowed(), ["leap_splash"], "trials: the leap only")
	var easy := SmallABrain.wire(a, "easy")
	t.eq(easy.allowed(), ["ceiling_drip", "leap_splash"], "easy: leap and drip")
	var hard := SmallABrain.wire(a, "hard")
	t.eq(hard.allowed(), ["ceiling_drip", "ink_wave", "leap_splash"], "hard: all three")
	tells_floor(a)
	t.check(absf(float(a.moves.list.leap_splash.telegraph_s) - 0.45) < 1e-4 and float(a.moves.list.leap_splash.hit.J_Ns) > 7.0,
		"a small drop's coil is the design's 0.45 s and its splash J 7.2 (got %.2f s, J %.2f)" % [a.moves.list.leap_splash.telegraph_s, a.moves.list.leap_splash.hit.J_Ns])
	d.yard.queue_free()


func test_the_coil_is_a_tell_then_the_leap_flies_at_the_hand() -> void:
	var d := room("ink_drops")
	var a := await _drop(d)
	SmallABrain.wire(a, "normal")
	place(d, a, 2.2)
	var r := await run_move(a, "leap_splash", 4.0)
	t.check(r.started and r.tell_s >= 0.3 - 1e-3, "the coil reads for 0.3 s+ before the leap (%.2f s)" % r.tell_s)
	var gone := not is_instance_valid(a) or not a.alive
	t.check("active" in r.phases and ("recover" in r.phases or gone), "the leap flies and it recovers (or it is spent on the wand)")
	t.check(gone or d.has_effect("ink") or not r.hits.is_empty() or int(a.memory.get("misses", 0)) > 0,
		"the leap meets the wand (ink on it), a part of the wizard, or splashes where it lands")
	d.yard.queue_free()


func test_a_stagger_cancels_the_coil() -> void:
	var d := room("ink_drops")
	var a := await _drop(d)
	place(d, a, 2.2)
	var b: InkDropsBrain = a.brain
	t.check(begin(a, "leap_splash"), "the coil starts")
	await steps(3)
	a.brain.on_knock({"tier": KnockbackModel.STAGGER, "school": "earth"})
	await steps(2)
	var cancelled := false
	for e: Dictionary in a.moves.trail:
		cancelled = cancelled or (String(e.phase) == "interrupted" and String(e.id) == "leap_splash")
	t.check(cancelled and String(a.memory.state) != "coil", "a stagger cancels the coil (it does not leap)")
	d.yard.queue_free()


func test_a_cut_splits_a_great_drop_in_two() -> void:
	var d := room("ink_drops")
	var a := await _drop(d)
	CreatureDirector.Chapter._ink_size(a, 4)
	var before := d.active.size()
	blow(d, a, "blades", 2.0, "cut")
	await steps(3)
	t.check(has_event(a.brain, "cut_split"), "the cut is read as a split")
	var units := 0
	for b: Creature in d.active:
		units += int(b.memory.get("units", 0))
	t.eq(d.active.size(), before + 1, "a great drop parts into two drops")
	t.eq(units, 4, "the two hold all its ink (4 units)")
	d.yard.queue_free()


func test_a_hit_breaks_a_merge_and_stuns_both() -> void:
	var d := room("ink_drops")
	await secs(0.2)
	var a: Creature = d.active[0]
	var b: Creature = d.active[1] if d.active.size() > 1 else d.spawn("ink_drops", a.pos() + Vector3.RIGHT * 0.3)
	b.stagger = 0.0
	b.set_pose(Transform3D(Basis(), a.pos() + Vector3.RIGHT * 0.3))
	CreatureDirector.Chapter._gather(a, b)
	blow(d, a, "air", 1.0)
	await steps(3)
	t.check(has_event(a.brain, "merge_broken"), "the hit breaks the merge")
	t.eq([String(a.memory.state), String(b.memory.state)], ["regather", "regather"], "both drops are stunned (regather)")
	d.yard.queue_free()


func test_wave_and_hop_squash() -> void:
	var d := room("ink_drops")
	var a := await _drop(d)
	var b: InkDropsBrain = SmallABrain.wire(a, "hard")
	CreatureDirector.Chapter._ink_size(a, 4)
	place(d, a, 2.0)
	b.target = b.wiz()
	b.acquired()
	b.seen_at = -99.0   # (its read delay passed)
	t.eq(b.pick_move(), "ink_wave", "a great drop (4 units) at a still wizard in view within 3 m sends the wave")
	var r := await run_move(a, "ink_wave", 4.0)
	t.check(r.tell_s >= 0.6 * float(b.tier.telegraph_k) - 1e-3, "the wave's flatten reads (%.2f s)" % r.tell_s)
	t.check(not r.hits.is_empty() and absf(float(r.hits[0].J) - 7.68 * float(b.tier.damage_k)) < 0.05, "the slide lands on him with J 7.68 x the tier")
	b.hop_t = 0.0
	b._hop_shape(0.001)
	var k0: float = (a.memory.shape_k.stretch as Vector3).y
	for i in 30:
		b._hop_shape(0.01)
	var k1: float = (a.memory.shape_k.stretch as Vector3).y if a.memory.has("shape_k") else 1.0
	t.check(k0 < 0.8 and k1 < 0.8, "the hop squashes to 0.75 before take-off and lands on 0.7 (%.2f, %.2f)" % [k0, k1])
	d.yard.queue_free()
