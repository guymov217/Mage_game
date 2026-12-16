extends Node
## A crater is torn, not turned (the owner, of a giant's leg under an anvil: "such a perfect, symmetrical amputation, it looks absurd", "the lower part looks like a hollow cylinder", "mostly from the anvil but not
## only"): the voxels a crushing blow, a blast or a blunt blow takes about a point were a sphere to the voxel, and a limb it cut through was cut by a bowl turned on a lathe. Fighter._ragged takes them to a radius
## that wanders with the place (a smooth noise, RAG_AMP of the radius in and out), a bone a little less far, and a small crater (a bite's) as round as it was.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## A giant (the cyclops, S 2.6) standing still, his thinking taken out.
func _giant(seed_n := 5) -> Array:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": seed_n, "decrees": [], "hazards": []})
	m.me.f.teleport(Vector3(14, 0, 14))
	var e = m.spawn_fighter(m.enemy_spec({"e": "cyclops", "boss": true}, 0, 1))
	e.erase("bot")
	e.drive = func(_e): return {}
	var v: Fighter = e.f
	v.teleport(Vector3(0, 0.1, 0))
	await _steps(150)
	return [m, v]

func _free(m: Match) -> void:
	m.queue_free()
	await _steps(2)
	Fighter.ragged_on = true

## How many of the voxels `a` are not in `b`, and how many of `b` not in `a`.
func _apart(a: PackedInt32Array, b: PackedInt32Array) -> int:
	var inb := {}
	for i in b:
		inb[i] = true
	var ina := {}
	for i in a:
		ina[i] = true
	var n := 0
	for i in a:
		if not inb.has(i):
			n += 1
	for i in b:
		if not ina.has(i):
			n += 1
	return n

func test_a_big_crater_wanders_off_the_sphere_and_takes_as_much() -> void:
	var s: Array = await _giant()
	var part: VoxelPart = (s[1] as Fighter).by_name["thighR"]
	var vs: float = part.vf * part.part_scale
	var sum_sphere := 0
	var sum_torn := 0
	var worst := 1.0
	for r_vox in [3.5, 4.5, 5.5]:   # (a giant's thigh is eight voxels across: the voxels are his size)
		for y in [-0.5, 0.0, 0.5]:
			var c := Vector3(part.half_ext.x, part.half_ext.y * y, 0.0)
			var r: float = r_vox * vs
			var sphere := part.voxels_within(c, r)
			var torn: PackedInt32Array = Fighter._ragged(part, c, r)
			var share := float(_apart(sphere, torn)) / maxf(1.0, float(sphere.size()))
			worst = minf(worst, share)
			sum_sphere += sphere.size()
			sum_torn += torn.size()
			t.check(share >= 0.1, "a crater %.1f voxels in radius at %.1f of the thigh is not the sphere: %.0f%% of its voxels differ (%d of %d)" % [r_vox, y, 100.0 * share, _apart(sphere, torn), sphere.size()])
			t.check(float(torn.size()) > 0.55 * float(sphere.size()) and float(torn.size()) < 1.45 * float(sphere.size()), "and takes much as much (%d against %d voxels)" % [torn.size(), sphere.size()])
	var vol := float(sum_torn) / maxf(1.0, float(sum_sphere))
	t.check(vol > 0.78 and vol < 1.3, "on the whole as much: %.0f%% of what the spheres take (%d against %d voxels)" % [100.0 * vol, sum_torn, sum_sphere])
	await _free(s[0])

func test_the_same_place_is_torn_the_same_way_and_another_place_another_way() -> void:
	var s: Array = await _giant()
	var part: VoxelPart = (s[1] as Fighter).by_name["thighR"]
	var vs: float = part.vf * part.part_scale
	var r := 4.5 * vs
	var c := Vector3(part.half_ext.x, 0.0, 0.0)
	var a: PackedInt32Array = Fighter._ragged(part, c, r)
	var b: PackedInt32Array = Fighter._ragged(part, c, r)
	t.check(a == b and a.size() > 30, "torn twice at the same place of the same part it is torn alike (%d voxels)" % a.size())
	var other: PackedInt32Array = Fighter._ragged(part, Vector3(part.half_ext.x, part.half_ext.y * 0.5, 0.0), r)
	var sphere_o := part.voxels_within(Vector3(part.half_ext.x, part.half_ext.y * 0.5, 0.0), r)
	t.check(_apart(other, sphere_o) > 0 and other != a, "and another place is torn another way")
	await _free(s[0])

