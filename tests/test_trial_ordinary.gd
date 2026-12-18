extends Node
## Counterplay in the ordinary academy encounters. Exercise the trial pipeline
## and actual voxel impacts. Each trial has its own courtyard and physics clock.
var t


func _open(key: String) -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of(key), true)
	for i in 3:
		await get_tree().physics_frame
	t.eq(d.active.front().cid, key, "room opens on its own creature")
	return d


func _won(d: CreatureDirector) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.check(d.active.is_empty() and d.finished and d.victory, "the counter clears the encounter")
	Physique.forced = ""


func test_moths_interrupt_a_long_stroke_not_a_short_one() -> void:
	var d := await _open("glyph_moth")
	d.yard.caster.begin(d.yard.caster.wand_hand())
	for i in 90:
		await get_tree().physics_frame
	t.check(d.drawing(), "a short stroke is still safe")
	for i in 45:
		await get_tree().physics_frame
	t.check(not d.drawing(), "a moth consumes a line longer than a second")
	for a: Creature in d.active.duplicate():
		d.impact(a, "air", "burst", 1.0, a.pos(), Vector3.RIGHT)
	await _won(d)


func test_echo_distinguishes_deliberate_and_forced_cancellation() -> void:
	var d := await _open("wandering_echo")
	d.yard.caster.begin(d.yard.caster.wand_hand())
	d.cancel()
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.eq(d.active.size(), 1, "an interrupted stroke is not a deliberate cancellation")
	d.yard.caster.begin(d.yard.caster.wand_hand())
	d.yard.caster.cancel("button")
	await _won(d)


func test_leech_latches_drains_and_is_crushed_by_ward() -> void:
	var d := await _open("mana_leech")
	var a := d.active[0]
	a.torso.global_position = d.wizard.f.hand_world(d.wizard.wand_side())
	a.memory.leap_until = a.age + 0.5
	var mana := d.caster.pool.mana
	CreatureDirector.Ordinary.tick(a, 0.1)
	t.check(a.memory.attached and d.has_effect("leech"), "the landing interferes with accuracy")
	t.check(is_equal_approx(mana - d.caster.pool.mana, 0.3), "the leech takes three mana per second")
	d.guard_button = MOUSE_BUTTON_RIGHT
	await _won(d)


func test_snake_splits_then_water_counters_fire_at_both_heads() -> void:
	var d := await _open("rune_snake")
	var first := d.active[0]
	d.impact(first, "water", "bolt", 1.0, first.pos(), Vector3.RIGHT)
	t.eq(d.active.size(), 2, "hitting the middle divides the chain")
	for a: Creature in d.active.duplicate():
		d.impact(a, "water", "bolt", 1.0, a.pos() + Vector3.UP * 0.7, Vector3.RIGHT)
	await _won(d)


func test_toad_needs_three_spells_not_three_pulses() -> void:
	var d := await _open("alchemy_toad")
	var a := d.active[0]
	for i in 3:
		d.impact(a, "water", "beam", 0.15, a.pos(), Vector3.RIGHT)
	t.eq(a.memory.meals.size(), 1, "a continuous beam only fills one third")
	for i in 2:
		d.impact(a, "earth", "bolt", 1.0, a.pos(), Vector3.RIGHT)
	await _won(d)


func test_shard_reflects_light_and_disintegrates_in_sound() -> void:
	var d := await _open("mirror_shard")
	var a := d.active[0]
	d.impact(a, "light", "beam", 1.0, a.pos(), Vector3.RIGHT)
	t.check(a.memory.stored == "light" and a.telegraph >= 0.3, "the reflected beam gives warning")
	d.impact(a, "sound", "burst", 1.0, a.pos(), Vector3.RIGHT)
	await _won(d)


func test_root_lurker_can_be_severed_by_a_bolt() -> void:
	var d := await _open("root_lurker")
	var a := d.active[0]
	d.impact(a, "water", "burst", 1.0, a.pos(), Vector3.RIGHT)
	t.check(a.alive and a.lost_fraction() > 0.0, "a splash still chips matter")
	d.impact(a, "water", "bolt", 1.0, a.pos(), Vector3.RIGHT)
	await _won(d)


func test_bell_ice_stops_the_chime_and_opens_a_window() -> void:
	var d := await _open("living_bell")
	var a := d.active[0]
	t.check(is_equal_approx(a.next_attack + float(a.cfg.windup), 4.0), "first chime at four seconds")
	d.warn(a)
	d.impact(a, "ice", "bolt", 1.0, a.pos(), Vector3.RIGHT)
	t.check(a.alive and a.telegraph == 0.0 and a.stagger > 0.0, "the frozen clapper cannot swing")
	d.impact(a, "earth", "bolt", 1.0, a.pos(), Vector3.RIGHT)
	await _won(d)


func test_light_ends_the_lantern_eater_blackout() -> void:
	var d := await _open("lantern_eater")
	var a := d.active[0]
	CreatureDirector.Ordinary.fire(a)
	t.check(d.has_effect("dark"), "the lamps go out")
	d.impact(a, "light", "bolt", 1.0, a.pos(), Vector3.RIGHT)
	t.check(not d.has_effect("dark") and a.stagger > 0.0, "light exposes the shadow")
	d.impact(a, "fire", "bolt", 1.0, a.pos(), Vector3.RIGHT)
	await _won(d)


func test_arcane_breaks_the_orbit() -> void:
	var d := await _open("star_grain")
	var a := d.active[0]
	CreatureDirector.Ordinary.fire(a)
	t.check(d.has_effect("gravity"), "the orbit can deflect shots")
	d.impact(a, "arcane", "bolt", 1.0, a.pos(), Vector3.RIGHT)
	t.check(not d.has_effect("gravity"), "the gravity field disintegrates")
	await _won(d)
