extends Node
## Wrecksmith's inner-flesh, torn-off and bleed-out rules on the wizard (Guy's standing order: never hollow; the
## physics-layer port keeps test_inner_flesh, test_torn_off, test_bleed_out passing on the wizard body). Each test the
## gladiators' suite asks of a man, asked of the robed wizard in the detailed look: a whole wizard draws no flesh; a
## stab in his nape draws the inside of his trunk as flesh; a forearm blasted to shreds comes off; a cut artery in his
## thigh bleeds him, and run dry he dies of it ("bleed"). Physique.forced is put back after each test.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _court() -> Node3D:
	var h := Node3D.new()
	add_child(h)
	var fl := StaticBody3D.new()
	fl.collision_layer = VoxelPart.LAYER_WORLD
	fl.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(30, 1, 30)
	cs.shape = bs
	fl.add_child(cs)
	h.add_child(fl)
	fl.position = Vector3(0, -0.5, 0)
	Wizard.stage(h, true)
	return h

func _wizard(h: Node3D, id := "scholar") -> Wizard:
	var robe := Color.html(String(WizardLook.identity(id).get("robe_hex", "#4a4f63")))
	return Wizard.spawn(h, Vector3(-6, 0, 0), Vector3(6, 0, 0), robe, 0, "ice", "Wizard " + id, id)

func _done(h: Node3D) -> void:
	h.queue_free()
	Physique.forced = ""

func _on(p: VoxelPart) -> bool:
	return bool(p.fine.get("inner_on", false))

## The voxel of `p` nearest `at` (world).
func _nearest(p: VoxelPart, at: Vector3) -> Vector3:
	var lps := p.local_positions()
	var best := INF
	var out := at
	for i in lps.size():
		if p.alive[i] != 1:
			continue
		var w: Vector3 = p.global_transform * (lps[i] as Vector3)
		if w.distance_to(at) < best:
			best = w.distance_to(at)
			out = w
	return out

func test_a_whole_wizard_draws_no_flesh_and_a_stab_in_his_nape_draws_his_inside_as_flesh() -> void:
	var h := _court()
	var w := _wizard(h)
	var f := w.f
	await _steps(30)
	var on := []
	for p: VoxelPart in f.parts:
		if _on(p):
			on.append(String(p.part_name))
	t.check(on.is_empty(), "no part of a whole wizard draws the underside of its skin as flesh %s" % [on])
	var back: Vector3 = -(f.torso.global_transform.basis * Vector3(0, 0, 1)).normalized()
	var at := _nearest(f.torso, f.head.global_position + back * 0.12 + Vector3(0, -0.14, 0))
	var n0 := f.torso.alive_count
	f.apply_hit(f.torso, {"impulse": 36.0, "type": "point", "hardness": 0.9, "sharpness": 1.0, "point": at, "dir": -back, "axis": -back, "weapon": true, "wsz": 1.0, "hand": 6.0})
	await get_tree().physics_frame
	t.check(f.torso.alive_count < n0, "the stab took flesh from his trunk, through the robe (%d -> %d)" % [n0, f.torso.alive_count])
	t.check(_on(f.torso), "his trunk, wounded, draws the underside of its skin (and robe) as flesh")
	_done(h)

func test_a_forearm_blasted_to_shreds_comes_off() -> void:
	var h := _court()
	var w := _wizard(h, "adept")
	var f := w.f
	await _steps(30)
	var fo: VoxelPart = f.arm.L.fore
	var n0 := fo.alive_count
	var k := 0
	while not fo.severed and k < 16:
		fo.hp = 1000.0
		var side := (fo.global_position - f.torso.global_position)
		side.y = 0.0
		side = side.normalized().rotated(Vector3.UP, float(k) * 2.4)   # (from all round it, not one side only)
		var p := fo.global_position + side * (maxf(fo.half_ext.x, fo.half_ext.z) + 0.02)
		f.apply_hit(fo, {"impulse": 30.0, "type": "blunt", "hardness": 0.6, "point": p, "dir": -side, "blast": p, "blast_r": 0.14, "blast_power": 40.0, "blast_radius": 1.0})
		k += 1
		await _steps(3)
	t.check(fo.severed, "his forearm, blasted to shreds (%d of %d voxels left), comes off (%d blasts)" % [fo.alive_count, n0, k])
	t.check(not f.torso.severed and not f.head.severed, "and his trunk and head are no limbs: they stay")
	_done(h)

func test_a_cut_artery_bleeds_him_and_he_dies_of_it() -> void:
	var h := _court()
	var w := _wizard(h, "master")
	var f := w.f
	var why := []
	f.died.connect(func(_f, cause): why.append(cause))
	await _steps(30)
	var th: VoxelPart = f.by_name.thighL
	var k := 0
	while th.artery <= 0.0 and k < 10 and not th.severed:
		th.hp = 1000.0
		var gt := th.global_transform
		var bz := gt.basis.orthonormalized()
		# (Inside of the thigh, where its artery runs, through the robe's skirt.)
		f.apply_hit(th, {"impulse": 40.0, "type": "edge", "hardness": 0.9, "sharpness": 1.0, "point": gt * Vector3(-th.half_ext.x * 0.4, -0.02 * k, th.half_ext.z), "dir": -bz.z, "axis": bz.x, "edge": -bz.z, "weapon": true})
		k += 1
		await _steps(3)
	t.check(th.artery > 0.0 or th.bleed > 0.0, "the cuts through his robe bleed (artery %.2f, bleeding %.2f, %d cuts)" % [th.artery, th.bleed, k])
	var b0 := f.blood
	await _steps(360)
	t.check(f.blood < b0, "he loses blood (%.1f -> %.1f in 3 s)" % [b0, f.blood])
	# Then bled the whole way, nothing run short (Wrecksmith's test_bleed_out: a dozen blades into his limbs, the
	# thighs and the upper arms, through the robe and the sleeves), and he dies of the blood he lost.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var limbs := []
	for p in f.parts:
		var pn := String(p.part_name)
		if pn.begins_with("thigh") or pn.begins_with("upperArm"):
			limbs.append(p)
	for c in 12:
		var part: VoxelPart = limbs[c % limbs.size()]
		if part.severed or not f.alive:
			continue
		var side := Vector3(1.0, rng.randf_range(-0.2, 0.4), rng.randf_range(-0.4, 0.4)).normalized()
		var at: Vector3 = part.global_position + PD.quat_of(part) * (side * part.half_ext * 0.95)
		var dir := (part.global_position - at).normalized()
		var axis := dir.cross(Vector3.UP).normalized()
		f.apply_hit(part, {"impulse": 25.0, "type": "edge", "hardness": 0.9, "sharpness": 0.9, "point": at, "dir": dir, "axis": axis, "edge": dir, "heavy": 0.6})
	var n := 0
	while f.alive and n < 120 * 60:
		await get_tree().physics_frame
		n += 1
	t.check(not f.alive and why.has("bleed"), "he bleeds to death, in %.1f s more (%s)" % [n / 120.0, why])
	t.check(f.blood <= 0.0, "of the blood he lost (%.1f left), none of it run short by the test" % f.blood)
	print("     bled out %.1f s after the dozen cuts (blood %.1f before the artery cut, %.1f left; %s)" % [n / 120.0, b0, f.blood, why])
	_done(h)
