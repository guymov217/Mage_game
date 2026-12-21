extends "res://tests/duel_a_kit.gd"
## The lake's own tests use a small sheet without a map, lobby or round.
## Real swept bolts, real gravity and a real wizard drive the reactions.

const Lake := preload("res://scripts/ordan/maps/lake_ice.gd")
const BOUNDS := Rect2(-4, -3, 8, 6)
const TARGET := Vector3(0.5, 0, 0.5)
const CELL := Vector2i(4, 3)

const GLYPHS := {"fire": "M", "ice": "triangle", "water": "wave"}


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _plate(c: Courtyard, lake: Lake, centre: Vector3) -> void:
	var cell := lake.cell_at(centre)
	var body := StaticBody3D.new()
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = 0
	body.set_meta("lake_ice_cell", cell)
	c.add_child(body)
	var thickness := -Tuning.f("lake.bed_y_m")
	body.position = centre + Vector3.DOWN * thickness * 0.5
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1, thickness, 1)
	cs.shape = box
	body.add_child(cs)
	lake.changed.connect(func(which: Vector2i, frozen: bool) -> void:
		if which == cell:
			cs.set_deferred("disabled", not frozen))


func _sheet() -> Lake:
	var c := Courtyard.new()
	add_child(c)
	c._stage_duel(true)
	c.floor_body = FloorLayer.build(c, BOUNDS, Tuning.f("lake.bed_y_m"), false)
	var lake := Lake.new()
	c.add_child(lake)
	lake.bind(c, BOUNDS, 1.0, 0.0, [Vector2i.ZERO])
	for z in range(-3, 3):
		for x in range(-4, 4):
			_plate(c, lake, Vector3(x + 0.5, 0, z + 0.5))
	return lake


func test_lake_state_and_replica() -> void:
	var lake := _sheet()
	var events := []
	lake.changed.connect(func(cell: Vector2i, frozen: bool): events.append([cell, frozen]))
	t.eq(lake.cell_at(TARGET), CELL, "XZ uses the southwest corner of the sheet")
	t.eq(lake.cell_at(Vector3(-4.01, 0, -3)), Vector2i(-1, 0), "negative coordinates floor toward the outside")
	t.check(lake.snapshot().is_empty(), "all frozen at round start")
	t.check(not lake.melt(Vector2i.ZERO) and not lake.melt(Vector2i(8, 2)), "locked and out-of-range cells")
	t.check(not lake.apply_cell(CELL, false), "authority rejects replica events")
	t.check(lake.melt(CELL) and not lake.melt(CELL), "thaw once")
	var opened := lake.snapshot()
	t.check(lake.freeze(CELL), "host refreezes")
	t.eq(opened, [CELL], "reconnect data independent of live state")
	lake.set_replica()
	t.check(not lake.melt(CELL) and not lake.apply_cell(Vector2i.ZERO, false), "client cannot choose a tile to open")
	t.check(lake.apply_cell(CELL, false) and not lake.apply_cell(CELL, false), "idempotent replica thaw")
	t.check(not lake.freeze(CELL) and lake.apply_cell(CELL, true), "replica refreezes only on host event")
	t.eq(events, [[CELL, false], [CELL, true], [CELL, false], [CELL, true]], "one transition per real change on either side")
	lake.get_parent().queue_free()
	await _steps(4)


func test_real_bolt_impact_and_cover() -> void:
	var lake := _sheet()
	var c := lake.get_parent() as Courtyard
	var spells := DuelSpells.attach(c)
	var block := FloorLayer.build(c, Rect2(0, 0, 1, 1), 1.2, false)
	await _steps(4)
	var high := TARGET + Vector3.UP * 3
	await _cast(spells, "fire", "bolt", high)
	t.check(lake.snapshot().is_empty(), "a blow intercepted by cover cannot reach the sheet")
	block.queue_free()
	await _steps(4)
	await _cast(spells, "water", "bolt", high)
	t.check(lake.snapshot().is_empty(), "a neutral bolt leaves the sheet intact")
	await _cast(spells, "fire", "bolt", high)
	t.eq(lake.snapshot(), [CELL], "the solid fire bolt opens its actual contact square")
	await _cast(spells, "ice", "bolt", high)
	t.check(lake.snapshot().is_empty(), "an ice bolt refreezes water over bedrock")
	await _cast(spells, "fire", "bolt", Vector3(-3.5, 1.5, 0.5))
	t.eq(lake.snapshot(), [CELL], "a low fire bolt opens one square")
	await _cast(spells, "ice", "bolt", Vector3(3.5, 1.5, 0.5))
	t.check(lake.snapshot().is_empty(), "the shot across the water freezes the entry before the far lip")
	await _cast(spells, "fire", "bolt", Vector3(-6, 1.5, 0))
	t.eq(lake.snapshot(), [CELL], "a bolt from spawn reaches the aimed square")
	await _cast(spells, "ice", "bolt", Vector3(6, 1.5, 0))
	t.check(lake.snapshot().is_empty(), "the opposite spawn can immediately refreeze it")
	for x in [-6.0, 6.0]:
		await _cast(spells, "fire", "bolt", Vector3(x, 1.5, 0), Vector3.ZERO)
		t.eq(lake.snapshot(), [CELL], "shots aimed exactly on the centre seam agree from either side")
		lake.freeze(CELL)
		await _steps(2)
	c.queue_free()
	await _steps(4)


