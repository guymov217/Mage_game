extends Node
## A touch that only just cuts does not saw a limb off (the owner's video: "with such weak blows, the player cuts off the enemy's arm"). Each blow carried the wound it fell in a layer of voxels deeper however
## weak it was (a blow that cuts at all goes at least one layer deeper), and a forearm is three or four layers thick: it went in as many touches. A wound is deepened now only by the blow its depth asks for
## (Fighter.SAW_K, SAW_FULL): a blow of any decent strength carries on as it always did, and the strong ones still chop through.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _match() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "decrees": [], "hazards": [], "headless": true, "seed": 3})
	m.me.f.teleport(Vector3(12, 0.02, 12))
	return m

func _man(m: Match) -> Fighter:
	var e = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": Vector3(-6.0, 0.1, -6.0), "yaw": 0.0})
	e.erase("bot")
	e.drive = func(_e): return {}
	return e.f

## `n` cuts of `J` one after another, each on the first living voxel of the part's middle line from the front (the next touch lands on what the last left), a gladius' blade across the part:
## what is left of it as {alive, of, off, hangs, deep (the most voxels of the line gone)}.
func _saw(J: float, n: int, part_name := "forearmR") -> Dictionary:
	var m := _match()
	var f := _man(m)
	await _steps(5)
	var part: VoxelPart = f.by_name[part_name]
	var n0 := part.alive_count
	var b := part.global_transform.basis.orthonormalized()
	var face := Vector3(0, 0, 1)
	for k in n:
		var best := -INF
		var at_l := face * part.half_ext
		var lps := part.local_positions()
		var vs: float = part.vf * part.part_scale
		for i in lps.size():
			if part.alive[i] != 1:
				continue
			var q: Vector3 = lps[i]
			if absf(q.x) < vs * 0.6 and absf(q.y) < part.half_ext.y * 0.2 and q.z > best:
				best = q.z
				at_l = q
		var at: Vector3 = part.global_transform * at_l
		var hit := {"impulse": J, "type": "edge", "hardness": 0.9, "sharpness": 0.7, "point": at, "dir": b * -face, "axis": b * Vector3(1, 0, 0), "edge": b * -face, "heavy": clampf((J - 15.0) / 50.0, 0.0, 1.0), "wsz": 1.0, "weapon": true, "mass": 1.6, "blade": Vector3(0.028, 0.15, 0.15)}
		part.hp = 1000.0
		f.apply_hit(part, hit)
		await _steps(2)
		if part.severed:
			break
	var out := {"alive": part.alive_count, "of": n0, "off": part.severed, "hangs": part.hanging}
	m.queue_free()
	await _steps(1)
	return out

func test_a_touch_that_only_just_cuts_does_not_saw_a_forearm_off() -> void:
	for J in [6.0, 8.0, 10.0]:
		var r: Dictionary = await _saw(J, 12)
		t.check(not r.off and not r.hangs and int(r.alive) > int(0.8 * int(r.of)), "twelve touches of %.0f into one wound: the forearm is on him, whole but the cut (%d of %d voxels, off %s, hanging %s)" % [J, r.alive, r.of, str(r.off), str(r.hangs)])

func test_a_touch_that_cuts_at_all_still_opens_the_skin() -> void:
	var r: Dictionary = await _saw(8.0, 1)
	t.check(int(r.alive) < int(r.of), "one touch of 8 takes something (%d of %d)" % [r.alive, r.of])

func test_a_blow_of_some_strength_goes_on_deeper_into_its_wound_as_ever() -> void:
	var r: Dictionary = await _saw(20.0, 6)
	t.check(r.off or r.hangs or int(r.alive) < int(0.75 * int(r.of)), "six blows of 20 into one wound: a forearm is cut deep or off (%d of %d, off %s, hanging %s)" % [r.alive, r.of, str(r.off), str(r.hangs)])

func test_a_strong_blow_chops_through_a_limb_as_ever() -> void:
	var r: Dictionary = await _saw(45.0, 3)
	t.check(r.off or r.hangs, "three blows of 45 into one wound: the forearm is off or hangs by a strip (%d of %d, off %s)" % [r.alive, r.of, str(r.off)])

func test_the_limit_can_be_lifted() -> void:
	Fighter.saw_limit_on = false
	var r: Dictionary = await _saw(8.0, 12)
	Fighter.saw_limit_on = true
	t.check(int(r.alive) < int(r.of) - 5, "with the limit off the same touches take much more (%d of %d, off %s)" % [r.alive, r.of, str(r.off)])
