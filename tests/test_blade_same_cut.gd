extends Node
## The same blow is the same wound. A blade's cut is three rows of voxels wide, so its two edges lay exactly on a row: rounding cut
## none of them, one or both, 12 to 24 voxels for one blow, and the outer row could open the artery. Now it takes one of the
## two, the one away from the artery, from every side, with the edge turned either way and in every pose. Before, in these same poses, an upper arm lost 17.5 on average (12 to 24)
## and a forearm 16.2 (12 to 24).
const BEFORE := 17.5

var t


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## What the old rule took in this pose: strictly inside on both sides, the tie left to rounding.
func _tied(p: VoxelPart, lp: Vector3, n: Vector3, width: float) -> int:
	var on := 0
	for i in p.local_positions().size():
		if p.alive[i] and absf(absf((p.local_positions()[i] - lp).dot(n)) - width) < 0.0002:
			on += 1
	return on


func _blow(f: Fighter, p: VoxelPart, side: float, turned: float) -> int:
	var gt := p.global_transform
	var bx := gt.basis.orthonormalized()
	var before := p.alive_count
	f.apply_hit(p, {"impulse": 10.0, "type": "edge", "hardness": 0.9, "sharpness": 1.0, "point": gt * Vector3(p.half_ext.x * side, 0.0, 0.0), "dir": -bx.x * side, "axis": bx.z * turned, "edge": -bx.x * side, "weapon": true})
	return before - p.alive_count


func test_one_blow_one_wound_in_every_pose() -> void:
	for limb: String in ["upper", "fore"]:
		var took := []
		var ties := 0
		var spurts := 0
		for turn in 6:
			var c := Courtyard.open(self, true)
			await _steps(40 + turn * 7)
			for w: Wizard in c.wizards:
				w.face_yaw += turn * 0.4
			await _steps(20)
			for w: Wizard in c.wizards:
				for sd: String in ["L", "R"]:
					var p: VoxelPart = w.f.arm[sd][limb]
					ties += _tied(p, Vector3(p.half_ext.x, 0, 0), Vector3.UP, 0.04125)
					took.append(_blow(w.f, p, 1.0 if sd == "R" else -1.0, 1.0 if turn % 2 else -1.0))
					if p.artery > 0.0:
						spurts += 1
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			DuelWard.remove_hooks()
			c.queue_free()
			await _steps(3)
		print("   SAME CUT %s: %s (voxels on an edge: %d)" % [limb, took, ties])
		t.check(took.min() == took.max() and took.min() > 0, "%s arm: the same blow takes the same voxels, %d to %d" % [limb, took.min(), took.max()])
		t.check(took.min() >= BEFORE, "and no fewer than before, on average (%d)" % took.min())
		t.eq(spurts, 0, "a middling cut across the middle of the %s arm opens no artery: it clots" % limb)
	Physique.forced = ""
