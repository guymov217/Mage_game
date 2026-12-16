extends Node
## A beast's limb is not hollowed through by blows (the owner's third video: "the gorilla is completely hollow": four blows of a heavy hammer into one place of a thigh dug a window right through it, and it hung on
## by its rim). As the anvil leaves a trunk the far CRUSH_KEEP of its thickness (Fighter._crush_spare), a blunt blow's crater in a beast's or a giant's limb leaves the far CRUSH_KEEP of the limb's thickness along the
## blow whole: hammer blows into one place dig a dent, not a window. A man's limb is as it was.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## `blows` blows of a heavy hammer (J 90, a head three voxels across) from the +x side of `part_name` of a gorilla, of a giant (the cyclops) or of a man, each on what the last left: how much is left of it, whether it hangs, and how much
## of the far CRUSH_KEEP of its thickness (the -x side) is alive: {alive, of, far, hangs, off}.
func _hammer(species: String, part_name: String, blows: int, floor_on: bool) -> Dictionary:
	Fighter.limb_floor_on = floor_on
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 5, "decrees": [], "hazards": []})
	m.me.f.teleport(Vector3(14, 0, 14))
	var v: Fighter
	if species == "man":
		var e = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": Vector3(0, 0.1, 0), "yaw": PI})
		e.erase("bot")
		e.drive = func(_e): return {}
		v = e.f
	elif species == "cyclops":
		# a giant foe (S 2.6, Fighter.giant_foe), his thinking taken out
		var e = m.spawn_fighter(m.enemy_spec({"e": "cyclops", "boss": true}, 0, 1))
		e.erase("bot")
		e.drive = func(_e): return {}
		v = e.f
		v.teleport(Vector3(0, 0.1, 0))
	else:
		var e = m.spawn_beast({"beast": species, "team": 1, "pos": Vector3(0, 0.1, 0), "yaw": 0.0})
		v = e.f
	await _steps(150)
	var part: VoxelPart = v.by_name[part_name]
	var n0 := part.alive_count
	for k in blows:
		part.hp = 100000.0
		var gt := part.global_transform
		var bx := gt.basis.orthonormalized() * Vector3(1, 0, 0)
		# the next blow lands on what is left: the +x-most living voxel on the part's middle line along x
		var lps := part.local_positions()
		var c: float = part.vf * part.part_scale
		var best := -INF
		var at_l := Vector3(part.half_ext.x, 0, 0)
		for i in lps.size():
			if part.alive[i] != 1:
				continue
			var q: Vector3 = lps[i]
			if absf(q.y) > c * 1.1 or absf(q.z) > c * 1.1:
				continue
			if q.x > best:
				best = q.x
				at_l = q
		v.apply_hit(part, {"impulse": 90.0, "type": "blunt", "hardness": 0.9, "heavy": 1.0, "point": gt * at_l, "dir": -bx, "weapon": true, "wsz": 3.0 if species != "man" else 1.2})
		await _steps(3)
		if part.severed:
			break
	var lps2 := part.local_positions()
	var h: float = part.half_ext.x
	var far_n := 0
	var far_live := 0
	for i in lps2.size():
		if lps2[i].x < -h * (1.0 - 2.0 * Fighter.CRUSH_KEEP):
			far_n += 1
			if part.alive[i] == 1:
				far_live += 1
	var out := {"alive": part.alive_count, "of": n0, "far": float(far_live) / maxf(1.0, float(far_n)), "hangs": part.hanging, "off": part.severed}
	m.queue_free()
	await _steps(2)
	Fighter.limb_floor_on = true
	return out

func test_six_hammer_blows_into_one_place_of_a_gorillas_thigh_leave_the_far_side_whole() -> void:
	var r: Dictionary = await _hammer("gorilla", "legBL", 6, true)
	t.check(float(r.far) > 0.97 and not r.hangs and not r.off, "the far %.0f%% of the thigh is whole (%.0f%% alive), it does not hang, it is on (%d of %d voxels, hangs %s)" % [100.0 * Fighter.CRUSH_KEEP, 100.0 * float(r.far), r.alive, r.of, str(r.hangs)])
	t.check(int(r.alive) < int(r.of) - 100, "and the blows took their dent (%d of %d voxels left)" % [r.alive, r.of])

func test_without_the_floor_the_same_blows_dig_the_far_side_away_and_leave_it_hanging() -> void:
	var r: Dictionary = await _hammer("gorilla", "legBL", 6, false)
	t.check(float(r.far) < 0.8 and r.hangs, "with the floor off the far side is dug into (%.0f%% alive) and the thigh hangs on its rim (hangs %s)" % [100.0 * float(r.far), str(r.hangs)])

func test_a_giants_thigh_is_held_the_same_way() -> void:
	var on: Dictionary = await _hammer("cyclops", "thighR", 6, true)
	var off: Dictionary = await _hammer("cyclops", "thighR", 6, false)
	t.check(float(on.far) > 0.97 and not on.hangs and not on.off, "a giant's thigh: the far %.0f%% is whole (%.0f%% alive), it does not hang, it is on (%d of %d voxels)" % [100.0 * Fighter.CRUSH_KEEP, 100.0 * float(on.far), on.alive, on.of])
	t.check(float(off.far) < 0.8 and (off.hangs or off.off), "with the floor off the same blows dig it (%.0f%% of the far side alive, %d voxels left, hangs %s, off %s)" % [100.0 * float(off.far), off.alive, str(off.hangs), str(off.off)])

func test_a_mans_thigh_under_the_same_blows_is_as_it_was() -> void:
	var on: Dictionary = await _hammer("man", "thighR", 4, true)
	var off: Dictionary = await _hammer("man", "thighR", 4, false)
	t.check(int(on.alive) == int(off.alive) and bool(on.hangs) == bool(off.hangs), "a man's thigh: %d voxels left with the floor, %d without (hangs %s, %s)" % [on.alive, off.alive, str(on.hangs), str(off.hangs)])
