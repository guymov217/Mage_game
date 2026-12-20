extends Node
## (Clothes, docs/tech/clothes.md 2.3, 7.6; the standing order "never hollow") Torn cloth never shows nothing: after every blow of
## the matrix, a tight cell opened shows the shirt's linen (never gone over a live voxel), a loose cell gone over a live
## voxel has asked for the linen under it, and the linen is drawn there; a cut through the skirt shows the leg's linen.

var t
const Kit := preload("res://tests/cloth_kit.gd")


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func test_after_every_blow_never_hollow() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	for b in Kit.matrix(f):
		var res := Kit.strike(f, b[1], src, b[2], b[3], b[4], b[5])
		await _steps(2)
		var faults := Kit.hollow_faults(f)
		t.check(faults.is_empty(), "%s (%s): never hollow %s" % [b[0], (res.get("cloth", {}) as Dictionary).get("ops"), faults])
	c.queue_free()


func test_a_cut_through_the_skirt_shows_the_legs_linen() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var shin: VoxelPart = null
	for p: VoxelPart in f.parts:
		if String(p.part_name).begins_with("shin") and shin == null:
			shin = p
	# A blade's arc through the skirt beside his shin (ClothLayer.sweep: a spell's segment passing him).
	var g := shin.global_transform
	var L := ClothLayout.of_part(shin)
	var mid := Vector3.ZERO
	var k := 0
	for s in L.n:
		if L.is_loose(s):
			mid += L.pos[s]
			k += 1
	mid /= float(maxi(1, k))
	var a := g * (mid + Vector3(-0.4, 0.0, 0.0))
	var b := g * (mid + Vector3(0.4, 0.0, 0.0))
	var alive0 := shin.alive_count
	var n := ClothLayer.sweep(f, a, b, 0.03, "cut")
	await _steps(3)
	var surf := ClothLayer.surface(shin, false)
	print("     a sweep across the skirt: %d cells, linen asked %d, drawn %d" % [n, surf.lin_want.size() if surf else 0, surf.lin.size() if surf else 0])
	t.check(n > 0 and shin.alive_count == alive0, "the skirt is cut and the shin untouched (%d cells)" % n)
	t.check(surf != null and surf.lin.size() > 0, "the leg's linen drawn where the skirt went (%d)" % (surf.lin.size() if surf else 0))
	t.check(Kit.hollow_faults(f).is_empty(), "never hollow %s" % [Kit.hollow_faults(f)])
	c.queue_free()
