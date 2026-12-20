extends Node
## EVERYTHING IN THE GREAT LIBRARY BREAKS (Guy's order; docs/tech/destruction.md section 18): the library built headless
## with its sliced structure (GreatLibrary._structure: lib_hall, tools/slice_map_art.py), struck through the real path a
## spell's blow takes (StructureHits.area -> the HitQueue's Breakable lane -> Breakable.hit -> the structure). A pier
## blown out brings down the arcade and gallery it held, the flagstones crater onto the bedrock (never through); at build
## every block is held and asleep, and the same blows give the same falls.

var t   # the runner

const STEP_S := 1.0 / 120.0


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _secs(s: float) -> void:
	await _steps(int(ceil(s / STEP_S)))


func _lib() -> GreatLibrary:
	var g := GreatLibrary.new()
	add_child(g)
	g.build(true)
	await _steps(2)
	return g


func _done(g: GreatLibrary) -> void:
	g.queue_free()
	Breakable.quiet = false
	await _steps(2)


func _blast(g: GreatLibrary, at: Vector3, P: float, rad: float, dir: Vector3) -> Array:
	var ev := HitEvent.new()
	ev.kind = "blunt"
	ev.school = "earth"
	ev.spell_name = "test_blow"
	ev.point = at
	ev.velocity = dir
	ev.mass_kg = P
	ev.radius_m = rad
	return StructureHits.area(ev, g.get_viewport().world_3d)


func _down(g: GreatLibrary, tag: String) -> int:
	var k := 0
	for n in g.ids(tag):
		if g.structure.state[n] != Structure.SLEEP:
			k += 1
	return k


func _budgets(g: GreatLibrary, what: String) -> void:
	var s := g.structure
	t.check(s.wakes_max <= Tuning.i("structure.wake_per_tick"), "%s: at most structure.wake_per_tick wakes a step (%d)" % [what, s.wakes_max])
	t.check(s.bursts_max <= Tuning.i("structure.burst_per_tick"), "%s: at most structure.burst_per_tick bursts a step (%d)" % [what, s.bursts_max])
	t.check(s.debris.live_peak <= Tuning.i("debris.live_max"), "%s: moving debris within debris.live_max (%d)" % [what, s.debris.live_peak])
	t.check(Breakable.pieces.size() <= Breakable.CAP, "%s: the pieces within Breakable.CAP (%d)" % [what, Breakable.pieces.size()])
	var bad := 0
	for n in s.size():
		if s.state[n] == Structure.SLEEP and s.graph.alive[n] == 1 and s.graph.held[n] == 0:
			bad += 1
	t.eq(bad, 0, "%s: no sleeping block left that the graph says nothing holds" % what)


## The north arcade's pier at x = 3 blown out from the nave, low and high.
func _breach(g: GreatLibrary) -> void:
	for y in [0.4, 1.2, 2.0, 2.8]:
		_blast(g, Vector3(3.0, y, -6.3), 260.0, 0.8, Vector3(0, 0, -1))
		await _secs(0.4)


func test_a_sleeping_library_is_all_held_and_costs_nothing() -> void:
	var t0 := Time.get_ticks_msec()
	var g := await _lib()
	var s := g.structure
	print("     %d blocks in the structure, built with the library in %d ms" % [s.size(), Time.get_ticks_msec() - t0])
	t.check(s.size() >= 2000, "the hall is built of its blocks (%d)" % s.size())
	t.eq(Array(s.graph.floating()), [], "every block held at build")
	var sum := 0
	var n := 240
	for i in n:
		await get_tree().physics_frame
		sum += s.last_us
	print("     structure step, intact: mean %.1f us" % (float(sum) / n))
	t.check(s.settled(), "nothing creaks, nothing waits")
	t.eq(s.counts().sleep, s.size(), "every block asleep")
	t.check(float(sum) / n < 300.0, "the structure's own step stays under 0.3 ms a tick asleep (%.1f us)" % (float(sum) / n))
	await _done(g)


func test_a_blown_pier_brings_down_what_it_held() -> void:
	var g := await _lib()
	await _breach(g)
	await _secs(6.0)
	var na := _down(g, "north_arcade")
	print("     north arcade down %d of %d; falls %d, pieces %d" % [na, g.ids("north_arcade").size(), g.structure.falls_total, Breakable.pieces.size()])
	t.check(na >= 6, "the pier's stones and what they held come down (%d)" % na)
	t.eq(_down(g, "south_arcade") + _down(g, "south_wall") + _down(g, "east_wall") + _down(g, "west_wall") + _down(g, "cistern"), 0, "what does not rest on it stands")
	_budgets(g, "pier")
	await _done(g)


func test_flagstones_crater_onto_the_bedrock() -> void:
	var g := await _lib()
	var at := Vector3(-4.0, 0.02, 2.5)
	_blast(g, at, 260.0, 0.8, Vector3.DOWN)
	await _secs(3.0)
	var fl := _down(g, "floor")
	t.check(fl >= 1, "the flagstones under the blow break (%d)" % fl)
	t.check(fl <= 16, "only those near it (%d)" % fl)
	var space := g.get_viewport().world_3d.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 3.0)
	q.collision_mask = VoxelPart.LAYER_WORLD
	var hit := space.intersect_ray(q)
	t.check(not hit.is_empty() and (hit.position as Vector3).y > Tuning.f("lib.bedrock_y_m") - 0.05, "below them the bedrock holds (%s)" % [hit.get("position", "nothing")])
	_budgets(g, "crater")
	await _done(g)


func test_the_same_blows_give_the_same_falls() -> void:
	var runs := []
	for r in 2:
		var g := await _lib()
		await _breach(g)
		await _secs(3.0)
		var st := []
		for n in g.ids("north_arcade") + g.ids("north_vault"):
			st.append(g.structure.state[n])
		runs.append([st, g.structure.falls_total])
		await _done(g)
	t.eq(runs[0][1], runs[1][1], "as many falls (%d)" % runs[0][1])
	t.check(runs[0][0] == runs[1][0], "the same stones down")
