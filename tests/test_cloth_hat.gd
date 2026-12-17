extends Node
## (Clothes, docs/tech/clothes.md 2.9, 7.13, 7.14) The hat and the boots. A point through the hat holes it and the hat stays
## on; a blade through the tip takes the tip off (it falls); fire on the brim burns the felt. A landing scuffs the boots
## (wear, no hole); fire on a boot burns through slowly (leather), then the leg's flesh burns. Real hits only (SpellHits,
## ClothLayer.sweep as a blade spell passing calls it, the landing's own blow).

var t
const Kit := preload("res://tests/cloth_kit.gd")


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## The world point of the middle of the hat's region `r`.
static func _hat_at(h: ClothSurface, r: int) -> Vector3:
	var mid := Vector3.ZERO
	var k := 0
	for s in h.lay.n:
		if ClothLayout.region(h.lay.cl[s]) == r:
			mid += h.lay.pos[s]
			k += 1
	return h.mi.global_transform * (mid / float(maxi(1, k)))


static func _gone(h: ClothSurface, r := -1) -> int:
	var k := 0
	for s in h.lay.n:
		if h.has(s, ClothSurface.GONE) and (r < 0 or ClothLayout.region(h.lay.cl[s]) == r):
			k += 1
	return k


func test_the_hat_holed_cut_and_burnt() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var w: Wizard = c.wizards[1]
	var f := w.f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	var h := ClothLayer.hat_surface(f)
	# A point through the crown.
	var crown := _hat_at(h, ClothLayout.R_HAT_CROWN)
	var res := Kit.strike(f, f.head, src, "stab", "ice", 2.0, crown.y - f.head.global_position.y)
	print("     a point through the crown: %s, hat gone %d, flown %s" % [res.get("cloth"), _gone(h), w.hat.flown])
	t.check(_gone(h) > 0 and not w.hat.flown, "a hole in the hat, the hat still on")
	# A blade's arc through the tip.
	var tip := _hat_at(h, ClothLayout.R_HAT_TIP)
	var way := (tip - src)
	way.y = 0.0
	way = way.normalized()
	var sp0 := ClothLayer.current.spawned
	var n := ClothLayer.sweep(f, tip - way * 0.3, tip + way * 0.3, 0.01, "cut", 0.0, way.cross(Vector3.UP) * 0.3)
	var tip_n := 0
	for s in h.lay.n:
		if ClothLayout.region(h.lay.cl[s]) == ClothLayout.R_HAT_TIP:
			tip_n += 1
	print("     a blade through the tip: %d cells, tip gone %d of %d, pieces +%d" % [n, _gone(h, ClothLayout.R_HAT_TIP), tip_n, ClothLayer.current.spawned - sp0])
	t.check(_gone(h, ClothLayout.R_HAT_TIP) > tip_n / 3 and ClothLayer.current.spawned > sp0, "the tip is cut off and falls")
	t.check(not w.hat.flown, "the hat stays on")
	# Fire on the brim.
	# (The brim's edge toward the caster: a ring's middle is inside his head.)
	var brim := Vector3.ZERO
	var best := -INF
	for s in h.lay.n:
		if ClothLayout.region(h.lay.cl[s]) == ClothLayout.R_HAT_BRIM:
			var wp: Vector3 = h.mi.global_transform * h.lay.pos[s]
			var d := (wp - f.head.global_position).dot((src - f.head.global_position).normalized())
			if d > best:
				best = d
				brim = wp
	var g0 := _gone(h, ClothLayout.R_HAT_BRIM)
	var e := Kit.ev("burn", "fire", brim, Vector3(1, 0, 0), 0.0)
	SpellHits.apply(e, f, f.head)
	await _steps(120)
	print("     fire on the brim: burning %s, brim gone %d -> %d" % [ClothLayer.burning(f), g0, _gone(h, ClothLayout.R_HAT_BRIM)])
	t.check(_gone(h, ClothLayout.R_HAT_BRIM) > g0, "the brim burns")
	c.queue_free()


func test_boots_scuff_on_a_landing_and_burn_slowly() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	# The landing's blow on his shins (Fighter._land_hard: what landing hard from a fall calls).
	f._land_hard(6.5)
	await _steps(2)
	var scuffed := 0
	var holed := 0
	for p: VoxelPart in f.parts:
		var s := ClothLayer.surface(p, false)
		if s == null:
			continue
		for cc in s.n:
			if ClothLayout.cls(s.lay.cl[cc]) == ClothLayout.BOOT:
				if s.char_of(cc) > 0.0:
					scuffed += 1
				if s.opened(cc):
					holed += 1
	print("     a landing: boot cells scuffed %d, opened %d" % [scuffed, holed])
	t.check(scuffed > 0, "the boots scuffed (%d cells)" % scuffed)
	t.check(Kit.hollow_faults(f).is_empty(), "and holed only where the landing hurt him (%d)" % holed)
	# Fire on a boot's shaft, and on the robe of his thigh: the leather burns far slower.
	var shin := Kit.part_named(f, "shinL")
	var thigh := Kit.part_named(f, "thighR")
	var L := ClothLayout.of_part(shin)
	var bs := ClothLayer.surface(shin)
	var mid := Vector3.ZERO
	var k := 0
	var boot0 := 0
	for s in L.n:
		if ClothLayout.cls(L.cl[s]) == ClothLayout.BOOT:
			if bs.opened(s):
				boot0 += 1
			elif ClothLayout.region(L.cl[s]) == ClothLayout.R_SHAFT:
				mid += L.pos[s]
				k += 1
	mid /= float(maxi(1, k))
	var boot_at := shin.global_transform * mid
	var robe0 := Kit.opened(thigh)
	SpellHits.apply(Kit.ev("burn", "fire", boot_at, Vector3(1, 0, 0), 0.0), f, shin)
	Kit.strike(f, thigh, src, "burn", "fire", 0.0, 0.0)
	await _steps(120)
	var boot_gone := -boot0
	for s in bs.n:
		if ClothLayout.cls(bs.lay.cl[s]) == ClothLayout.BOOT and bs.opened(s):
			boot_gone += 1
	var robe_gone := Kit.opened(thigh) - robe0
	print("     after 1 s of fire: boot cells burnt through %d, robe cells %d" % [boot_gone, robe_gone])
	t.check(robe_gone > boot_gone * 2, "the leather burns far slower than the robe (%d vs %d)" % [boot_gone, robe_gone])
	var alive0 := shin.alive_count
	var n := 0
	while shin.alive_count == alive0 and not shin.spots.any(func(s): return s.kind == "fire" and s.t > 0.0) and n < 120 * 6:
		await _steps(10)
		n += 10
	print("     the leg's flesh catches after %.2f s more" % (float(n) / 120.0))
	t.check(shin.alive_count < alive0 or shin.spots.any(func(s): return s.kind == "fire" and s.t > 0.0), "then the leg's flesh burns")
	c.queue_free()
