extends Node
## (Clothes as their own breakable layer, docs/DESIGN.md "הגוף והבגדים", docs/tech/clothes.md 2.5) A light blow tears the
## cloth without a wound: an air blade's cut under the skin's threshold slits the robe (cells open along the line, no voxel
## removed, hp and bleeding as they were); a weak point holes it; a touch only wears and marks it, and touches on one spot
## open it at last (the cloth's own "hp"). Every blow is a real one through SpellHits.apply and Fighter.apply_hit.

var t
const Kit := preload("res://tests/cloth_kit.gd")


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _court() -> Courtyard:
	var c := Courtyard.open(self, true)
	await _steps(90)
	return c


func test_a_light_cut_slits_the_robe_without_a_wound() -> void:
	var c := await _court()
	var f: Fighter = (c.wizards[1] as Wizard).f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	var tor := f.torso
	var alive0 := tor.alive_count
	var hp0 := tor.hp
	var colors0 := tor.colors.duplicate()
	var taken := []
	f.hit_taken.connect(func(_f, r): taken.append(r))
	var res := Kit.strike(f, tor, src, "cut", "air", Kit.light_cut_J("air", 15.0), 0.12)
	var cl: Dictionary = res.get("cloth", {})
	print("     air cut J 15: cloth %s, removed %d, dmg %.2f" % [cl, Kit.removed_n(res), float(res.dmg)])
	t.check(Kit.removed_n(res) == 0 and tor.alive_count == alive0, "no voxel of him removed (%d)" % (alive0 - tor.alive_count))
	t.check(int(cl.get("opened", 0)) > 0 and (cl.get("ops", []) as Array).has("slit"), "the robe is slit (%s)" % [cl])
	var smeared := 0
	for i in colors0.size():
		if colors0[i] != tor.colors[i]:
			smeared += 1
	t.check(smeared == 0, "no smear of blood on him: the mark is the cloth's (%d voxels coloured)" % smeared)
	var surf := ClothLayer.surface(tor, false)
	# The slit lies along a line: the opened cells' spread along the slit's way is far more than across it.
	var cells := []
	for s in surf.n:
		if surf.has(s, ClothSurface.LINEN):
			cells.append(surf.lay.pos[s])
	var lo := Vector3.ONE * 9.0
	var hi := -Vector3.ONE * 9.0
	for p: Vector3 in cells:
		lo = lo.min(p)
		hi = hi.max(p)
	var ext := hi - lo
	t.check(cells.size() >= 6 and maxf(ext.x, maxf(ext.y, ext.z)) >= 3.0 * minf(ext.x, minf(ext.y, ext.z)), "the opened cloth is a line, the linen under it showing (%d cells, extent %s)" % [cells.size(), ext])
	t.check(taken.size() == 1, "one hit_taken for the one blow, none for the cloth (%d)" % taken.size())
	# A weak point: a hole.
	var res2 := Kit.strike(f, tor, src, "stab", "ice", 1.0, -0.05)
	print("     ice point J 1: cloth %s, removed %d" % [res2.get("cloth"), Kit.removed_n(res2)])
	t.check(Kit.removed_n(res2) == 0 and ((res2.get("cloth", {}) as Dictionary).get("ops", []) as Array).has("hole") and int(res2.cloth.opened) > 0, "a point under the skin's threshold holes the cloth, no wound (%s)" % [res2.get("cloth")])
	t.check(tor.hp >= hp0 - float(res.dmg) - float(res2.dmg) - 0.001, "hp only as the blows' own numbers say")
	c.queue_free()


func test_touches_wear_the_cloth_open_on_one_spot() -> void:
	var c := await _court()
	var f: Fighter = (c.wizards[1] as Wizard).f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	var tor := f.torso
	var res := Kit.strike(f, tor, src, "cut", "air", Kit.light_cut_J("air", 4.0), 0.12)
	var cl: Dictionary = res.get("cloth", {})
	t.check((cl.get("ops", []) as Array).has("wear") and int(cl.opened) == 0, "a touch only wears and marks the cloth (%s)" % [cl])
	var surf := ClothLayer.surface(tor, false)
	var marked := 0
	for s in surf.n:
		if surf.char_of(s) > 0.0:
			marked += 1
	t.check(marked > 0, "it leaves a mark (%d cells)" % marked)
	var n := 1
	while Kit.opened(tor) == 0 and n < 12:
		Kit.strike(f, tor, src, "cut", "air", Kit.light_cut_J("air", 4.0), 0.12)
		n += 1
		await _steps(2)
	print("     touches to open one spot: %d (opened %d)" % [n, Kit.opened(tor)])
	t.check(Kit.opened(tor) > 0 and n >= 2, "repeated touches on one spot open it (%d touches)" % n)
	t.check(tor.alive_count == tor.fx.size() or Kit.opened(tor) > 0, "and still no wound needed")
	c.queue_free()
