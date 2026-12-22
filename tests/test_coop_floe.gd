extends Node
## Stress fixtures use real exposed tiles and the host referee. Combat and
## waits are shortened. No claim that a player melted the lake this fast.
const Kit := preload("res://tests/duel_c_kit.gd")
const Fast := preload("res://tests/coop_kit.gd")
const Beasts := preload("res://scripts/duel/coop_creatures.gd")
const Ice := preload("res://scripts/ordan/maps/lake_ice.gd")
var t


func _lake(seats: int, replica := false) -> DuelMatch:
	var m := Kit.start(self, {"mode": "net", "arena": "lake", "coop": true, "difficulty": 2,
		"players": seats, "dedicated": not replica, "replica": replica, "seed": 16, "probe": true})
	m._fight()
	return m


func _melt(ice: Ice, step := 1) -> void:
	for z in range(0, ice._size.y, step):
		for x in range(0, ice._size.x, step):
			ice.melt(Vector2i(x, z))


func test_stranded_ally_and_ground_support_recover_after_storm() -> void:
	for seats in [3, 4]:
		var m := _lake(seats)
		await _finish(m)
		await Kit.close(self, m)


func _finish(m: DuelMatch) -> void:
	var r: Variant = m.coop_rules
	var b: Beasts = r.beasts
	var ice: Ice = m.court.get_node("LakeIce")
	for step in 580:
		if r.cleared == 9 or m.decided:
			break
		Fast.accelerate(m)
		Fast.defeat(m)
		await Kit.steps(self, 1)
	if not t.check(r.stage == "rest" and r.cleared == 9 and b.active.is_empty() and b.arrival.is_empty(), "ninth intermission"):
		return
	m.court.rules._out(m.wizard(0), "ko")
	_melt(ice, 2)
	t.check(not r._destination(0).is_finite(), "one in four blocks ordinary return points")
	_melt(ice)
	var thawed := ice.snapshot().size()
	var repairs := []
	ice.changed.connect(func(cell: Vector2i, frozen: bool):
		if frozen:
			repairs.append(cell))
	r._return_allies()
	var pad := Vector3.INF
	for row: Dictionary in m.round_log:
		if row.what == "respawn" and row.slot == 0:
			pad = row.at
	t.check(pad.is_finite() and m.court.safe_return(pad) and m.life[0] == 1 and m.protected_until[0] > m.clock,
		"a normal protected return on dry checked ice")
	t.check(repairs.size() in range(1, 5) and thawed - ice.snapshot().size() == repairs.size(), "one small footing for the return")
	# Lose even that return pad. The airborne Storm is still allowed to
	# enter over water, but the next ground support cannot spawn there.
	_melt(ice)
	repairs.clear()
	var storm := false
	var retries := 0
	var seen := []
	var support: int = r._ends[9] + 2
	var waiting := -1.0
	for step in 240:
		if m.decided:
			break
		for a: Creature in b.active:
			if a.cid == Beasts.Storm.ID:
				storm = true
				t.check(repairs.is_empty(), "no repairs under an active storm")
			else:
				seen.append(a.serial)
		if not b.arrival.is_empty() and b.arrival.cid != Beasts.Storm.ID:
			var at: Vector3 = b.arrival.at
			t.check(b.arrival.due == Beasts.GATE_S and m.court.safe_return(at)
				and b._fits(at + Vector3.UP * b._lift) and b._clear_of_players(at, Tuning.f("open.creature_gap_m")),
				"the actual dry support gate keeps its full volume, gap and warning")
		if b._retry > m.clock and b.active.is_empty():
			t.check(b.arrival.is_empty() and r._sent == b._last and b._reserve.is_empty(), "failed retry consumes no serial")
			if r._sent + 1 == support:
				retries += 1
				if waiting < 0.0:
					waiting = m.clock
				if m.clock < waiting + Tuning.f("open.creature_warning_s"):
					t.check(repairs.is_empty(), "normal retries and a chance for player ice first")
				else:
					t.check(repairs.size() <= 4, "one repair for this support gate")
			m.clock = b._retry
		Fast.accelerate(m)
		Fast.defeat(m)
		await Kit.steps(self, 1)
	t.check(storm and retries >= 3 and not repairs.is_empty() and repairs.size() <= 4 * seen.size(),
		"real placement retries precede bounded recovery")
	t.eq(seen, range(support, r._ends[10] + 1), "each expected ground support arrives once")
	t.check(m.decided and r.cleared == 10 and r._sent == r._plan.size() and m.score.count(10) == m.score.size(),
		"ten waves on a heavily thawed lake without player intervention")


