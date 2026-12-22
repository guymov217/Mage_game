extends Node
## Play nine accelerated Library waves, then rally beside the cistern.
## With four allies the full-height Tome stalled forever on serial 46.
## A comparison query never changes a gate, collider, scaling or clock.
const Kit := preload("res://tests/duel_c_kit.gd")
const Fast := preload("res://tests/coop_kit.gd")
const Beasts := preload("res://scripts/duel/coop_creatures.gd")
const Tome := preload("res://scripts/duel/coop_tome.gd")
var t


func test_tome_after_rally_at_cistern() -> void:
	for seats in [3,4]:
		await _rally(seats)


## Same metre grid as the placement fallback, same radius, altitude,
## shoulder clearance and body mask. Require a clear vertical stem and
## visible living wizard too. Only the rig's occupied height varies.
func _count(m: DuelMatch, height: float) -> int:
	var b: Beasts = m.coop_rules.beasts
	var volume := CylinderShape3D.new()
	volume.height = height
	volume.radius = b._gate_radius(Tome.ID)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = volume
	q.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY
	var rise := Tuning.f("open.bell_loft_m")
	var stem := CylinderShape3D.new()
	stem.radius = Tuning.f("open.return_margin_m")
	stem.height = rise - Tuning.f("env.lane_y0_m")
	var path := PhysicsShapeQueryParameters3D.new()
	path.shape = stem
	path.collision_mask = q.collision_mask
	var world := m.court.get_world_3d().direct_space_state
	var region := m.court._return_bounds().grow(-volume.radius)
	var count := 0
	for z in range(ceili(region.position.y),floori(region.end.y)+1):
		for x in range(ceili(region.position.x),floori(region.end.x)+1):
			var pad := Vector3(x,0,z)
			if not m.court.safe_return(pad) or not b._clear_of_players(pad,Tuning.f("open.creature_gap_m")):
				continue
			var centre := pad + Vector3.UP * rise
			var seat := b.nearest(centre)
			if seat < 0 or not b._visible(centre,m.wizard(seat).f.torso.global_position):
				continue
			q.transform = Transform3D(Basis.IDENTITY,centre)
			path.transform = Transform3D(Basis.IDENTITY,centre - Vector3.UP * stem.height * 0.5)
			if world.intersect_shape(q,1).is_empty() and world.intersect_shape(path,1).is_empty():
				count += 1
	return count


func _recheck(m: DuelMatch, b: Beasts, serial: int) -> bool:
	var pad: Vector3 = b.arrival.at
	var centre := pad + Vector3.UP * b._lift
	var shape := b._gate.shape as CylinderShape3D
	var art: Vector3 = CreatureDirector._art[Tome.ID]
	t.check(is_equal_approx(shape.height, art.y * Tome.SCALE) and is_equal_approx(shape.radius,b._gate_radius(Tome.ID)) \
		and is_equal_approx(b._lift,Tuning.f("open.bell_loft_m")) and b._fits(centre) \
		and b._clear_of_players(pad,Tuning.f("open.creature_gap_m")) and b._portal_clear(Tome.ID,pad),
		"gate fits the actual compact book at the normal loft")
	# A late obstruction occupies only the air between the normal
	# return check (2.4 m) and the underside of the body (2.92 m).
	m.set_physics_process(false)
	var wall := StaticBody3D.new()
	wall.collision_layer = VoxelPart.LAYER_WORLD
	var box := BoxShape3D.new()
	box.size = Vector3(0.6,0.2,0.6)
	var collider := CollisionShape3D.new()
	collider.shape = box
	wall.add_child(collider)
	m.court.add_child(wall)
	wall.global_position = pad + Vector3.UP * 2.65
	await Kit.steps(self,2)
	t.check(m.court.safe_return(pad) and b._fits(centre) and not b._portal_clear(Tome.ID,pad), "blocked stem cancels an otherwise clear arrival")
	b._open_gate(Beasts.BOSS_GATE_S)
	var moved: bool = t.check(b.arrival.get("serial") == serial and b.arrival.at != pad and b.active.is_empty() \
		and b._reserve.size() == 1 and b.arrival.due == Beasts.BOSS_GATE_S, "same serial reannounced for the full boss warning")
	wall.queue_free()
	await Kit.steps(self,2)
	m.set_physics_process(true)
	return moved


func _rally(seats: int) -> void:
	var m := Kit.start(self, {"mode":"net","arena":"library","coop":true,"difficulty":2,
		"players":seats,"dedicated":true,"seed":16,"probe":true})
	m._fight()
	var r: Variant = m.coop_rules
	var b: Beasts = r.beasts
	for step in 580:
		if r.cleared == 9 or m.decided:
			break
		Fast.accelerate(m)
		Fast.defeat(m)
		await Kit.steps(self,1)
	if not t.check(r.stage == "rest" and r.cleared == 9 and b.active.is_empty() and b.arrival.is_empty(),
			"reach the actual intermission before the Tome"):
		await Kit.close(self,m)
		return
	var serial: int = r._sent + 1
	var default_pad := b._place(Tome.ID,serial)
	t.check(default_pad.is_finite() and not b._compact_tome(Tome.ID), "preserve the ordinary gate before the rally")
	var pads := [Vector3(-1.4,0,2),Vector3(1.4,0,2),Vector3(-1.4,0,-2),Vector3(1.4,0,-2)]
	if seats == 3:
		pads[2] = Vector3(0,0,-2.3)
	for i in seats:
		t.check(m.court.safe_return(pads[i]), "unobstructed rally position " + str(pads[i]))
		m.wizard(i).f.teleport(pads[i],true)
	await Kit.steps(self,12)
	var height: float = CreatureDirector._art[Tome.ID].y
	var full := _count(m,height)
	var compact := _count(m,height*Tome.SCALE)
	var opened := false
	var checked := false
	var retries := 0
	var retry := 0.0
	for step in 155:
		if b.arrival.get("cid") == Tome.ID and not checked:
			checked = true
			if seats == 4:
				t.check(full == 0 and compact > 0, "the unscaled height wrongly rejected the compact landing positions")
				if not await _recheck(m,b,serial):
					break
			else:
				t.check(not b._compact_tome(Tome.ID), "three-seat rally retains its existing valid gate")
		if not b.active.is_empty() and b.active[0].cid == Tome.ID:
			var book: Creature = b.active[0]
			opened = book.serial == serial and is_equal_approx(book.torso.part_scale,Tome.SCALE)
			break
		if b._retry > m.clock and b._retry > retry:
			retry = b._retry
			retries += 1
		Fast.accelerate(m)
		await Kit.steps(self,1)
	print("COOP_TOME ",JSON.stringify({"seats":seats,"original_pad":str(default_pad),"serial":serial,
		"gate_opened":opened,"retries":retries,"full_height":height,"full_placements":full,
		"scaled_height":snappedf(height * Tome.SCALE,0.001),"scaled_placements":compact}))
	t.check(opened and checked, "%d-seat Tome reaches the party without moving anyone off a clear rally pad" % seats)
	for step in 240:
		if m.decided or not opened:
			break
		Fast.accelerate(m)
		Fast.defeat(m)
		await Kit.steps(self,1)
	t.check(m.decided and r.stage == "won" and m.score.count(10) == seats and r._sent == r._plan.size() \
		and b._reserve.is_empty() and b.active.is_empty(), "all support enemies and the final verdict arrive")
	await Kit.close(self,m)
