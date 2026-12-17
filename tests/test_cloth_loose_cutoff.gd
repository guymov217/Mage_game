extends Node
## (Clothes, docs/tech/clothes.md 2.6, 7.7) Loose cloth is cut off with no wound: a blade's arc through the bell of his
## sleeve beside the forearm (ClothLayer.sweep, the call a spell passing him makes) takes the bell below the cut away as one
## falling piece, his forearm whole (every voxel alive, no hit_taken), the sleeve shorter, the forearm's linen showing
## under it. A slanted arc through the skirt: one side shorter than the other (the cut's t per bin).

var t
const Kit := preload("res://tests/cloth_kit.gd")


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func test_a_blade_through_the_bell_cuts_the_sleeve_off_and_not_him() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var fo: VoxelPart = f.arm.L.fore
	var taken := []
	f.hit_taken.connect(func(_f, r): taken.append(r))
	var alive0 := fo.alive_count
	var hp0 := fo.hp
	var pieces0 := ClothLayer.current.pieces.size()
	var bp0 := Breakable.pieces.size()
	var mid := Kit.loose_mid(fo, ClothLayout.R_BELL_L)
	# Square to the forearm (its long way is its frame's y): along x, the edge along z.
	var n := Kit.blade_through(f, fo, mid, Vector3.RIGHT, Vector3.BACK, 0.4, 0.3)
	await _steps(3)
	var gone := Kit.loose_gone(fo)
	var L := ClothLayout.of_part(fo)
	var bell := 0
	for s in L.n:
		if ClothLayout.region(L.cl[s]) == ClothLayout.R_BELL_L:
			bell += 1
	var surf := ClothLayer.surface(fo, false)
	print("     bell %d cells, cut %d, gone %d, pieces %d -> %d, linen drawn %d" % [bell, n, gone, pieces0, ClothLayer.current.pieces.size(), surf.lin.size()])
	t.check(n > 0 and gone > bell / 5, "the bell below the cut is gone (%d of %d)" % [gone, bell])
	t.check(gone < bell, "and the bell above the cut stays: the sleeve is shorter, not gone")
	t.check(ClothLayer.current.pieces.size() > pieces0, "it falls as a piece of cloth")
	t.check(fo.alive_count == alive0 and is_equal_approx(fo.hp, hp0) and taken.is_empty(), "his forearm whole: every voxel, hp, no blow taken (%d)" % taken.size())
	t.check(surf.lin.size() > 0, "the forearm's linen shows where the sleeve was")
	t.check(Breakable.pieces.size() == bp0, "the world's own pieces untouched (cloth outside Breakable's cap)")
	t.check(Kit.hollow_faults(f).is_empty(), "never hollow")
	c.queue_free()


func test_a_slanted_cut_through_the_skirt_leaves_one_side_shorter() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var shin := Kit.part_named(f, "shin")
	var mid := Kit.loose_mid(shin)
	var q0 := ClothLayer.current.ops.size()
	# Slanted: the blade comes in from his front, its edge tilted across him.
	var n := Kit.blade_through(f, shin, mid, Vector3.BACK, Vector3(1.0, 0.35, 0.0), 1.0, 0.9)
	await _steps(2)
	var drop: Dictionary = {}
	for k in range(q0, ClothLayer.current.ops.size()):
		if String(ClothLayer.current.ops[k].op) == "drop":
			drop = ClothLayer.current.ops[k]
			break
	var lo := 999
	var hi := -1
	var bt: PackedInt32Array = drop.get("bt", PackedInt32Array())
	for k in bt.size() / 2:
		lo = mini(lo, bt[k * 2 + 1])
		hi = maxi(hi, bt[k * 2 + 1])
	print("     slanted cut: %d cells, drop over %d bins, t %d..%d" % [n, bt.size() / 2, lo, hi])
	t.check(not drop.is_empty(), "the skirt below the cut comes away")
	t.check(hi - lo >= 8, "cut higher on one side than the other (t %d..%d)" % [lo, hi])
	t.check(Kit.hollow_faults(f).is_empty(), "never hollow: his legs in linen below it")
	c.queue_free()
