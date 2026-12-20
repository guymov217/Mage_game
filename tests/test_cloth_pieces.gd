extends Node
## (Clothes, docs/tech/clothes.md 2.6, 7.8) Cut cloth falls as light debris: a piece falls slower than a stone would
## (drag), settles and sleeps within cloth.rest_s of stopping, and stays out of Breakable's own pieces and cap; a wizard
## keeps at most cloth.pieces_per_wizard of them (the next frees his oldest). Pieces come from real cuts (sweeps).

var t
const Kit := preload("res://tests/cloth_kit.gd")


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func test_a_piece_flutters_down_and_sleeps() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var fo: VoxelPart = f.arm.R.fore
	var bp0 := Breakable.pieces.size()
	Kit.blade_through(f, fo, Kit.loose_mid(fo, ClothLayout.R_BELL_R), Vector3.RIGHT, Vector3.BACK, 0.4, 0.3)
	t.check(not ClothLayer.current.pieces.is_empty(), "a piece cut off")
	if ClothLayer.current.pieces.is_empty():
		c.queue_free()
		return
	var pc: ClothPiece = ClothLayer.current.pieces.back()
	var y0 := pc.global_position.y
	await _steps(36)   # 0.3 s
	var fell := y0 - pc.global_position.y
	var free := 0.5 * 9.8 * 0.3 * 0.3
	print("     a sleeve's piece: %d cells, %.3f kg, fell %.3f m in 0.3 s (a stone: %.3f)" % [pc.cells_n, pc.mass, fell, free])
	t.check(fell < free * 0.85, "it falls slower than a stone (%.3f < %.3f)" % [fell, free])
	var n := 0
	while not pc.asleep and n < 120 * 8:
		await _steps(10)
		n += 10
	print("     asleep after %.2f s" % (float(n) / 120.0))
	t.check(pc.asleep, "it settles and sleeps (%.2f s)" % (float(n) / 120.0))
	t.check(Breakable.pieces.size() == bp0, "Breakable's pieces untouched")
	c.queue_free()


func test_a_wizard_keeps_at_most_his_cap_of_pieces() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var cap := Tuning.i("cloth.pieces_per_wizard")
	var first: ClothPiece = null
	var got := false
	var made := 0
	# Bands off the skirt from the hem up, then the sleeves: each a real cut, each a piece or two.
	var shin := Kit.part_named(f, "shinR")
	var L := ClothLayout.of_part(shin)
	var lo := INF
	var hi := -INF
	for s in L.n:
		if L.is_loose(s):
			lo = minf(lo, L.pos[s].y)
			hi = maxf(hi, L.pos[s].y)
	var mid := Kit.loose_mid(shin)
	var k := 0
	while made <= cap + 2 and k < 40:
		var y := lo + (hi - lo) * (0.05 + 0.045 * float(k))
		var before := ClothLayer.current.spawned
		Kit.blade_through(f, shin, Vector3(mid.x, y, mid.z), Vector3.BACK, Vector3.RIGHT, 1.0, 0.9)
		for pc in ClothLayer.current.pieces:
			if is_instance_valid(pc) and pc.owner_f == f and not got:
				first = pc
				got = true
		made += ClothLayer.current.spawned - before
		k += 1
		await _steps(2)
	var mine := ClothLayer.current.pieces.filter(func(x): return is_instance_valid(x) and x.owner_f == f)
	print("     cuts %d, pieces made %d, his now %d (cap %d), first freed %s" % [k, made, mine.size(), cap, not is_instance_valid(first) or first.is_queued_for_deletion()])
	t.check(mine.size() <= cap, "he keeps at most %d pieces (%d)" % [cap, mine.size()])
	t.check(made > cap and (not is_instance_valid(first) or first.is_queued_for_deletion()), "the next frees his oldest (%d made)" % made)
	c.queue_free()