func test_flooded_warning_relocates_and_replica_sees_only_ordinary_ice() -> void:
	var m := _lake(2)
	var r: Variant = m.coop_rules
	var b: Beasts = r.beasts
	var ice: Ice = m.court.get_node("LakeIce")
	for step in 12:
		if not b.arrival.is_empty():
			break
		Fast.accelerate(m)
		await Kit.steps(self, 1)
	if not t.check(b.arrival.get("serial") == 1, "announced the first toad"):
		await Kit.close(self, m)
		return
	var old: Vector3 = b.arrival.at
	_melt(ice)
	var flooded := ice.snapshot()
	Fast.accelerate(m)
	await Kit.steps(self, 1)
	t.check(b.active.is_empty() and b.arrival.get("at") == old and ice.snapshot().size() == flooded.size(),
		"the warning loses its footing before opening and cannot yet be relocated")
	var events := []
	ice.changed.connect(func(cell: Vector2i, frozen: bool): events.append({"cell": cell, "frozen": frozen}))
	m.clock = r._floe._due
	await Kit.steps(self, 1)
	t.check(events.size() in range(1, 5) and b.active.is_empty() and not m.court.safe_return(old),
		"the host repairs only an unoccupied alternative without spawning")
	Fast.accelerate(m)
	await Kit.steps(self, 1)
	var pad: Vector3 = b.arrival.get("at", Vector3.INF)
	t.check(b.arrival.get("serial") == 1 and b.arrival.get("due") == Beasts.GATE_S and pad != old
		and pad.is_finite() and m.court.safe_return(pad), "same reserved body and a new full warning at a dry point")
	var after := ice.snapshot()
	Fast.accelerate(m)
	await Kit.steps(self, 1)
	t.check(b.active.size() == 1 and b.active[0].serial == 1, "one body after the new tell")
	await Kit.close(self, m)
	var guest := _lake(2, true)
	var other: Ice = guest.court.get_node("LakeIce")
	t.check(guest.coop_rules._floe == null and DuelMatch.Arenas.restore_ice(guest.court, flooded), "no client-side recovery")
	for event: Dictionary in events:
		t.check(event.frozen and DuelMatch.Arenas.apply_ice(guest.court, event), "ordinary live ice update")
	t.check(other.snapshot().size() == after.size() and guest.court.safe_return(pad), "same live footing")
	t.check(DuelMatch.Arenas.restore_ice(guest.court, flooded) and not guest.court.safe_return(pad)
		and DuelMatch.Arenas.restore_ice(guest.court, after) and guest.court.safe_return(pad), "same rejoined footing")
	await Kit.close(self, guest)


func test_player_ice_wins_before_recovery_and_cover_is_never_ignored() -> void:
	var m := _lake(2)
	var r: Variant = m.coop_rules
	var b: Beasts = r.beasts
	var ice: Ice = m.court.get_node("LakeIce")
	_melt(ice)
	var roof := StaticBody3D.new()
	roof.collision_layer = VoxelPart.LAYER_WORLD
	var shape := BoxShape3D.new()
	shape.size = Vector3(ice._bounds.size.x, 0.1, ice._bounds.size.y)
	var col := CollisionShape3D.new()
	col.shape = shape
	roof.add_child(col)
	m.court.add_child(roof)
	roof.global_position = Vector3.UP * 2.3
	for step in 12:
		if b._retry > m.clock:
			break
		Fast.accelerate(m)
		await Kit.steps(self, 1)
	var before := ice.snapshot().size()
	m.clock = r._floe._due
	await Kit.steps(self, 1)
	t.check(ice.snapshot().size() == before and b.arrival.is_empty() and b._retry > m.clock and r._sent == 0,
		"no repair through a low roof and no unsafe gate")
	roof.queue_free()
	await Kit.steps(self, 2)
	for z in 3:
		for x in 3:
			ice.freeze(Vector2i(x, z))
	var manual := ice.snapshot().size()
	m.clock = b._retry
	await Kit.steps(self, 1)
	t.check(b.arrival.get("serial") == 1 and b.arrival.due == Beasts.GATE_S and m.court.safe_return(b.arrival.at)
		and ice.snapshot().size() == manual and manual < before, "the next ordinary retry uses player ice with no extra repair")
	await Kit.close(self, m)
