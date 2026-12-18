extends Node
## EVERYTHING IN THE COURTYARD BREAKS (Guy's order; docs/tech/destruction.md section 18): the Duel Courtyard built headless
## with its sliced structure (Courtyard._structure: ac_court, tools/slice_map_art.py), struck through the real path a
## spell's blow takes (StructureHits.area -> the HitQueue's Breakable lane -> Breakable.hit -> the structure). Its walls
## breach and what they held comes down, the flagstones crater onto the bedrock (never through), the fountain's basin and a
## founder's plinth break and what stood on them falls; at build every block is held and asleep, and the same blows give
## the same falls.

var t   # the runner

const STEP_S := 1.0 / 120.0


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _secs(s: float) -> void:
	await _steps(int(ceil(s / STEP_S)))


func _court() -> Courtyard:
	var c := Courtyard.open(self, true)
	await _steps(2)
	return c


func _done(c: Courtyard) -> void:
	c.queue_free()
	await _steps(2)


func _blast(c: Courtyard, at: Vector3, P: float, rad: float, dir: Vector3) -> Array:
	var ev := HitEvent.new()
	ev.kind = "blunt"
	ev.school = "earth"
	ev.spell_name = "test_blow"
	ev.point = at
	ev.velocity = dir
	ev.mass_kg = P
	ev.radius_m = rad
	return StructureHits.area(ev, c.get_viewport().world_3d)


func _down(c: Courtyard, tag: String) -> int:
	var k := 0
	for n in c.ids(tag):
		if c.structure.state[n] != Structure.SLEEP:
			k += 1
	return k


func _budgets(c: Courtyard, what: String) -> void:
	var s := c.structure
	t.check(s.wakes_max <= Tuning.i("structure.wake_per_tick"), "%s: at most structure.wake_per_tick wakes a step (%d)" % [what, s.wakes_max])
	t.check(s.bursts_max <= Tuning.i("structure.burst_per_tick"), "%s: at most structure.burst_per_tick bursts a step (%d)" % [what, s.bursts_max])
	t.check(s.debris.live_peak <= Tuning.i("debris.live_max"), "%s: moving debris within debris.live_max (%d)" % [what, s.debris.live_peak])
	t.check(Breakable.pieces.size() <= Breakable.CAP, "%s: the pieces within Breakable.CAP (%d)" % [what, Breakable.pieces.size()])
	var bad := 0
	for n in s.size():
		if s.state[n] == Structure.SLEEP and s.graph.alive[n] == 1 and s.graph.held[n] == 0:
			bad += 1
	t.eq(bad, 0, "%s: no sleeping block left that the graph says nothing holds" % what)


## The north wall's lowest courses blown out across 2 m, from the courtyard's side, a little west of the founder.
func _breach(c: Courtyard) -> void:
	for x in [1.2, 2.0, 2.8]:
		for y in [0.3, 0.9]:
			var at := Vector3(x, y, -7.95)
			_blast(c, at, 240.0, 0.7, Vector3(0, 0, -1))
			await _secs(0.4)


func test_a_sleeping_courtyard_is_all_held_and_costs_nothing() -> void:
	var t0 := Time.get_ticks_msec()
	var c := await _court()
	var s := c.structure
	print("     %d blocks in the structure, built with the courtyard in %d ms" % [s.size(), Time.get_ticks_msec() - t0])
	t.check(s.size() >= 2000, "the courtyard is built of its blocks (%d)" % s.size())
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
	await _done(c)


func test_a_breached_wall_brings_down_what_it_held() -> void:
	var c := await _court()
	await _breach(c)
	await _secs(6.0)
	var nw := _down(c, "north_wall")
	print("     north wall down %d of %d, its top %d; falls %d, pieces %d" % [nw, c.ids("north_wall").size(), _down(c, "north_wall_top"), c.structure.falls_total, Breakable.pieces.size()])
	t.check(nw >= 10, "the breach takes out the wall's stones and what they held (%d)" % nw)
	t.eq(_down(c, "south_wall") + _down(c, "east_wall") + _down(c, "west_wall") + _down(c, "fountain"), 0, "what does not rest on it stands")
	_budgets(c, "breach")
	await _done(c)


func test_flagstones_crater_onto_the_bedrock() -> void:
	var c := await _court()
	var at := Vector3(-4.0, 0.02, 2.5)
	_blast(c, at, 260.0, 0.8, Vector3.DOWN)
	await _secs(3.0)
	var fl := _down(c, "floor")
	t.check(fl >= 1, "the flagstones under the blow break (%d)" % fl)
	t.check(fl <= 12, "only those near it (%d)" % fl)
	var space := c.get_viewport().world_3d.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 3.0)
	q.collision_mask = VoxelPart.LAYER_WORLD
	var hit := space.intersect_ray(q)
	t.check(not hit.is_empty() and (hit.position as Vector3).y > Tuning.f("court.bedrock_y_m") - 0.05, "below them the bedrock holds (%s)" % [hit.get("position", "nothing")])
	_budgets(c, "crater")
	await _done(c)


func test_the_fountain_and_a_founder_break() -> void:
	var c := await _court()
	for k in 3:
		_blast(c, Vector3(1.45, 0.4, 0.0), 260.0, 0.8, Vector3(-1, 0, 0))
		await _secs(0.5)
	for k in 3:
		_blast(c, Vector3(5.0, 0.3, -7.2), 260.0, 0.6, Vector3(0, 0, -1))
		await _secs(0.5)
	await _secs(5.0)
	t.check(_down(c, "fountain") >= 2, "the fountain's stones break (%d)" % _down(c, "fountain"))
	t.check(_down(c, "founder_carto") >= 2, "the founder's plinth breaks and the statue comes down (%d of %d)" % [_down(c, "founder_carto"), c.ids("founder_carto").size()])
	t.eq(get_tree().get_nodes_in_group("water_source").size(), 1, "the map keeps its water source")
	t.eq(_down(c, "founder_scribe"), 0, "the other founder stands")
	_budgets(c, "fountain and founder")
	await _done(c)


func test_the_same_blows_give_the_same_falls() -> void:
	var runs := []
	for r in 2:
		var c := await _court()
		await _breach(c)
		await _secs(3.0)
		var st := []
		for n in c.ids("north_wall") + c.ids("north_wall_top"):
			st.append(c.structure.state[n])
		runs.append([st, c.structure.falls_total])
		await _done(c)
	t.eq(runs[0][1], runs[1][1], "as many falls (%d)" % runs[0][1])
	t.check(runs[0][0] == runs[1][0], "the same stones down")