func _cast(spells: DuelSpells, school: String, form: String, origin: Vector3, target := TARGET) -> void:
	var ev := CastEvent.new()
	ev.tip = origin
	ev.aim_dir = origin.direction_to(target)
	ev.lock_point = target
	var ctx := CastContext.new()
	ctx.mana = Tuning.f("mana.max")
	ctx.focus = Tuning.f("focus.max")
	ctx.aim_dir = ev.aim_dir
	var rec := Recognizer.new()
	for salt in 60:
		var path := stroke(GLYPHS[school], form, 0.25, 0.12, hash(school + form) % 100000 + salt, {"screen": Vector2(1600, 900)})
		var spec := Grammar.compose(rec.recognize(path, {"symbols": Caster.mvp_symbols()}), ctx)
		if spec != null and spec.subject == school and spec.form == form and not spec.backfire:
			ev.spec = spec
			break
	if not t.check(ev.spec != null, "%s %s recognized" % [school, form]):
		return
	t.check(spells.execute(ev) != null, "%s %s actually launched" % [school, form])
	await _steps(roundi(maxf(ev.spec.duration_s, 1.0) * Engine.physics_ticks_per_second))


func test_release_forms_and_wave_cover() -> void:
	var lake := _sheet()
	var c := lake.get_parent() as Courtyard
	var spells := DuelSpells.attach(c)
	var tip := TARGET + Vector3(-1.5, 1.3, 0)
	await _cast(spells, "fire", "beam", tip)
	t.eq(lake.snapshot(), [CELL], "a held beam melts the cell it reaches")
	await _cast(spells, "ice", "beam", tip)
	t.check(lake.snapshot().is_empty(), "the cold beam restores that one cell")
	await _cast(spells, "fire", "burst", tip)
	t.check(not lake.frozen(CELL) and lake.frozen(CELL + Vector2i.LEFT * 2), "the cone melts ahead, never behind")
	await _cast(spells, "ice", "nova", TARGET + Vector3.UP)
	t.check(lake.snapshot().is_empty(), "the cold front rolls over the whole cone")
	FloorLayer.build(c, Rect2(0.9, 0, 0.3, 1), 0.8, false)
	await _cast(spells, "fire", "nova", TARGET + Vector3.UP)
	t.check(not lake.frozen(CELL + Vector2i.LEFT), "the exposed side opens under the expanding ring")
	t.check(lake.frozen(CELL + Vector2i.RIGHT), "cover shields the ice on the far side")
	t.check(lake.frozen(CELL + Vector2i.LEFT * 3), "the wave is range limited")
	c.queue_free()
	await _steps(4)


func test_wizard_falls_in_and_conducts() -> void:
	var lake := _sheet()
	var c := lake.get_parent() as Courtyard
	var w := Wizard.spawn(c, TARGET, TARGET + Vector3.LEFT, Color.STEEL_BLUE, 0, "ice", "Caster", "adept")
	c.wizards.append(w)
	await _steps(90)
	t.check(not SpellPhysics._conducts(w.f), "intact ice is dry")
	var before := w.f.torso.global_position.y
	lake.melt(CELL)
	await _steps(100)
	t.check(w.f.torso.global_position.y < before - 0.10, "losing the plate drops the wizard onto the bed")
	t.check(SpellPhysics._conducts(w.f), "water on the attached shins conducts electrical arcs")
	var wet := false
	for shin: VoxelPart in RuneTrap.shins_of(w.f):
		wet = wet or float(c.matter.read(shin).wet) > 0.5
	t.check(wet, "immersion maintains real Matter wetness")
	t.check(ClothLayer.soak_k(w.f) > 0.0, "the soaked boots darken on the wizard")
	lake.freeze(CELL)
	await _steps(35)
	t.check(SpellPhysics._conducts(w.f), "closing the hole does not erase the existing wetness")
	c.queue_free()
	Physique.forced = ""
	await _steps(4)


func test_replica_draws_wet_boots_without_matter_authority() -> void:
	var lake := _sheet()
	var c := lake.get_parent() as Courtyard
	var w := Wizard.spawn(c, TARGET, TARGET + Vector3.LEFT, Color.STEEL_BLUE, 0, "ice", "Guest", "adept")
	c.wizards.append(w)
	c.cloth.set_physics_process(false)
	lake.set_replica()
	await _steps(60)
	lake.apply_cell(CELL, false)
	await _steps(100)
	t.check(not SpellPhysics._conducts(w.f), "client presentation never applies combat wetness")
	var soaked := ClothLayer.soak_k(w.f)
	t.check(soaked > 0.0, "client sees the wet cloth")
	lake.apply_cell(CELL, true)
	await _steps(100)
	t.check(ClothLayer.soak_k(w.f) < soaked, "wet boots dry even when client physics is disabled")
	c.queue_free()
	Physique.forced = ""
	await _steps(4)
