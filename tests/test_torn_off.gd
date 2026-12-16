extends Node
## A limb with next to nothing left of it comes off (the owner: "the thunder pot never manages to sever a limb: make sure every pot can sever a limb when it destroys the voxels of that part"). A pot set
## off at a forearm took four fifths of its voxels and the forearm hung there on the rest; a part a blast, fire or acid has been at, with TORN_LEFT of its voxels or fewer left, comes off whole now
## (Fighter._torn_off). Not one a club has beaten to nothing: that is broken, not off (test_creatures, test_beast_attacks: a gorilla's fists take four fifths of a man's forearm in a second and a half, and
## it stays on him, as ever).

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _match() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "decrees": [], "hazards": [], "headless": true, "seed": 5})
	m.me.f.teleport(Vector3(14, 0, 14))
	return m

var _men := 0
func _man(m: Match) -> Fighter:
	_men += 1
	var e = m.spawn_fighter({"kind": "bot", "name": "V%d" % _men, "loadout": {}, "team": 1, "pos": Vector3(-8.0 + float(_men % 6) * 3.0, 0.1, -8.0 + float(_men / 6) * 3.0), "yaw": 0.0})
	e.erase("bot")
	e.drive = func(_e): return {}
	return e.f

## A thunder pot set off `off` metres from the surface of a man's `part_name`, on the side away from his body: the part afterwards.
func _pot(part_name: String, off: float) -> Dictionary:
	var m := _match()
	var f := _man(m)
	await _steps(40)
	var part: VoxelPart = f.by_name[part_name]
	var n0 := part.alive_count
	var side := part.global_position - f.torso.global_position
	side.y = 0.0
	side = side.normalized() if side.length() > 0.05 else Vector3(1, 0, 0)
	var p := part.global_position + side * (maxf(part.half_ext.x, part.half_ext.z) + off)
	m.throwables.explode("pot_thunder", p, null, side, f, part, 1.0, false)
	await _steps(10)
	var out := {"of": n0, "left": part.alive_count, "off": part.severed, "hangs": part.hanging}
	m.queue_free()
	await _steps(2)
	return out

func test_a_thunder_pot_beside_a_forearm_takes_the_forearm() -> void:
	var r: Dictionary = await _pot("forearmR", 0.05)
	t.check(int(r.left) <= int(0.3 * int(r.of)), "a thunder pot at a hand's breadth leaves little of the forearm (%d of %d voxels)" % [r.left, r.of])
	t.check(r.off and not r.hangs, "and what is left does not hang there: the forearm is off (%s)" % str(r.off))

func test_a_thunder_pot_takes_a_shin_and_a_thigh_as_well_when_it_takes_most_of_them() -> void:
	for n in ["shinR", "thighR", "upperArmR"]:
		var r: Dictionary = await _pot(n, 0.0)
		t.check(r.off or int(r.left) > int(0.3 * int(r.of)), "%s: either off, or more than %.0f%% of it left (%d of %d, off %s)" % [n, 100.0 * 0.3, r.left, r.of, str(r.off)])

func test_a_pot_farther_off_hurts_but_leaves_the_limb() -> void:
	var r: Dictionary = await _pot("forearmR", 0.3)
	t.check(not r.off and int(r.left) > int(0.7 * int(r.of)), "at three hands' breadth the forearm is on him and most of it (%d of %d)" % [r.left, r.of])

## The voxels of `part` but its first `keep`, taken away with no blow to look at it.
func _leave(part: VoxelPart, keep: int) -> void:
	var idx := []
	for i in part.alive.size():
		if part.alive[i] == 1:
			if keep > 0:
				keep -= 1
			else:
				idx.append(i)
	part.remove_voxels(idx, false)

func _look(f: Fighter) -> void:
	f._joints_seen = -1
	f._joints_t = 0.0
	f._check_joints(0.5)

