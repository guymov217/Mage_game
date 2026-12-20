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
	# (the framework moths: docs/bestiary/glyph_moth.md; the bite comes at the tier's bite_at_s of one unbroken line, on the physics clock)
	var d := await _open("glyph_moth")
	var ci = d.yard.caster
	ci.frame_clock = true
	for i in 120:
		await get_tree().physics_frame   # (they reach the wand hand)
	ci.begin(ci.wand_hand())
	ci.pen_to(Vector2(700, 450))
	for i in 90:
		ci.pen_to(ci.pen + Vector2(1.5, 0.5))
		await get_tree().physics_frame
	t.check(d.drawing(), "a short stroke is still safe")
	for i in 75:
		if not d.drawing():
			break
		ci.pen_to(ci.pen + Vector2(1.5, 0.5))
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
	# (the framework leech: docs/bestiary/mana_leech.md; pinned where its leap lands, it drains the tier's drain_per_s)
	var d := await _open("mana_leech")
	d.yard.caster.frame_clock = true
	var a := d.active[0]
	var fore: VoxelPart = d.wizard.f.arm[d.wizard.wand_side()].fore
	a.set_pose(Transform3D(Basis.IDENTITY, fore.global_position + Vector3.UP * 0.06))
	await get_tree().physics_frame
	a.brain.call("on_landed", "leap_latch", d.wizard.f, fore, 3.4)
	await get_tree().physics_frame
	t.check(a.memory.attached and d.has_effect("leech"), "the landing interferes with accuracy")
	var mana := d.caster.pool.mana
	for i in 120:
		await get_tree().physics_frame
	t.check(absf(mana - d.caster.pool.mana - 3.0) <= 0.35, "the leech takes three mana per second (%.2f)" % (mana - d.caster.pool.mana))
	d.guard_button = MOUSE_BUTTON_RIGHT
	for i in 6:
		await get_tree().physics_frame
	await _won(d)


func test_fire_cast_burns_off_a_leech_on_the_wand_hand() -> void:
	var d := await _open("mana_leech")
	var a := d.active[0]
	var fore: VoxelPart = d.wizard.f.arm[d.wizard.wand_side()].fore
	a.set_pose(Transform3D(Basis.IDENTITY, fore.global_position + Vector3.UP * 0.06))
	await get_tree().physics_frame
	a.brain.call("on_landed", "leap_latch", d.wizard.f, fore, 3.4)
	await get_tree().physics_frame
	t.check(a.memory.attached, "the leech latches onto the wand hand")
	var cells: int = a.visual.cell_count()   # (visual is a Node3D: its CreatureVisual method gives no type to infer)
	a.brain.call("cast", a, "fire", "bolt", 1.0, a.pos() + d.aim() * 6.0, "")
	t.check(not a.memory.attached and not a.memory.has("latch"), "the fire cast in its hand drives it off")
	t.check(not a.alive or a.visual.cell_count() < cells, "the fire takes the leech's voxels")
	for i in 20:
		if not a.alive:
			break
		d.impact(a, "fire", "bolt", 1.0, a.pos(), Vector3.RIGHT)
	await _won(d)


func _hit(a: Creature, part: String, school: String, form := "bolt", power := 0.2, spell_id := 0) -> void:
	var at := a.part_target(part)
	t.eq(a.part_at(at), part, "target is a live voxel of " + part)
	a.director.impact(a, school, form, power, at, Vector3.RIGHT, "", "", spell_id)


func _conserved(d: CreatureDirector, prior: Dictionary, mass: float) -> void:
	var seen := {}
	var kg := 0.0
	var valid := true
	for piece: Creature in d.active:
		kg += piece.total_mass()
		for cell: Vector3i in piece.visual.cells:
			if seen.has(cell) or not prior.has(cell):
				valid = false
			seen[cell] = true
	t.check(valid and seen.size() < prior.size(), "all surviving cells have a unique original source, less the impact crater")
	var expected := mass * seen.size() / prior.size()
	t.check(absf(kg - expected) < 0.02, "mass follows the surviving material")


