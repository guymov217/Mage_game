extends Node
## (Clothes, docs/tech/clothes.md 2.5, 7.3, 7.4) A wound is in torn cloth, never under whole cloth: every voxel a blow
## removes has its cloth opened over it and a frayed rim round the hole. A blade drawn along him (it slides: res.slid)
## slits the cloth only. Every blow is a real one through SpellHits.apply or Fighter.apply_hit (a blade's contact).

var t
const Kit := preload("res://tests/cloth_kit.gd")


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func test_a_wound_lies_in_torn_cloth() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	for blow in [["ice stab, thigh", Kit.part_named(f, "thigh"), "stab", "ice", 12.0, 0.0], ["ice cut, forearm", f.arm.L.fore, "cut", "ice", 12.0, 0.0]]:
		var part: VoxelPart = blow[1]
		var res := Kit.strike(f, part, src, blow[2], blow[3], blow[4], blow[5])
		var surf := ClothLayer.surface(part, false)
		var removed := {}
		for r in res.get("removed", []):
			if r.part == part:
				for i in r.indices:
					removed[int(i)] = true
		var under := 0
		var open_over := 0
		var rim := 0
		for s in surf.n:
			if surf.has(s, ClothSurface.EDGE):
				rim += 1
			if surf.lay.par[s] >= 0 and removed.has(surf.lay.par[s]) and surf.is_cloth(s):
				under += 1
				if surf.opened(s):
					open_over += 1
		print("     %s: removed %d, cloth over them %d, opened %d, rim %d, ops %s" % [blow[0], removed.size(), under, open_over, rim, (res.get("cloth", {}) as Dictionary).get("ops")])
		t.check(removed.size() > 0, "%s: a wound (%d voxels)" % [blow[0], removed.size()])
		t.check(under == 0 or open_over == under, "%s: no whole cloth over the wound (%d of %d open)" % [blow[0], open_over, under])
		t.check(rim > 0, "%s: a frayed rim round the hole (%d)" % [blow[0], rim])
		t.check(Kit.hollow_faults(f).is_empty(), "%s: never hollow %s" % [blow[0], Kit.hollow_faults(f)])
	c.queue_free()


func test_a_blade_drawn_along_him_slits_the_cloth_only() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	var tor := f.torso
	var at := Kit.face(tor, src, 0.1)
	var dir := (tor.global_position + Vector3(0, 0.1, 0) - at).normalized()
	var along := dir.cross(Vector3.UP).normalized()
	# A blade's contact as Combat lands it: its edge along the way it moves (the edge drawn along him, not into him).
	var hit := {"type": "edge", "impulse": 1.2, "point": at, "dir": dir, "axis": dir, "edge": along, "hardness": 0.9, "sharpness": 0.8, "weapon": true}
	var alive0 := tor.alive_count
	var res := f.apply_hit(tor, hit)
	var cl: Dictionary = res.get("cloth", {})
	print("     a blade drawn along: slid %s, glance %s, removed %d, cloth %s" % [res.get("slid", false), res.get("glance", 0.0), Kit.removed_n(res), cl])
	t.check(bool(res.get("slid", false)) or float(res.get("glance", 0.0)) > 0.0, "the blade slid along him")
	t.check((cl.get("ops", []) as Array).has("slit") and int(cl.get("opened", 0)) > 0, "it slit the cloth (%s)" % [cl])
	t.check(Kit.removed_n(res) == 0 and tor.alive_count == alive0, "and no wound (%d)" % Kit.removed_n(res))
	c.queue_free()


func _bloody(surf: ClothSurface) -> Vector2i:
	var k := Vector2i.ZERO   # (linen shown, of it soaked with blood)
	for s in surf.n:
		if surf.has(s, ClothSurface.LINEN):
			k += Vector2i(1, int(surf.has(s, ClothSurface.EDGE)))
	return k


## The linen round a wound is soaked with his blood; where only the cloth was torn it stays clean (a slit beside another slit
## too: its flap is cut out of cells that were the first one's frayed edge).
func test_only_a_wound_soaks_the_linen() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	var took := 0
	for up: float in [0.12, 0.1, 0.14]:
		took += Kit.removed_n(Kit.strike(f, f.torso, src, "cut", "air", Kit.light_cut_J("air", 15.0), up))
	var torn := _bloody(ClothLayer.surface(f.torso, false))
	t.check(took == 0 and torn.x > 0 and torn.y == 0, "three slits, no wound: clean linen (%d voxels, %d shown, %d bloody)" % [took, torn.x, torn.y])
	took = Kit.removed_n(Kit.strike(f, f.torso, src, "blunt", "earth", 36.0, -0.12))
	var hurt := _bloody(ClothLayer.surface(f.torso, false))
	t.check(took > 0 and hurt.y > 0, "a wound: the linen round it is bloody (%d voxels, %d cells)" % [took, hurt.y])
	c.queue_free()
