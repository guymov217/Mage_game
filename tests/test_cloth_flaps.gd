extends Node
## (Clothes, docs/tech/clothes.md 2.6, 7.9) A long slit leaves a flap of the robe hanging from its uncut side: it stays on
## him and swings with the part; the 7th flap on a wizard tears his oldest off (cloth.flaps_per_wizard); a frozen flap
## holds its angle; a flap over his wand hand is torn off at once (it would hide the wand).

var t
const Kit := preload("res://tests/cloth_kit.gd")


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


static func _flaps(f: Fighter) -> Array:
	var out := []
	for s: ClothSurface in ClothLayer.surfaces_of(f):
		for x in s.flaps:
			if is_instance_valid(x) and not x.torn:
				out.append(x)
	return out


func test_a_long_slit_leaves_a_flap_that_hangs_on_him() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	var res := Kit.strike(f, f.torso, src, "cut", "air", Kit.light_cut_J("air", 15.0), 0.12)
	var fl := _flaps(f)
	print("     slit %s: flaps %d" % [res.get("cloth"), fl.size()])
	t.check(fl.size() == 1, "a long slit leaves one flap (%d)" % fl.size())
	if fl.is_empty():
		c.queue_free()
		return
	var flap: ClothFlap = fl[0]
	var far := 0.0
	var a0 := flap.ang
	for k in 12:
		await _steps(10)
		far = maxf(far, flap.centroid_world().distance_to(f.torso.global_position))
	print("     over 120 steps: farthest %.3f m from his trunk's middle, angle %.2f -> %.2f rad" % [far, a0, flap.ang])
	t.check(not flap.torn and far < 0.45, "it stays on him, with his trunk (%.3f m)" % far)
	t.check(absf(flap.ang) > 0.01, "and hangs: it swung off his chest under its weight (%.2f rad)" % flap.ang)
	c.queue_free()


func test_the_seventh_flap_tears_the_oldest_and_a_frozen_flap_holds() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	var cap := Tuning.i("cloth.flaps_per_wizard")
	var first: ClothFlap = null
	var got := false
	var made := 0
	var spots := [[f.torso, 0.18], [f.torso, 0.06], [f.torso, -0.06], [f.torso, -0.18], [f.arm.L.upper, 0.05], [f.arm.R.upper, 0.05], [Kit.part_named(f, "thighL"), 0.05], [Kit.part_named(f, "thighR"), 0.05], [f.torso, 0.0]]
	var froms := [src, src + Vector3(0.3, 0, 0), src - Vector3(0.3, 0, 0)]
	var k := 0
	while made <= cap and k < spots.size() * froms.size():
		var sp: Array = spots[k % spots.size()]
		var n0 := _flaps(f).size()
		var seq0 := ClothFlap._seq
		Kit.strike(f, sp[0], froms[k / spots.size()], "cut", "air", Kit.light_cut_J("air", 18.0), sp[1])
		if ClothFlap._seq > seq0:
			made += 1
			if not got:
				for x in _flaps(f):
					first = x
					got = true
					break
		k += 1
		await _steps(2)
	var now := _flaps(f)
	print("     flaps made %d, hanging %d (cap %d), first torn %s" % [made, now.size(), cap, got and (not is_instance_valid(first) or first.torn)])
	t.check(now.size() <= cap, "at most %d flaps hang on him (%d)" % [cap, now.size()])
	t.check(made > cap and got and (not is_instance_valid(first) or first.torn), "the next tore his oldest off (%d made)" % made)
	# Freeze one that hangs: its angle holds.
	if not now.is_empty():
		var fl: ClothFlap = now.back()
		var at := fl.centroid_world()
		var e := Kit.ev("blunt", "ice", at + Vector3(0, 0, 0.0), Vector3(1, 0, 0), 0.0)
		SpellHits.apply(e, f, fl.part)
		await _steps(2)
		var a0 := fl.ang
		await _steps(60)
		print("     frozen %s: angle %.3f -> %.3f" % [fl.frozen(), a0, fl.ang])
		t.check(fl.frozen() and is_equal_approx(fl.ang, a0), "a frozen flap holds its angle")
	c.queue_free()


func test_a_flap_over_the_wand_hand_tears_off_at_once() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var w: Wizard = c.wizards[1]
	var f := w.f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	var fo: VoxelPart = f.arm[w.wand_side()].fore
	var seq0 := ClothFlap._seq
	var res := Kit.strike(f, fo, src, "cut", "air", 30.0, 0.0)
	var hanging := 0
	var surf := ClothLayer.surface(fo, false)
	for x in surf.flaps:
		if is_instance_valid(x) and not x.torn:
			hanging += 1
	print("     wand forearm slit %s: flaps made %d, hanging %d" % [res.get("cloth"), ClothFlap._seq - seq0, hanging])
	t.check(hanging == 0, "no flap hangs over his wand hand")
	c.queue_free()