func test_snake_splits_and_only_the_correct_counter_at_each_head_wins() -> void:
	var d := await _open("rune_snake")
	var first := d.active[0]
	_hit(first, "stone_fire", "water")
	t.check(first.alive and d.active.size() == 1, "the first stone is high but is not the head")
	_hit(first, "head", "earth")
	t.check(first.alive, "the wrong school does not solve the head")
	var cells: Dictionary = first.visual.cells.duplicate()
	var mass := first.total_mass()
	_hit(first, "stone_psychic", "air")
	if not t.eq(d.active.size(), 2, "a middle impact creates two independently jointed halves"):
		return
	_conserved(d, cells, mass)
	var tail := d.active[1]
	t.check(first.active_part("head") and not tail.active_part("head"), "no new jaw grows")
	t.check(not first.active_part("stone_ice") and tail.active_part("stone_ice"), "the tail owns the ice stone")
	t.eq(tail.memory.head, "stone_ice", "ice leads the new half")
	_hit(tail, "stone_ice", "water", "bolt", 0.08)
	t.check(tail.alive, "the leading rune of this half is not fire")
	_hit(tail, "stone_ice", "fire")
	_hit(first, "head", "water")
	await _won(d)


func test_rune_shot_leaves_the_active_stone_and_aims_at_the_warning_mark() -> void:
	var d := await _open("rune_snake")
	var a := d.active[0]
	a.next_attack = a.age
	CreatureDirector.Ordinary.tick(a, 0.01)
	t.check(a.telegraph >= 0.3, "the stone gives a readable warning")
	var mark: Vector3 = a.memory.target
	var origin := a.part_target("stone_fire")
	CreatureDirector.Ordinary.fire(a)
	var shot: Dictionary = d.projectiles._shots.back()
	t.eq(shot.school, "fire", "first engraved school fires first")
	t.check(shot.pos.is_equal_approx(origin), "the actual stone is the source")
	t.check(shot.v.normalized().is_equal_approx(origin.direction_to(mark)), "the warning predicts the path")
	t.eq(a.memory.link, 1, "the next live stone takes its turn")


func test_toad_needs_three_spells_not_three_pulses() -> void:
	# (the framework toad: docs/bestiary/alchemy_toad.md; it swallows what reaches its open mouth, three spells in the window overload it)
	var d := await _open("alchemy_toad")
	var a := d.active[0]
	_toad_hold(a)
	a.memory.gape = true
	for i in 3:
		d.impact(a, "water", "beam", 0.15, a.part_target("head"), Vector3.RIGHT, "", "head")
	t.eq((a.memory.jar as Array).size(), 1, "a continuous beam only fills one third")
	for i in 2:
		d.impact(a, "earth", "bolt", 1.0, a.part_target("head"), Vector3.RIGHT, "", "head", 20 + i)
	await _toad_bursts(a)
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
	_hit(a, "root_fan", "water")
	t.check(a.alive, "a bolt below the stalk cannot cut the stalk")
	_hit(a, "snare", "water")
	await _won(d)


func test_bell_ice_stops_the_chime_and_opens_a_window() -> void:
	# (the framework bell: docs/bestiary/living_bell.md; it rings every half_swings x 1.0 s, ice on the clapper stills it 5 s)
	var d := await _open("living_bell")
	var a := d.active[0]
	var first := -1.0
	for i in 120 * 5:
		await get_tree().physics_frame
		if not (a.memory.rings as Array).is_empty():
			first = float((a.memory.rings as Array).front().at)
			break
	t.check(absf(first - 4.0) <= 0.1, "first chime at four seconds (%.2f)" % first)
	_hit(a, "shell", "ice")
	t.check(float(a.memory.get("clapper_frozen_until", -1.0)) < a.age, "ice on the shell cannot stop the clapper")
	# (the clapper hangs inside the mouth: the spell that reaches it in through the mouth)
	a.director.impact(a, "ice", "bolt", 0.2, a.brain.call("striker"), Vector3.UP, "", "clapper", 0)
	var n := (a.memory.rings as Array).size()
	for i in 120 * 4:
		await get_tree().physics_frame
	t.check(a.alive and (a.memory.rings as Array).size() == n, "the frozen clapper cannot swing (%s)" % str(a.memory.get("died", "alive")))
	a.director.impact(a, "earth", "bolt", 1.0, a.brain.call("striker"), Vector3.UP, "", "clapper", 0)
	t.eq(String(a.memory.get("died", "")), "clapper_shattered", "a blow on the frozen clapper shatters it")
	await _won(d)