func test_a_limb_eaten_to_shreds_by_acid_comes_off_and_one_beaten_to_shreds_stays() -> void:
	var m := _match()
	var f := _man(m)
	await _steps(30)
	var eaten: VoxelPart = f.by_name["shinL"]
	var beaten: VoxelPart = f.by_name["shinR"]
	var n0 := eaten.alive_count
	# the acid on the shin's middle for a while: what crumbles off it marks the part as eaten (Fire.tick)
	t.check(not eaten.has_meta("torn_ok"), "a shin the acid has not touched is not marked")
	m.add_spot(f, eaten, "acid", 20.0, null, eaten.global_position)
	for i in 480:
		Fire.tick(f, 1.0 / 120.0)
	t.check(eaten.has_meta("torn_ok") and eaten.alive_count < n0, "the acid eats the shin (%d of %d voxels) and the part is marked" % [eaten.alive_count, n0])
	# eaten down to a fifth of it, and one beaten down to a fifth by a club
	_leave(eaten, int(0.2 * n0))
	_leave(beaten, int(0.2 * beaten.fx.size()))
	t.check(not eaten.severed and eaten.alive_count < int(0.3 * n0), "the shin is a fifth of itself (%d of %d) and still on" % [eaten.alive_count, n0])
	_look(f)
	t.check(eaten.severed, "and the next look at his joints sees it off")
	t.check(not beaten.severed and beaten.alive_count < int(0.3 * beaten.fx.size()), "the other shin, beaten to a fifth and not eaten, stays on him (%d of %d)" % [beaten.alive_count, beaten.fx.size()])
	m.queue_free()

func test_a_part_with_more_than_a_third_left_stays_and_the_trunk_and_head_are_no_limbs() -> void:
	var m := _match()
	var f := _man(m)
	await _steps(30)
	var part: VoxelPart = f.by_name["forearmL"]
	var n0 := part.alive_count
	var idx := []
	var gone := int(0.6 * n0)
	for i in part.alive.size():
		if part.alive[i] == 1 and gone > 0:
			idx.append(i)
			gone -= 1
	part.remove_voxels(idx, false)
	part.set_meta("torn_ok", true)   # (a blast has been at it)
	_look(f)
	t.check(not part.severed, "a forearm with 40%% left is on him still (%d of %d)" % [part.alive_count, n0])
	t.check(not f._torn_off(f.torso) and not f._torn_off(f.head), "the trunk and the head are not limbs to be torn off")
	m.queue_free()

func test_the_rule_can_be_lifted() -> void:
	var m := _match()
	var f := _man(m)
	await _steps(30)
	var part: VoxelPart = f.by_name["forearmL"]
	var idx := []
	var gone := int(0.9 * part.alive_count)
	for i in part.alive.size():
		if part.alive[i] == 1 and gone > 0:
			idx.append(i)
			gone -= 1
	part.remove_voxels(idx, false)
	t.check(not f._torn_off(part), "a forearm with a tenth left that no blast, fire or acid has been at is not torn off")
	part.set_meta("torn_ok", true)
	Fighter.torn_off_on = false
	var off_when_lifted := f._torn_off(part)
	Fighter.torn_off_on = true
	t.check(not off_when_lifted and f._torn_off(part), "one a blast has been at is torn off by the rule and left alone without it")
	m.queue_free()

## A gorilla's hind leg left as a lattice (what a blast or the fire might leave of a limb: hammer blows cannot, a beast's limb is not dug through by them, tests/test_limb_floor.gd): it stays on him as long as no blast,
## fire or acid has been at it, as a leg a club has beaten ever did; a thunder pot set off beside it then takes what is left.
func test_a_gorillas_leg_left_as_a_lattice_stays_until_a_blast_has_been_at_it() -> void:
	var m := _match()
	var e = m.spawn_beast({"beast": "gorilla", "team": 1, "pos": Vector3(0, 0.1, 0), "yaw": 0.0})
	var b: Beast = e.f
	await _steps(120)
	var part: VoxelPart = b.by_name["legBL"]
	var n0 := part.alive_count
	_leave(part, int(0.2 * n0))
	_look(b)
	t.check(not part.severed and part.alive_count <= int(0.3 * n0), "a hind leg with %d of its %d voxels left, by no blast, fire or acid, is a lattice, and on him still" % [part.alive_count, n0])
	var side := part.global_position - b.torso.global_position
	side.y = 0.0
	side = side.normalized() if side.length() > 0.05 else Vector3(1, 0, 0)
	m.throwables.explode("pot_thunder", part.global_position + side * (maxf(part.half_ext.x, part.half_ext.z) + 0.05), null, side, b, part, 1.0, false)
	await _steps(10)
	t.check(part.severed, "and the pot set off beside it takes what was left of it (%d voxels)" % part.alive_count)
	m.queue_free()
