extends Node
## Chapter 1 integration at the director/impact boundary. Use the actual
## courtyard, voxel actor, caster, Jolt and encounter profiles, never a fake spell.
var t

func _step(seconds: float) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


func test_ink_gathers_can_be_split_and_dries_to_crumbs() -> void:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("ink_drops"), true)
	t.eq(d.active.size(), 6, "six independent pools at the opening of chapter one")
	var a: Creature = d.active[0]
	var b: Creature = d.active[1]
	# Isolate two neighbours so the test exercises one precise merge.
	while d.active.size() > 2:
		d.defeat(d.active.back(), false)
	b.torso.global_position = a.pos()+Vector3.RIGHT*0.35
	await _step(0.2)
	t.eq(a.memory.state, "gather", "the two nearby drops telegraph the merge")
	t.eq(d.active.size(), 2, "both bodies stay hittable until the merge completes")
	await _step(0.8)
	if not t.eq(d.active.size(), 1, "one surviving body after merge"):
		return
	t.eq(a.model_id, "great_ink_drop", "fusion replaces the small mesh and collision")
	t.eq(a.memory.units, 2, "fusion conserves ink")
	d.impact(a, "earth", "bolt", 1.0, a.pos(), Vector3.RIGHT)
	t.eq(d.active.size(), 2, "stone separates a great drop into pieces")
	for drop: Creature in d.active.duplicate():
		t.eq(drop.model_id, "ink_drop", "one small body per piece")
		t.check(drop.memory.merge_ready > drop.age, "pieces cannot immediately recombine")
		d.impact(drop, "fire", "burst", 1.0, drop.pos(), Vector3.UP)
		t.eq(drop.memory.state, "dried", "fire crusts the ink before it crumbles")
	await _step(4.2)
	t.check(d.finished and d.victory, "the last dried piece crumbles and clears the room")


func test_ink_splash_refreshes_penalty_without_stacking() -> void:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("ink_drops"), true)
	await _step(0.1)
	# End a simulated leap exactly at the tip. This bypasses human dodging
	# while still exercising the actual range, consumption and caster hook.
	for i in 2:
		var a: Creature = d.active.front()
		a.memory.state = "leap"
		a.memory.flying_until = a.age + 1.0
		a.torso.global_position = d.hand()
		CreatureDirector.Chapter.tick(a, 1.0/Engine.physics_ticks_per_second)
		t.check(not d.active.has(a), "a successful small splash consumes its body")
		t.eq(d.caster.ink_penalty, Tuning.f("creature.ink.accuracy_minus"), "splash refreshes, never doubles")
	while d.active.size() > 1:
		d.defeat(d.active.back(),false)
	d.active[0].stagger = 10.0
	await _step(Tuning.f("creature.ink.accuracy_s")+0.1)
	t.eq(d.caster.ink_penalty, 0.0, "accuracy returns on its own")


func test_foldling_air_opens_a_persistent_sheet_and_fire_finishes_it() -> void:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("foldling_crane"), true)
	var a: Creature = d.active.front()
	await _step(0.1)
	t.eq(a.model_id, "foldling_crane", "the first Foldling starts in flight")
	d.impact(a, "air", "bolt", 1.0, a.pos(), Vector3.RIGHT)
	t.eq(a.model_id, "foldling_sheet", "air opens the folds")
	t.check(a.lost_fraction() > 0.0, "damage survives the change of shape")
	await _step(0.4)
	t.eq(a.model_id, "foldling_sheet", "the opened sheet cannot immediately refold into a box")
	d.impact(a, "fire", "bolt", 1.0, a.pos()+a.torso.global_basis.x*a.extent.x*0.4, Vector3.RIGHT)
	await _step(2.0)
	t.check(d.finished and d.victory, "the exposed page burns away")


func test_foldling_attacks_and_changes_form_unprovoked() -> void:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("foldling_crane"), true)
	var a: Creature = d.active.front()
	var warned := false
	var dived := false
	var hopped := false
	for i in 15 * Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		if not is_instance_valid(a) or d.finished:
			break
		if a.model_id == "foldling_crane":
			warned = warned or a.telegraph > 0.0
			dived = dived or a.memory.dives > 0
		if a.model_id == "foldling_frog" and a.memory.hops > 0:
			hopped = true
			break
	t.check(warned and dived, "the hovering crane gives warning before a dive")
	t.check(hopped, "after two dives it folds into a jumping frog")


func _splash(d: CreatureDirector, a: Creature, from_front: bool) -> void:
	a.memory.state = "leap"
	a.memory.leap_from = d.player() + d.aim() * (2.0 if from_front else -2.0)
	a.memory.flying_until = a.age + 1.0
	a.torso.global_position = d.hand()
	CreatureDirector.Chapter.tick(a, 1.0/Engine.physics_ticks_per_second)


func test_ward_faces_splashes_and_water_rinses_the_wand() -> void:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("ink_drops"), true)
	await _step(0.1)
	d.guard_button = MOUSE_BUTTON_RIGHT
	var start := d.ward_strength
	_splash(d, d.active[0], true)
	t.eq(d.ward_strength, start-8.0, "a small splash costs eight Ward strength")
	var big := d.spawn("ink_drops",d.player()+d.aim()*2.0,"great_ink_drop")
	_splash(d, big, true)
	t.eq(d.ward_strength, start-28.0, "a great splash costs twenty more")
	t.eq(big.memory.units, 5, "the great drop spends one unit on a Ward")
	t.check(not d.has_effect("ink"), "frontal Ward prevents staining")
	_splash(d, d.active[0], false)
	t.eq(d.ward_strength, start-28.0, "a rear splash bypasses Ward")
	t.check(d.has_effect("ink"), "ink from behind still stains the wand")
	d.guard_button = 0
	await _step(0.05)
	var synth := StrokeSynth.new(hash("wavebolt") & 0xffff)
	var stroke := synth.draw({"symbol": "wave", "ending": "bolt", "noise": 0.6, "size": 0.25,
			"events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
	d.caster._on_released(stroke, d.active[0].pos())
	await _step(0.05)
	t.check(d.history.has("water"), "a drawn water spell left the wand")
	t.eq(d.caster.ink_penalty, 0.0, "the water washed the ink off immediately")
