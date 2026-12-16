extends Node
## A weapon stuck in a man is held by the flesh round it (the owner: "make sure weapons that are stuck in an opponent can fall off him if there is not enough flesh holding them"). A spear or an axe thrown
## into him, a blade driven into him and left lodged, an arrow or a nail in him: what is alive round the place it went in is counted as it goes in, and with 30% of that left or less it works loose
## and falls (Weapon._stick_hold, VoxelPart._loose_arrows). A crater beside it that leaves it flesh to hold it, and one anywhere else on him, do not loose it.

var t

func _world() -> TestWorld:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	return w

func _step(w: Node, n: int) -> void:
	for i in n:
		if w is TestWorld:
			for f in w.fighters:
				f.control(1.0 / 120.0, {})
		await get_tree().physics_frame

## A spear thrown from A at B's torso, till it sticks: [world, thrower, target, spear].
func _stuck_spear() -> Array:
	var w := _world()
	var a := w.fighter(Vector3(0, 0, 0), 0.0, {"main": "spear"}, {"name": "A", "slot": 0})
	var b := w.fighter(Vector3(0, 0, 4.0), PI, {}, {"name": "B", "slot": 1})
	await _step(w, 90)
	seed(7)
	var wp: Weapon = a.throw_weapon("R", b.torso.global_position, 1.0)
	var n := 0
	while n < 240 and wp.stuck == null:
		await _step(w, 1)
		n += 1
	return [w, a, b, wp]

## The flesh of `part` within `r` metres of `world_p` taken away.
func _crater(part: VoxelPart, world_p: Vector3, r: float) -> int:
	return part.remove_voxels(part.voxels_within(part.global_transform.affine_inverse() * world_p, r)).size()

func test_a_spear_stuck_in_him_falls_when_the_flesh_round_it_is_gone() -> void:
	var s: Array = await _stuck_spear()
	var w: TestWorld = s[0]
	var b: Fighter = s[2]
	var wp: Weapon = s[3]
	t.check(wp.stuck != null and int(wp.stuck.get("hold_n", 0)) > 0, "the spear sticks in him with flesh round it counted (%d voxels)" % int(wp.stuck.get("hold_n", 0)) if wp.stuck != null else "the spear sticks in him")
	if wp.stuck != null:
		var at := wp.stuck_point()
		var part: VoxelPart = wp.stuck.part
		var load0 := b.stuck_load
		var y0 := wp.global_position.y
		var took := _crater(part, at, 0.45)
		await _step(w, 60)
		t.check(wp.stuck == null, "with the flesh round it gone (%d voxels) it is not stuck in him any more" % took)
		t.check(b.stuck_load < load0 and b.stuck_load == 0.0, "and he carries no weight of it (%.2f of %.2f)" % [b.stuck_load, load0])
		await _step(w, 180)
		t.check(wp.global_position.y < y0 - 0.25 or wp.global_position.y < 0.4, "it fell: from %.2f m to %.2f m" % [y0, wp.global_position.y])
	w.queue_free()

func test_a_crater_that_leaves_flesh_round_it_or_is_somewhere_else_does_not_loose_it() -> void:
	var s: Array = await _stuck_spear()
	var w: TestWorld = s[0]
	var b: Fighter = s[2]
	var wp: Weapon = s[3]
	t.check(wp.stuck != null, "the spear sticks in him")
	if wp.stuck != null:
		var at := wp.stuck_point()
		var part: VoxelPart = wp.stuck.part
		# a dent a hand wide on the other side of the trunk from where it is, and a crater in his thigh
		_crater(part, at + Vector3(0.0, 0.0, 0.3), 0.04)
		_crater(b.by_name["thighL"], b.by_name["thighL"].global_position, 0.4)
		await _step(w, 90)
		t.check(wp.stuck != null, "a small dent beside it and a crater in his thigh leave it stuck in him")
		# what is alive round it, counted again, is more than the 30% it needs
		var now := wp._flesh_round(part, at)
		t.check(now > int(Weapon.STICK_KEEP * float(wp.stuck.hold_n)), "(%d voxels of the %d it went in with)" % [now, int(wp.stuck.hold_n)])
	w.queue_free()

func test_a_blade_lodged_in_him_comes_out_when_the_flesh_is_gone_and_stays_in_the_hand() -> void:
	var w := _world()
	var a := w.fighter(Vector3(0, 0, 0), 0.0, {"main": "gladius"}, {"name": "A", "slot": 0})
	var b := w.fighter(Vector3(0, 0, 1.2), PI, {}, {"name": "B", "slot": 1})
	await _step(w, 90)
	var wp: Weapon = a.weapons.R
	var at: Vector3 = b.torso.global_position + Vector3(0, 0.05, 0.05)
	t.check(wp.lodge_in(b, b.torso, at, 2.0), "the blade is driven in and left in him")
	await _step(w, 10)
	t.check(wp.stuck != null and wp.stuck.has("need"), "lodged in him")
	if wp.stuck != null:
		_crater(b.torso, wp.stuck_point(), 0.45)
		await _step(w, 60)
		t.check(wp.stuck == null, "with the flesh round it gone it comes out of him")
		t.check(wp.holder == a, "and is in the hand that held it still")
	w.queue_free()

func test_an_arrow_in_him_falls_when_the_flesh_round_it_is_gone() -> void:
	var w := _world()
	var b := w.fighter(Vector3(0, 0, 0), PI, {}, {"name": "B", "slot": 1})
	await _step(w, 60)
	var part: VoxelPart = b.torso
	var from: Vector3 = part.global_position + Vector3(0, 0.05, 0.3)
	part.stick("pot_arrow", from, Vector3(0, 0, -1))
	part.stick("pot_arrow", part.global_position + Vector3(0.1, 0.1, 0.3), Vector3(0, 0, -1))
	t.check(part.stuck.size() == 2 and int(part.stuck[0].get_meta("hold_n", 0)) > 0, "two arrows stand in him, each with the flesh round it counted (%d voxels)" % int(part.stuck[0].get_meta("hold_n", 0)))
	# a crater on his far side leaves them standing
	_crater(part, part.global_position + Vector3(0, 0, -0.3), 0.08)
	t.check(part.stuck.size() == 2, "a dent on his back leaves both standing in him")
	# the flesh round the first gone: it falls, the other stays
	var first = part.stuck[0]
	_crater(part, (part.global_transform * (first.get_meta("hold_at") as Vector3)), 0.12)
	t.check(part.stuck.size() <= 1 and not part.stuck.has(first), "with the flesh round the first gone it is out of him (%d standing)" % part.stuck.size())
	await _step(w, 5)
	t.check(not w.find_children("FallenArrow", "RigidBody3D", true, false).is_empty(), "and lies on the sand as a thing of its own")
	_crater(part, part.global_position, 0.6)
	t.check(part.stuck.is_empty(), "with the trunk gone from round them both none is left standing in him")
	w.queue_free()
