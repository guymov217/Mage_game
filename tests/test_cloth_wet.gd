extends Node
## (Clothes, docs/tech/clothes.md 2.8, 7.11) Water soaks the robe: soaked cloth does not catch (fire on it steams and dries
## it a little) until it has dried; water on a burning robe puts it out; a soaked wizard is pushed less and lands harder.
## Every hit is a real one (SpellHits.apply).

var t
const Kit := preload("res://tests/cloth_kit.gd")


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func test_a_wet_robe_does_not_catch_until_it_dries() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	var tor := f.torso
	var r := Kit.strike(f, tor, src, "blunt", "water", 0.0, 0.05)
	t.check((r.side as Array).has("wet"), "water on him")
	var surf := ClothLayer.surface(tor, false)
	var wet := 0
	for s in surf.n:
		if surf.wet_of(s) > 0.0:
			wet += 1
	t.check(wet > 0, "his robe is soaked there (%d cells)" % wet)
	var k := 0
	var caught := false
	while not caught and k < 20:
		Kit.strike(f, tor, src, "burn", "fire", 0.0, 0.05)
		caught = ClothLayer.burning(f)
		k += 1
		await _steps(2)
	print("     soaked: %d cells; fire hits before it caught: %d" % [wet, k])
	t.check(k >= 3, "the first fire only steams it (%d hits to catch)" % k)
	t.check(caught, "and once dried it burns")
	# Water on the burning robe: out.
	Kit.strike(f, tor, src, "blunt", "water", 0.0, 0.05)
	await _steps(2)
	t.check(not ClothLayer.burning(f), "water puts the burning robe out")
	c.queue_free()


func test_a_soaked_wizard_is_pushed_less_and_lands_harder() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	t.check(is_equal_approx(ClothLayer.push_k(f), 1.0) and is_equal_approx(ClothLayer.fall_k(f), 1.0), "dry: pushed and landing as ever")
	for p in [f.torso, Kit.part_named(f, "thighL"), Kit.part_named(f, "thighR"), Kit.part_named(f, "shinL"), Kit.part_named(f, "shinR")]:
		for up in [-0.1, 0.1]:
			Kit.strike(f, p, src, "blunt", "water", 0.0, up)
	var soak := ClothLayer.soak_k(f)
	var e := Kit.ev("push", "air", Kit.face(f.torso, src), (f.torso.global_position - src).normalized() * 10.0, 1.0)
	var expected := KnockbackModel.hit_P(e.momentum() * ClothLayer.push_k(f), Knockback.event_k(e), f.in_air())
	var start := c.knock.record.size()
	c.hits.push(e, f, f.torso)
	c.hits.drain()
	t.eq(c.knock.record.size(), start + 1, "one queued push on the soaked robe")
	if c.knock.record.size() > start:
		t.check(absf(float(c.knock.record.back().P) - expected) < 0.01, "the actual point push includes the wet factor once")
	print("     soaked %.2f: push x %.3f, fall x %.3f" % [soak, ClothLayer.push_k(f), ClothLayer.fall_k(f)])
	t.check(soak > 0.05, "his robe soaked (%.2f)" % soak)
	t.check(ClothLayer.push_k(f) < 1.0 and is_equal_approx(ClothLayer.push_k(f), 1.0 - Tuning.f("cloth.wet_push_k") * soak), "pushed less")
	t.check(ClothLayer.fall_k(f) > 1.0, "lands harder")
	c.queue_free()
