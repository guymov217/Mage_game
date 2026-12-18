extends Node
## The real CasterInput -> Caster -> CreatureDirector path, in a Jolt trial.
## Hold the toad's hopping AI still so tests measure the wand and the scene.

var t


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _room() -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("alchemy_toad"), true)
	d.yard.caster.frame_clock = true
	d.caster.show_placeholder = false
	d.active.front().stagger = 12.0
	return d


func _draw(d: CreatureDirector, glyph: String, ending: String, aim: Vector3) -> void:
	var input := d.yard.caster
	var synth := StrokeSynth.new(hash(glyph + ending) & 0xffff)
	var drawn := synth.draw({"symbol": glyph, "ending": ending, "noise": 0.6, "size": 0.25,
			"events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
	var count := d.caster.events.size()
	input.begin(input.wand_hand())
	# Fix only the point on which the crosshair locked. The spell, velocity,
	# cost, flight and contact are produced by the same systems as in play.
	input.lock_point = aim
	d.wizard.aim_point = aim
	for i in range(1, drawn.size()):
		while input.stroke_time() < drawn.times[i]:
			await _steps(1)
		input.pen_to(drawn.points[i])
	while input.stroke_time() < drawn.released_at:
		await _steps(1)
	input.release()
	t.eq(d.caster.events.size(), count + 1, "one cast on release")
	if d.caster.events.size() > count:
		var spec: SpellSpec = d.caster.events.back().spec
		t.eq(spec.form, ending, "recognizer read the drawn ending")
		t.check(not spec.backfire, "clean release")


func test_drawn_bolt_travels_before_one_contact() -> void:
	var d := _room()
	await _steps(45)
	var toad := d.active[0]
	await _draw(d, "M", "bolt", toad.pos())
	await _steps(2)
	t.eq(toad.memory.meals.size(), 0, "the target is still intact at release")
	t.eq(d.history, ["fire"], "the cast was seen by the encounter")
	await _steps(95)
	t.eq(toad.memory.meals.size(), 1, "a single swept bolt reached the creature once")
	t.check(toad.lost_fraction() > 0.0, "the impact removed voxels from the struck body")
	d.yard.queue_free()
	Physique.forced = ""


func test_stone_wall_intercepts_spells_both_ways() -> void:
	var d := _room()
	await _steps(45)
	var toad := d.active[0]
	var at := d.player().lerp(toad.pos(), 0.5)
	at.y = 0.0
	await _draw(d, "square", "wall", at)
	await _steps(4)
	var panels := []
	for part in Breakable.all:
		if is_instance_valid(part) and part.model == "sp_wall_stone" and d.projectiles.is_ancestor_of(part):
			panels.append(part)
	t.check(not panels.is_empty(), "the drawing erected breakable stone panels")
	d.shoot(toad, "fire", d.player())
	await _steps(72)
	t.check(panels.any(func(b): return not is_instance_valid(b) or b.hp < b.hp_max), "the return shot chipped the wall")
	await _draw(d, "M", "bolt", toad.pos())
	await _steps(95)
	t.eq(toad.memory.meals.size(), 0, "outbound fire cannot pass the wall")
	d.projectiles.clear()
	await _steps(3)
	t.check(panels.all(func(b): return not is_instance_valid(b)), "clearing a trial removes all spell cover")
	d.yard.queue_free()
	Physique.forced = ""
