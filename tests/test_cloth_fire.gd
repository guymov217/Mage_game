extends Node
## (Clothes, docs/tech/clothes.md 2.7, 7.10) Fire takes the robe before the skin: a fire spell on his robe lights the cloth
## (ClothLayer.burning, a glowing edge), the hole grows from the contact, and the flesh under it is untouched while the
## cloth over it is there; once the cloth is burnt through, the flesh there burns (a Fire spot, Fire.tick eats in). A band
## burnt across a sleeve's bell drops the bell below it as a burning piece. Every fire is a real one (SpellHits.apply).

var t
const Kit := preload("res://tests/cloth_kit.gd")


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


static func _fire_spots(p: VoxelPart) -> int:
	var k := 0
	for s in p.spots:
		if s.kind == "fire" and s.t > 0.0:
			k += 1
	return k


func test_the_robe_burns_before_the_skin() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	var tor := f.torso
	var alive0 := tor.alive_count
	var r := Kit.strike(f, tor, src, "burn", "fire", 0.0, 0.05)
	t.check((r.side as Array).has("burn") and ClothLayer.burning(f), "fire on his robe: the cloth catches (%s)" % [r.side])
	t.check(_fire_spots(tor) == 0, "and not his flesh, yet")
	await _steps(72)
	var g1 := Kit.opened(tor)
	t.check(tor.alive_count == alive0 and _fire_spots(tor) == 0, "the flesh under the cloth untouched while it burns away (%d gone, %d spots)" % [alive0 - tor.alive_count, _fire_spots(tor)])
	await _steps(72)
	var g2 := Kit.opened(tor)
	print("     cloth burnt through: %d at 0.6 s, %d at 1.2 s; flesh spots %d, voxels gone %d" % [g1, g2, _fire_spots(tor), alive0 - tor.alive_count])
	t.check(g2 > g1 and g1 > 0, "the hole grows from the contact (%d -> %d)" % [g1, g2])
	var surf := ClothLayer.surface(tor, false)
	var glow := 0
	for s in surf.n:
		if surf.has(s, ClothSurface.BURN):
			glow += 1
	t.check(glow > 0, "a glowing edge (%d cells)" % glow)
	var n := 0
	while _fire_spots(tor) == 0 and tor.alive_count == alive0 and n < 600:
		await _steps(10)
		n += 10
	print("     the flesh catches %.2f s after the robe" % (1.2 + float(n) / 120.0))
	t.check(_fire_spots(tor) > 0 or tor.alive_count < alive0, "then the flesh under the burnt patch burns")
	t.check(Kit.hollow_faults(f).is_empty(), "never hollow")
	c.queue_free()


func test_a_band_burnt_across_a_bell_drops_it_burning() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var fo: VoxelPart = f.arm.L.fore
	var mid := Kit.loose_mid(fo, ClothLayout.R_BELL_L)
	var at := fo.global_transform * mid
	var e := Kit.ev("burn", "fire", at, Vector3(1, 0, 0), 0.0)
	SpellHits.apply(e, f, fo)
	var spawned0 := ClothLayer.current.spawned
	var n := 0
	var burnt := false
	while n < 120 * 8 and not burnt:
		await _steps(10)
		n += 10
		for pc in ClothLayer.current.pieces:
			if is_instance_valid(pc) and pc.kind == "burn":
				burnt = true
	print("     bell burning: %d cells gone, burning piece after %.2f s: %s" % [Kit.loose_gone(fo), float(n) / 120.0, burnt])
	t.check(Kit.loose_gone(fo) > 0, "the bell burns away")
	t.check(burnt and ClothLayer.current.spawned > spawned0, "a band burnt across it drops the bell below as a burning piece")
	c.queue_free()
