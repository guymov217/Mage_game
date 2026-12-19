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
	for stage in range(1,5):
		await _step(0.05 if stage == 1 else 0.10)
		t.eq(a.memory.fold_steps, stage, "one crease step per tenth of a second")
	await _step(0.08)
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


func test_knot_is_a_separate_wound_across_the_four_air_steps() -> void:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("foldling_crane"), true)
	var a: Creature = d.active.front()
	await _step(0.1)
	var first := a.part_target("knot")
	d.impact(a,"air","bolt",0.5,first,Vector3.UP,"","knot")
	t.eq(a.visual.knot_remaining(),158,"a 9.6 cm bolt cuts 58 cells from the 6x6x6 rune")
	t.check(a.alive,"the first direct hit is survivable")
	var holes: Dictionary = a.visual.paper_holes()
	await _step(0.5)
	t.eq(a.model_id,"foldling_sheet","air exposes the page")
	t.eq(a.visual.paper_holes(),holes,"no cut heals and no extra hole is invented")
	t.eq(a.visual.knot_remaining(),158,"the same damaged seal is visible on the open sheet")
	d.impact(a,"ice","bolt",0.5,a.part_target("knot"),Vector3.RIGHT,"","knot")
	t.eq(a.visual.knot_remaining(),100,"the second hit opens a further 58 cells")
	await _step(0.05)
	t.check(d.finished and d.victory,"a second direct bolt of any school takes the knot below half")


func test_water_quenches_a_fire_and_the_next_fire_drives_off_the_water() -> void:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("foldling_crane"), true)
	var a: Creature = d.active.front()
	await _step(0.1)
	d.impact(a,"fire","bolt",0.2,a.part_target("wing_l"),Vector3.UP,"","wing_l")
	t.check(not a.memory.burning.is_empty(),"dry paper carries a glowing rim")
	d.impact(a,"water","bolt",0.2,a.pos(),Vector3.RIGHT)
	await _step(0.5)
	t.eq(a.model_id,"foldling_sheet","a soaked crane cannot keep its folds")
	t.check(a.memory.burning.is_empty() and a.memory.wet>a.age+5.0,"water quenches the fire for six seconds")
	d.impact(a,"fire","bolt",0.2,a.pos(),Vector3.RIGHT)
	await _step(0.2)
	t.check(a.memory.burning.is_empty() and a.memory.wet<a.age,"one shot evaporates the water without restarting the fire")


func test_damage_locks_flight_and_the_page_chooses_another_shape() -> void:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("foldling_crane"), true)
	var a: Creature = d.active.front()
	await _step(0.1)
	d.impact(a,"air","bolt",0.1,a.pos(),Vector3.RIGHT)
	await _step(0.5)
	var wing := []
	for id in 1200:
		if CreatureDirector.Chapter.Fold.part("foldling_crane",id) == "wing_l":
			var k: Vector3i = a.visual.paper_key(id)
			if k.x>=0:
				wing.append(k)
			if wing.size()==150:
				break
	a.erase_cells(wing)
	await _step(2.7)
	t.eq(a.model_id,"foldling_sheet","full three second forced exposure")
	await _step(1.0)
	t.check(a.model_id in ["foldling_frog","foldling_box"],"a missing half-wing skips the crane")


func test_grip_crumples_a_crane_then_it_takes_two_seconds_to_open() -> void:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("foldling_crane"), true)
	var a: Creature = d.active.front()
	await _step(0.1)
	d.impact(a,"telekinesis","bolt",0.1,a.pos(),Vector3.RIGHT)
	var m: Dictionary = a.memory
	t.check(is_equal_approx(m.grip_end-m.grip_start,0.4),"a crane needs four tenths to crumple")
	t.check(is_equal_approx(m.crumpled-m.grip_end,3.0),"the paper ball is inert for three seconds")
	await _step(3.5)
	t.check(m.open_until>a.age+1.8 and m.fold_target=="foldling_sheet","reopening takes two seconds")
	await _step(2.0)
	t.eq(a.model_id,"foldling_sheet","grip releases to a crumpled page")
	t.eq(m.grip_end,0.0,"no stale grip on a later fold")


func test_direct_wing_cut_grounds_the_crane_and_ice_holds_its_form() -> void:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("foldling_crane"), true)
	var a: Creature = d.active.front()
	await _step(0.1)
	d.impact(a,"ice","bolt",0.2,a.part_target("wing_r"),Vector3.DOWN,"","wing_r")
	t.check(a.memory.fallen,"wing damage grounds a crane")
	t.check(is_equal_approx(a.memory.locked-a.age,4.0),"ice holds the pose for four seconds")
	var landed := false
	for frame in ceili(1.3*Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		landed = landed or a.pos().y < a.extent.y
	t.check(landed and a.model_id=="foldling_crane","it drops while still frozen")
	await _step(3.5)
	t.eq(a.model_id,"foldling_frog","the thawed wing-shot crane lands as a frog")


func test_box_tumbles_and_suffocates_an_unfed_flame() -> void:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("foldling_crane"), true)
	var a: Creature = d.active.front()
	await _step(0.1)
	CreatureDirector.Chapter._fold(a,"foldling_box")
	await _step(0.1)
	t.eq(a.memory.fold_steps,0,"voluntary folds give a warning before the first crease")
	await _step(0.5)
	t.eq(a.model_id,"foldling_box","a complete fold leaves twelve plies")
	var at := a.part_target("block")
	d.impact(a,"fire","bolt",0.1,at,Vector3.UP)
	t.check(not a.memory.burning.is_empty(),"a spark catches on the box surface")
	await _step(0.5)
	t.check(a.memory.roll>=0.95 and a.memory.roll<1.2,"one quarter turn each half-second")
	await _step(1.2)
	t.check(a.alive and a.memory.burning.is_empty(),"an unfed box fire goes out after 1.5 seconds")


func test_a_flame_crossing_a_crease_consumes_the_thinner_wing_first() -> void:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("foldling_crane"), true)
	var a: Creature = d.active.front()
	await _step(0.1)
	a.memory.ready = a.age+2.5
	# Columns nine and ten share a crease. A single ember lights an edge
	# spanning both, so their rates must be independent in the same tick.
	var wing := 9+12*40
	var body := wing+1
	t.eq(CreatureDirector.Chapter.Fold.part(a.model_id,wing),"wing_l","two-ply side")
	t.eq(CreatureDirector.Chapter.Fold.part(a.model_id,body),"body","four-ply side")
	CreatureDirector.Chapter._ignite(a,[wing])
	await _step(0.32)
	t.check(a.visual.paper_key(wing).x<0,"the two-ply row has fallen away at 0.35 m/s")
	t.check(a.visual.paper_key(body).x>=0,"the adjacent four-ply row is still charred")
	await _step(0.15)
	t.check(a.visual.paper_key(body).x<0,"the body row burns through at 0.15 m/s")
