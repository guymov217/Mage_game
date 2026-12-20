extends "res://tests/bestiary_small_a_kit.gd"
## Mirror shard on the framework (docs/bestiary/mirror_shard.md): wired brain, tier moves, pivot steps, the splinter spray (three
## glass splinters, six in all), the edge rake's cut (J 18.66 x tier) within 1.5 m, its puzzle's reflection counted down by the
## brain, frost slowing its pivots, a stagger cancelling a tell.


func _shard(d: CreatureDirector) -> Creature:
	await secs(0.3)
	return first(d)


func test_wired_with_its_tiers_and_tells() -> void:
	var d := room("mirror_shard")
	var a := await _shard(d)
	t.check(a.brain is MirrorShardBrain, "the director wires the shard's brain")
	t.eq(a.brain.allowed(), ["splinter_spray"], "trials: spray (and its puzzle's reflection)")
	t.eq(SmallABrain.wire(a, "easy").allowed(), ["edge_rake", "splinter_spray"], "easy: + rake")
	t.eq(SmallABrain.wire(a, "normal").allowed(), ["edge_rake", "glint_flash", "splinter_spray"], "normal: all")
	tells_floor(a)
	d.yard.queue_free()


func test_it_moves_by_pivot_steps() -> void:
	var d := room("mirror_shard")
	var a := await _shard(d)
	place(d, a, 4.0)
	var from := a.pos()
	await secs(2.5)
	var stepped := false
	for h: Dictionary in a.brain.history:
		stepped = stepped or String(h.to) == "pivot_step"
	t.check(stepped, "it pivots (pivot_step)")
	t.check(Vector2(a.pos().x - from.x, a.pos().z - from.z).length() > 0.3, "and gets somewhere (%.2f m)" % Vector2(a.pos().x - from.x, a.pos().z - from.z).length())
	d.yard.queue_free()


func test_splinter_spray_and_edge_rake() -> void:
	var d := room("mirror_shard")
	var a := await _shard(d)
	var b: MirrorShardBrain = SmallABrain.wire(a, "normal")
	place(d, a, 3.0)
	var r := await run_move(a, "splinter_spray", 3.0)
	t.check(r.tell_s >= 0.45 - 1e-3, "it rears back, splinters lift (%.2f s)" % r.tell_s)
	t.eq(b.ammo, 3, "three of its six splinters fly")
	place(d, a, 1.0)
	r = await run_move(a, "edge_rake", 3.0)
	t.check(r.tell_s >= 0.35 - 1e-3, "edges out first (%.2f s)" % r.tell_s)
	t.check(not r.hits.is_empty() and absf(float(r.hits[0].J) - 18.66 * float(b.tier.damage_k)) < 0.05,
		"the spinning lunge cuts him: J 18.66 x the tier (%s)" % [r.hits.map(func(h): return snappedf(float(h.J), 0.01))])
	d.yard.queue_free()


func test_its_reflection_is_counted_down_and_fired() -> void:
	var d := room("mirror_shard")
	var a := await _shard(d)
	place(d, a, 5.0)
	hold_moves(a)
	a.memory.stored = "light"
	a.memory.strength = 1.0
	a.memory.payload = ""
	a.memory.facet = "blue"
	a.memory.reflection = null
	a.telegraph = 0.3
	await secs(0.5)
	t.check(has_event(a.brain, "legacy_fire") and not a.memory.has("stored"), "the stored light is sent back when its align runs out")
	d.yard.queue_free()


func test_frost_and_stagger() -> void:
	var d := room("mirror_shard")
	var a := await _shard(d)
	var b: MirrorShardBrain = SmallABrain.wire(a, "normal")
	b.on_knock({"tier": KnockbackModel.ROCK, "school": "ice"})
	t.check(b.until("frosted"), "frost slows it (frosted)")
	place(d, a, 1.0)
	begin(a, "edge_rake")
	await steps(2)
	b.on_knock({"tier": KnockbackModel.STAGGER, "school": "earth"})
	t.check(not a.moves.busy() and has_event(b, "cancelled"), "stagger+ cancels its tell")
	d.yard.queue_free()
