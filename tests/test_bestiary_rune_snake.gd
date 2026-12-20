extends "res://tests/bestiary_small_a_kit.gd"
## Rune snake on the framework (docs/bestiary/rune_snake.md): wired brain, tier moves, link_cast from the next lit stone, the
## head bite (J 16.8 x tier), the tail sweep (J 32), the litany's three casts, school statuses, deterministic replays.


func _snake(d: CreatureDirector) -> Creature:
	await secs(0.3)
	return first(d)


func test_wired_with_its_tiers_and_tells() -> void:
	var d := room("rune_snake")
	var a := await _snake(d)
	t.check(a.brain is RuneSnakeBrain, "the director wires the snake's brain")
	t.eq(a.brain.allowed(), ["head_bite", "link_cast"], "trials: link_cast, bite")
	t.eq(SmallABrain.wire(a, "easy").allowed(), ["head_bite", "link_cast", "tail_sweep"], "easy: + sweep")
	t.eq(SmallABrain.wire(a, "normal").allowed().size(), 4, "normal: all four")
	tells_floor(a)
	d.yard.queue_free()


func test_link_cast_casts_the_next_stone() -> void:
	var d := room("rune_snake")
	var a := await _snake(d)
	place(d, a, 5.0)
	var link := int(a.memory.link)
	var r := await run_move(a, "link_cast", 3.0)
	t.check(r.tell_s >= 0.55 - 1e-3, "the stone lifts and glows first (%.2f s)" % r.tell_s)
	t.check(has_event(a.brain, "cast:" + RuneSnakeBrain.LINKS[link]), "it casts its %s stone" % RuneSnakeBrain.LINKS[link])
	t.check(int(a.memory.link) != link, "and the next stone is lit")
	d.yard.queue_free()


func test_bite_and_sweep_land() -> void:
	var d := room("rune_snake")
	var a := await _snake(d)
	var b: RuneSnakeBrain = SmallABrain.wire(a, "normal")
	place(d, a, 1.1)
	var r := await run_move(a, "head_bite", 3.0)
	t.check(r.tell_s >= 0.4 - 1e-3, "it rears, jaw open (%.2f s)" % r.tell_s)
	t.check(not r.hits.is_empty() and absf(float(r.hits[0].J) - 16.8 * float(b.tier.damage_k)) < 0.05, "the bite lands J 16.8 x tier")
	place(d, a, 1.0)
	r = await run_move(a, "tail_sweep", 3.0)
	t.check(r.tell_s >= 0.45 - 1e-3, "the rear coils first (%.2f s)" % r.tell_s)
	t.check(r.hits.is_empty() or absf(float(r.hits[0].J) - 32.0 * float(b.tier.damage_k)) < 0.05, "a sweep that lands is J 32 x tier")
	d.yard.queue_free()


func test_litany_and_statuses() -> void:
	var d := room("rune_snake")
	var a := await _snake(d)
	var b: RuneSnakeBrain = SmallABrain.wire(a, "normal")
	place(d, a, 6.0)
	hold_moves(a)
	b.events.clear()
	await run_move(a, "litany", 4.0)
	hold_moves(a)
	var casts := 0
	for e: Dictionary in b.events:
		casts += 1 if String(e.what).begins_with("cast:") else 0
	t.eq(casts, 3, "the litany casts three stones 0.3 s apart")
	b.on_knock({"tier": KnockbackModel.ROCK, "school": "ice"})
	t.check(b.until("frozen") and b.pick_move() == "", "ice freezes the chain: no moves")
	b.on_knock({"tier": KnockbackModel.ROCK, "school": "psychic"})
	t.check(b.until("confused"), "psychic confuses it")
	d.yard.queue_free()


func test_deterministic() -> void:
	var out := []
	for run in 2:
		var d := room("rune_snake")
		var a := await _snake(d)
		place(d, a, 4.0)
		await secs(3.0)
		out.append([a.brain.events.map(func(e): return [e.what, e.at]), snappedf(a.pos().x, 0.1), snappedf(a.pos().z, 0.1)])
		d.yard.queue_free()
		await steps(2)
	t.eq(out[0], out[1], "the same room runs the same way twice (its decisions and times; its place to 0.1 m)")