func test_a_small_crater_is_round_as_it_was_and_the_tear_can_be_lifted() -> void:
	var s: Array = await _giant()
	var part: VoxelPart = (s[1] as Fighter).by_name["thighR"]
	var vs: float = part.vf * part.part_scale
	var c := Vector3(part.half_ext.x, 0.0, 0.0)
	var small := 2.0 * vs
	t.check(Fighter._ragged(part, c, small) == part.voxels_within(c, small), "a crater two voxels across is the sphere (a bite's)")
	Fighter.ragged_on = false
	var big := 4.5 * vs
	t.check(Fighter._ragged(part, c, big) == part.voxels_within(c, big), "with the tear lifted a big one is the sphere again")
	await _free(s[0])

## The anvil's own blow on a giant's thigh (the owner's Polyphemus), through Fighter.apply_hit as Throwables makes it: what it takes with the tear, and without: not the same voxels, as much, and the
## leg is as cut through as it was (a tear is not a lesser blow).
func _anvil(ragged: bool) -> Dictionary:
	Fighter.ragged_on = ragged
	var s: Array = await _giant()
	var v: Fighter = s[1]
	var part: VoxelPart = v.by_name["thighR"]
	var alive0 := part.alive.duplicate()
	var n0 := part.alive_count
	part.hp = 100000.0
	var gt := part.global_transform
	var bx := gt.basis.orthonormalized() * Vector3(1, 0, 0)
	var at_l := Vector3(part.half_ext.x, 0.0, 0.0)
	var J := 75.0
	var crush := minf(0.4, 0.08 + J * 0.0036) * sqrt(float(v.S))
	v.apply_hit(part, {"impulse": J, "type": "blunt", "hardness": 1.0, "point": gt * at_l, "dir": -bx, "crush": crush, "heavy": clampf(J / 60.0, 0.0, 1.0), "mangle": true})
	await _steps(3)
	var gone := PackedInt32Array()
	for i in alive0.size():
		if alive0[i] == 1 and part.alive[i] != 1:
			gone.append(i)
	var out := {"gone": gone, "n0": n0, "alive": part.alive_count, "off": part.severed, "hangs": part.hanging}
	await _free(s[0])
	return out

func test_an_anvil_on_a_giants_thigh_takes_a_torn_hole_not_a_bowl() -> void:
	var torn: Dictionary = await _anvil(true)
	var round_: Dictionary = await _anvil(false)
	var tg: PackedInt32Array = torn.gone
	var rg: PackedInt32Array = round_.gone
	var apart := _apart(tg, rg)
	var share := float(apart) / maxf(1.0, float(rg.size()))
	var vol := float(tg.size()) / maxf(1.0, float(rg.size()))
	print("   anvil on a giant's thigh: round %d voxels, torn %d, %d apart (%.0f%%); torn off %s hangs %s, round off %s hangs %s" % [rg.size(), tg.size(), apart, 100.0 * share, str(torn.off), str(torn.hangs), str(round_.off), str(round_.hangs)])
	t.check(rg.size() > 500, "the anvil takes a great crater of the thigh (%d voxels)" % rg.size())
	t.check(share >= 0.1, "torn, %.0f%% of its voxels are not the round one's (%d of %d)" % [100.0 * share, apart, rg.size()])
	t.check(vol > 0.75 and vol < 1.3, "and it takes as much (%d against %d voxels)" % [tg.size(), rg.size()])
	t.check(bool(torn.off) == bool(round_.off) or bool(torn.hangs) == bool(round_.hangs) or bool(torn.off) or bool(torn.hangs), "and the leg is not the less cut through for it (off %s, hangs %s; round: off %s, hangs %s)" % [str(torn.off), str(torn.hangs), str(round_.off), str(round_.hangs)])
