extends Node
## (Clothes, docs/tech/clothes.md 3.1, 7.1) The robe's own layout: every fine cell of every part carries its cloth bits
## (tools/gen_wizard_body.py "cl": class, region, bin round him, t down the cloth, gap off him), the classes and regions
## lie where the robe is (bells on the forearms, the skirt on the trunk, thighs and shins, its hem, the boots on the
## feet), every loose region hangs from cells near its top (low t), and the hat has its crown, brim and tip.

var t


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func test_every_part_has_its_cloth_bits() -> void:
	var c := Courtyard.open(self, true)
	await _steps(30)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var counts := {}
	var tops := {}
	for p: VoxelPart in f.parts:
		if not p.fine.has("d"):
			continue
		var d: Dictionary = p.fine.d
		var cl: PackedInt32Array = d.get("cl", PackedInt32Array())
		t.check(cl.size() == (p.fine.xf as Array).size(), "%s: one cl per fine cell (%d / %d)" % [p.part_name, cl.size(), (p.fine.xf as Array).size()])
		var L := ClothLayout.of_part(p)
		t.check(L != null and L.n == cl.size(), "%s: its layout" % p.part_name)
		var by := {}
		for s in L.n:
			var k := "%d.%d" % [ClothLayout.cls(L.cl[s]), ClothLayout.region(L.cl[s])]
			by[k] = int(by.get(k, 0)) + 1
		counts[String(p.part_name)] = by
		# Every loose region hangs: it has cells near its top (the skirt's t runs down all of it: trunk, thighs, shins).
		for r in L.loose:
			for s in (L.loose[r].cells as PackedInt32Array):
				tops[r] = mini(int(tops.get(r, 255)), ClothLayout.tq(L.cl[s]))
	print("     cloth classes.regions per part: %s" % [counts])
	print("     each loose region's top t: %s" % [tops])
	for r in tops:
		t.check(int(tops[r]) <= 64 or r == ClothLayout.R_HEM, "loose region %d hangs from cells near its top (lowest t %d)" % [r, tops[r]])
	var fore: VoxelPart = f.arm.L.fore
	var L2 := ClothLayout.of_part(fore)
	t.check(L2.loose.has(ClothLayout.R_BELL_L) or L2.loose.has(ClothLayout.R_BELL_R), "the forearm has its sleeve's bell (%s)" % [L2.loose.keys()])
	t.check(ClothLayout.of_part(f.torso).cloth_n > 0, "the trunk is robed")
	var shin: VoxelPart = null
	var foot: VoxelPart = null
	for p: VoxelPart in f.parts:
		if String(p.part_name).begins_with("shin") and shin == null:
			shin = p
		if String(p.part_name).begins_with("foot") and foot == null:
			foot = p
	t.check(shin != null and (ClothLayout.of_part(shin).loose.has(ClothLayout.R_SKIRT_R) or ClothLayout.of_part(shin).loose.has(ClothLayout.R_SKIRT_L)), "the skirt reaches his shins")
	t.check(shin != null and ClothLayout.of_part(shin).loose.has(ClothLayout.R_HEM), "with its hem")
	var boots := 0
	for p: VoxelPart in f.parts:
		var L := ClothLayout.of_part(p)
		if L != null:
			for s in L.n:
				if ClothLayout.cls(L.cl[s]) == ClothLayout.BOOT:
					boots += 1
	t.check(boots > 0, "boots of leather on him (%d cells)" % boots)
	# The hat.
	var h := ClothLayer.hat_surface(f)
	t.check(h != null and h.lay.hat, "his hat has its layout")
	var regs := {}
	for s in h.lay.n:
		regs[ClothLayout.region(h.lay.cl[s])] = int(regs.get(ClothLayout.region(h.lay.cl[s]), 0)) + 1
	print("     hat regions: %s" % [regs])
	t.check(regs.has(ClothLayout.R_HAT_TIP) and regs.has(ClothLayout.R_HAT_BRIM) and regs.has(ClothLayout.R_HAT_CROWN), "crown, brim and tip")
	# The same layout each build (a cache keyed by the build): two wizards of one build share it.
	var g: Fighter = (c.wizards[0] as Wizard).f
	t.check(ClothLayout.of_part(g.torso) != null and ClothLayout.of_part(g.torso).n == ClothLayout.of_part(g.torso).cl.size(), "the other wizard's too")
	c.queue_free()