func test_light_ends_the_lantern_eater_blackout() -> void:
	# (the framework eater: docs/bestiary/lantern_eater.md; it snuffs the room, a light hit ends its dark and exposes it x1.5)
	var d := await _open("lantern_eater")
	var a := d.active[0]
	for i in 120 * 3:
		if d.has_effect("dark"):
			break
		await get_tree().physics_frame
	t.check(d.has_effect("dark"), "the lamps go out")
	d.impact(a, "light", "bolt", 1.0, a.pos(), Vector3.RIGHT)
	t.check(not d.has_effect("dark") and float(a.memory.get("exposed_until", -1.0)) > a.age, "light exposes the shadow")
	for i in 40:
		if not a.alive:
			break
		d.impact(a, "fire", "bolt", 1.0, a.part_target("heart"), Vector3.RIGHT, "", "heart", 60 + i)
	await _won(d)


func test_arcane_breaks_the_orbit() -> void:
	var d := await _open("star_grain")
	var a := d.active[0]
	CreatureDirector.Ordinary.fire(a)
	t.check(d.has_effect("gravity"), "the orbit can deflect shots")
	d.impact(a, "arcane", "bolt", 1.0, a.pos(), Vector3.RIGHT)
	t.check(not d.has_effect("gravity"), "the gravity field disintegrates")
	await _won(d)


func test_freed_mirror_piece_remains_a_reflector_after_the_core_shatters() -> void:
	var d := await _open("mirror_shard")
	var a := d.active[0]
	var cells: Dictionary = a.visual.cells.duplicate()
	var mass := a.total_mass()
	_hit(a, "east", "water")
	if not t.eq(d.active.size(), 2, "a non-reflected hit frees the struck facet"):
		return
	var shard := d.active[1]
	_conserved(d, cells, mass)
	t.check(shard.active_part("east") and not a.active_part("east"), "the east face moves to the new actor")
	_hit(a, "violet", "earth")
	t.check(shard.alive, "the loose shard survives its parent")
	_hit(shard, "east", "light", "beam", 0.1)
	t.check(shard.telegraph >= 0.3, "the detached face warns before reflecting light")
	CreatureDirector.Ordinary.fire(shard)
	var shot: Dictionary = d.projectiles._shots.back()
	t.eq(shot.school, "light", "the loose piece reflects independently")
	t.check(shot.pos.is_equal_approx(shard.part_target("east")), "reflection starts at the surviving facet")
	_hit(shard, "east", "sound")
	await _won(d)


func test_toad_spits_a_single_mixed_spell_and_ignores_duplicate_releases() -> void:
	var d := await _open("alchemy_toad")
	var a := d.active[0]
	_toad_hold(a)
	a.memory.gape = true
	a.brain.target = d.wizard.f
	d.impact(a, "water", "bolt", 0.1, a.part_target("head"), Vector3.RIGHT, "", "head", 7)
	d.impact(a, "water", "bolt", 0.1, a.part_target("head"), Vector3.RIGHT, "", "head", 7)
	t.eq((a.memory.jar as Array).size(), 1, "copies from the same gesture count once")
	d.impact(a, "fire", "bolt", 0.1, a.part_target("head"), Vector3.RIGHT, "", "head", 9)
	var n0: int = d.projectiles._shots.size()
	a.brain.call("_spit")
	t.eq(d.projectiles._shots.size(), n0 + 1, "one mixed projectile leaves the mouth")
	var shot: Dictionary = d.projectiles._shots.back() if not d.projectiles._shots.is_empty() else {}
	t.eq(String(shot.get("school", "")), "fire", "the last swallowed spell is returned")
	t.eq(String(shot.get("payload", "")), "water", "the layer below it is its payload")
	t.check((shot.get("pos", Vector3.INF) as Vector3).distance_to(a.part_target("head")) < 0.6, "the aim originates at the mouth")
	a.age += 7.0
	d.impact(a, "ice", "bolt", 0.1, a.part_target("head"), Vector3.RIGHT, "", "head", 8)
	t.eq((a.memory.swallows as Array).size(), 1, "old spells leave the overdose window")
	d.impact(a, "earth", "bolt", 0.1, a.part_target("head"), Vector3.RIGHT, "", "head", 10)
	d.impact(a, "metal", "bolt", 0.1, a.part_target("head"), Vector3.RIGHT, "", "head", 11)
	await _toad_bursts(a)
	await _won(d)


## Its own moves held back (only the rules and the overload act).
func _toad_hold(a: Creature) -> void:
	for id: String in a.moves.list:
		a.moves.ready_at[id] = 1e9


## Three swallows in the window: the jar's tell, then the burst (its death).
func _toad_bursts(a: Creature) -> void:
	for i in 120 * 3:
		if not a.alive:
			return
		await get_tree().physics_frame


