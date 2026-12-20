extends Node
## (Clothes, docs/tech/clothes.md 2.8, 7.12) Ice freezes the robe stiff: a cold spell then a blunt one (earth) on the same
## spot shatters the frozen cloth into rigid pieces of ice; a blade on frozen cloth cracks it (no flap); a soaked robe
## freezes at once. Every hit is a real one (SpellHits.apply).

var t
const Kit := preload("res://tests/cloth_kit.gd")


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


static func _frozen(p: VoxelPart) -> int:
	var s := ClothLayer.surface(p, false)
	var k := 0
	if s != null:
		for c in s.n:
			if s.has(c, ClothSurface.FROZEN):
				k += 1
	return k


func test_frozen_cloth_shatters_on_a_blunt_blow() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	var tor := f.torso
	var r := Kit.strike(f, tor, src, "blunt", "ice", 0.0, 0.05)
	var fz := _frozen(tor)
	t.check((r.side as Array).has("cold") and fz > 0, "cold freezes his robe stiff (%d cells)" % fz)
	var sp0 := ClothLayer.current.spawned
	var r2 := Kit.strike(f, tor, src, "blunt", "earth", 20.0, 0.05)
	var ice := 0
	for pc in ClothLayer.current.pieces:
		if is_instance_valid(pc) and pc.kind == "ice":
			ice += 1
	print("     frozen %d; earth blow: cloth %s, ice pieces %d, frozen left %d" % [fz, r2.get("cloth"), ice, _frozen(tor)])
	t.check(((r2.get("cloth", {}) as Dictionary).get("ops", []) as Array).has("shatter") and ice > 0 and ClothLayer.current.spawned > sp0, "a blunt blow shatters it into pieces of ice")
	t.check(_frozen(tor) < fz, "the frozen cloth there is gone")
	t.check(Kit.hollow_faults(f).is_empty(), "never hollow: the linen under it")
	c.queue_free()


func test_a_blade_on_frozen_cloth_cracks_it_and_wet_cloth_freezes_at_once() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	var tor := f.torso
	Kit.strike(f, tor, src, "blunt", "ice", 0.0, 0.12)
	var seq0 := ClothFlap._seq
	var res := Kit.strike(f, tor, src, "cut", "air", Kit.light_cut_J("air", 15.0), 0.12)
	var surf := ClothLayer.surface(tor, false)
	var cracked := 0
	for s in surf.n:
		if surf.opened(s) and surf.frost_of(s) >= Tuning.f("cloth.crack_frost") - 0.01:
			cracked += 1
	print("     a cut on frozen cloth: %s, flaps made %d, cracked cells %d" % [res.get("cloth"), ClothFlap._seq - seq0, cracked])
	t.check(int((res.get("cloth", {}) as Dictionary).get("opened", 0)) > 0 and cracked > 0, "the blade cracks the frozen cloth")
	t.check(ClothFlap._seq == seq0, "no flap: frozen cloth does not hang")
	# A soaked spot, then a weak cold: frozen at once.
	var thigh := Kit.part_named(f, "thighL")
	Kit.strike(f, thigh, src, "blunt", "water", 0.0, 0.0)
	var e := Kit.ev("blunt", "ice", Kit.face(thigh, src), Vector3(1, 0, 0), 0.0)
	e.heat = -0.2
	SpellHits.apply(e, f, thigh)
	print("     soaked thigh, a weak cold: frozen %d" % _frozen(thigh))
	t.check(_frozen(thigh) > 0, "wet cloth freezes at once, even in a weak cold")
	c.queue_free()