func test_hand_swap_unhooks_the_physical_leech() -> void:
	var d := await _open("mana_leech")
	var a := d.active[0]
	var pose := a.torso.global_transform
	pose.origin = d.wizard.f.hand_world(d.wizard.wand_side()) + Vector3.UP * 0.28
	a.set_pose(pose)
	a.memory.leap_until = a.age + 0.5
	CreatureDirector.Ordinary.tick(a, 0.01)
	t.check(a.memory.get("latch") is PinJoint3D, "the attached leech has a physical joint to the arm")
	t.check(d.yard.caster.swap_hand(), "the player can switch hands")
	for tick in ceili((Tuning.f("casting.hand_swap_s") + 0.07) * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
	t.check(not a.memory.attached and not a.memory.has("latch"), "the leech releases the arm after a swap")
	t.check(not d.has_effect("leech"), "the accuracy penalty stops immediately")


func test_dodging_a_snare_and_levitating_free() -> void:
	var d := await _open("root_lurker")
	var a := d.active[0]
	var pose := a.torso.global_transform
	pose.origin = d.player() + Vector3.RIGHT * 2.0
	a.set_pose(pose)
	a.next_attack = a.age
	CreatureDirector.Ordinary.tick(a, 0.01)
	t.check(a.memory.has("ankle") and a.telegraph > 0.0, "the wind-up targets one shin")
	a.memory.target += Vector3.RIGHT * 2.0
	CreatureDirector.Ordinary.fire(a)
	t.check(not d.has_effect("root"), "stepping away from the warning point dodges the grab")
	a.telegraph = 0.0
	a.next_attack = a.age
	CreatureDirector.Ordinary.tick(a, 0.01)
	CreatureDirector.Ordinary.fire(a)
	t.check(d.has_effect("root"), "a maintained line to the ankle immobilizes the wizard")
	CreatureDirector.Ordinary.cast(a, "levitation", "burst", 1.0, a.pos(), "")
	t.check(not d.has_effect("root") and not a.memory.has("ankle"), "levitation releases the ankle")


func test_echo_replays_the_last_actual_cast() -> void:
	# (the framework echo: docs/bestiary/wandering_echo.md; it listens, re-draws the glyph and returns the real cast at x0.8)
	var d := await _open("wandering_echo")
	d.yard.caster.frame_clock = true
	var a := d.active[0]
	var synth := StrokeSynth.new(112)
	var stroke := synth.draw({"symbol": "M", "ending": "bolt", "noise": 0.2, "size": 0.25,
			"events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
	d.caster._on_released(stroke, a.pos() + Vector3(0.0, 0.0, 6.0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.check(d.last_cast != null and a.brain.get("pending") == d.last_cast, "the real release is stored")
	var t0 := a.age
	var at := -1.0
	for i in 160:
		await get_tree().physics_frame
		if not (a.memory.echoes as Array).is_empty():
			at = float((a.memory.echoes as Array).back().at)
			break
	t.check(absf(at - t0 - 1.0) <= 0.05, "the echo waits one second (%.2f)" % (at - t0))
	var shot: Dictionary = d.projectiles._shots.back() if not d.projectiles._shots.is_empty() else {}
	t.check(bool(shot.get("enemy", false)) and String(shot.get("school", "")) == "fire" and String((a.memory.echoes as Array).back().form) == String(d.last_cast.spec.form),
		"replayed Bolt uses the actual school and spell form")


func test_mirror_preserves_the_drawn_beam_form() -> void:
	var d := await _open("mirror_shard")
	var a := d.active[0]
	var synth := StrokeSynth.new(121)
	var stroke := synth.draw({"symbol": "M", "ending": "beam", "beam_hold_s": 0.7,
			"noise": 0.2, "size": 0.25, "events": true, "hz": 120,
			"screen": get_viewport().get_visible_rect().size})
	d.caster._on_released(stroke, a.part_target("east"))
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not t.check(not d.projectiles._fields.is_empty(), "the caster created a real beam"):
		return
	var outgoing: Dictionary = d.projectiles._fields.front()
	t.eq(outgoing.spec.form, "beam", "beam drawn and recognized")
	if not a.memory.has("reflection"):
		_hit(a, "east", "fire", "beam", 0.1, outgoing.id)
	var point := a.part_target(a.memory.facet)
	CreatureDirector.Ordinary.fire(a)
	var returning: Dictionary = d.projectiles._fields.back()
	t.check(returning.enemy and returning.spec == outgoing.spec, "the mirror sends back the original beam")
	t.check(point.is_equal_approx(returning.center), "the reflected beam starts at the struck facet")
