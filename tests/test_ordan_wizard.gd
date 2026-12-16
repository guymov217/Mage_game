extends Node
## Ordan's wizard body (scripts/ordan/wizard.gd) on Wrecksmith's: drawn in the detailed look (Physique "human", never the
## classic or strong blocks: Guy's standing order); he stands in the duelling stance for 6 s; under whatever he wears the
## body is whole and never hollow (Guy's standing order): flesh, bones that crack, break and sever, and the organs (brain,
## heart, lungs, spine, guts, arteries), counted in the trunk and the head; a cut opens onto flesh and bone, a stab in the
## heart kills as in Wrecksmith, and a broken arm comes off in a second stage. Physique.forced is put back to "" after every
## test. (His look, WizardLook, gets its own tests with the look.)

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

func _wizard(h: Node3D) -> Wizard:
	return Wizard.spawn(h, Vector3(-6, 0, 0), Vector3(6, 0, 0), Color.hex(Tuning.i("look.robe_a_hex") << 8 | 0xff), 0, "ice")

func _done(h: Node3D) -> void:
	h.queue_free()
	Physique.forced = ""

func _key(p: VoxelPart, i: int) -> Vector3i:
	return Vector3i(p.fx[i], p.fy[i], p.fz[i])

## The voxels of `p` that are alive and have all six neighbours alive (inside the shell).
func _inner(p: VoxelPart) -> Dictionary:
	var at := {}
	for i in p.fx.size():
		if p.alive[i]:
			at[_key(p, i)] = i
	var out := {}
	for k in at:
		var c: Vector3i = k
		if at.has(c + Vector3i.RIGHT) and at.has(c + Vector3i.LEFT) and at.has(c + Vector3i.UP) and at.has(c + Vector3i.DOWN) and at.has(c + Vector3i.FORWARD) and at.has(c + Vector3i.BACK):
			out[at[k]] = true
	return out

func _of(p: VoxelPart, organ: int) -> int:
	var n := 0
	for i in p.organ.size():
		if p.organ[i] == organ and p.alive[i]:
			n += 1
	return n

func test_a_wizard_stands_six_seconds() -> void:
	var h := _court()
	var w := _wizard(h)
	var f := w.f
	await _steps(30)
	var y0 := f.torso.global_position.y
	var lo := y0
	var hi := y0
	for k in 720:
		await get_tree().physics_frame
		lo = minf(lo, f.torso.global_position.y)
		hi = maxf(hi, f.torso.global_position.y)
	t.check(f.alive and f.state == "stand", "he still stands after 6 s (%s)" % f.state)
	t.check(hi - lo < 0.05, "and does not sag or bob (torso y %.3f .. %.3f)" % [lo, hi])
	var fwd := f.torso.global_transform.basis.orthonormalized() * Vector3(0, 0, 1)
	t.check(fwd.x > 0.8, "facing the other spawn, +x (%.2f)" % fwd.x)
	t.check(f.weapons.R != null and String(f.weapons.R.design.get("name", "")) == "Oak wand", "the wand in his right hand")
	t.check(w.tip().y > 0.6, "its tip held out at hand height (%.2f m)" % w.tip().y)
	_done(h)

func test_he_is_drawn_in_the_detailed_look_never_the_blocks() -> void:
	var h := _court()
	var w := _wizard(h)
	var f := w.f
	var style := String(f.get_meta("physique", ""))
	t.check(style == "human", "drawn in Physique human (%s)" % style)
	var fine := 0
	for p: VoxelPart in f.parts:
		if p.fine.has("body"):
			fine += 1
	t.check(fine >= 8, "his trunk and limbs are FineBody parts (%d)" % fine)
	# Even when the player's graphics setting would pick the strong blocks (low quality), the wizard is detailed.
	Physique.forced = ""
	Save.set_value("settings", {"quality": "low"})
	t.eq(Physique.current(), "strong", "(low graphics would pick the blocks for a gladiator)")
	var w2 := Wizard.spawn(h, Vector3(6, 0, 0), Vector3(-6, 0, 0), Color(0.4, 0.2, 0.2), 1, "fire")
	t.eq(String(w2.f.get_meta("physique", "")), "human", "a wizard is detailed even on low graphics")
	_done(h)

func test_his_body_is_never_hollow_organs_and_bones_counted() -> void:
	var h := _court()
	var w := _wizard(h)
	var f := w.f
	var tor := f.torso
	var counts := {}
	for o in [Anatomy.HEART, Anatomy.LUNG_R, Anatomy.LUNG_L, Anatomy.LIVER, Anatomy.STOMACH, Anatomy.GUTS, Anatomy.SPINE, Anatomy.RIBS, Anatomy.PELVIS]:
		counts[Anatomy.organ_name(o) + str(o)] = _of(tor, o)
		t.check(_of(tor, o) >= 8, "the trunk has its %s (%d voxels)" % [Anatomy.organ_name(o), _of(tor, o)])
	t.check(_of(f.head, Anatomy.BRAIN) >= 40 and _of(f.head, Anatomy.SKULL) >= 100, "the head has its brain (%d) and skull (%d)" % [_of(f.head, Anatomy.BRAIN), _of(f.head, Anatomy.SKULL)])
	var art := 0
	for pn in ["torso", "thighR", "thighL", "upperArmR", "upperArmL"]:
		var p: VoxelPart = f.by_name[pn]
		for i in p.fx.size():
			if Anatomy.artery_at(pn, p.fx[i], p.fy[i], p.fz[i]):
				art += 1
	t.check(art > 50, "arteries at the throat, the groins and the armpits (%d voxels)" % art)
	var limb_bone := 0
	for pn in ["upperArmR", "forearmR", "thighL", "shinL"]:
		var p: VoxelPart = f.by_name[pn]
		var n := 0
		for i in p.fx.size():
			if p.bone[i] != 0:
				n += 1
		t.check(n > 10, "%s has its bone (%d)" % [pn, n])
		limb_bone += n
	# Most of the trunk is under the shell: flesh, not air.
	var inner_n := _inner(tor).size()
	t.check(inner_n > tor.fx.size() / 2, "the trunk is solid inside (%d of %d voxels under the shell)" % [inner_n, tor.fx.size()])
	print("     organs ", counts, " brain ", _of(f.head, Anatomy.BRAIN), " skull ", _of(f.head, Anatomy.SKULL), " arteries ", art, " limb bone ", limb_bone)
	_done(h)

func test_a_cut_on_his_arm_opens_onto_flesh_and_bone() -> void:
	var h := _court()
	var w := _wizard(h)
	var f := w.f
	await _steps(30)
	var arm: VoxelPart = f.by_name.upperArmR
	var inner0 := _inner(arm)
	var n0 := arm.alive_count
	var gt := arm.global_transform
	var bx := gt.basis.orthonormalized()
	arm.hp = 1000.0
	f.apply_hit(arm, {"impulse": 40.0, "type": "edge", "hardness": 0.9, "sharpness": 1.0, "point": gt * Vector3(arm.half_ext.x, 0.0, 0.0), "dir": -bx.x, "axis": bx.z, "edge": -bx.x, "weapon": true})
	await _steps(2)
	var inner1 := _inner(arm)
	var opened := 0
	var opened_robe := 0
	var opened_bone := 0
	for i in inner0:
		if arm.alive[i] and not inner1.has(i):
			opened += 1
			if int(arm.kinds[i]) == 1:
				opened_robe += 1
			if arm.bone[i] != 0:
				opened_bone += 1
	t.check(arm.alive_count < n0, "the cut takes voxels (%d -> %d)" % [n0, arm.alive_count])
	t.check(opened >= 10, "the cut lays open what was under the skin (%d voxels)" % opened)
	t.check(opened_robe == 0, "what it opens onto is flesh and bone, never more cloth (%d cloth)" % opened_robe)
	print("     cut opened %d inner voxels, %d of them bone" % [opened, opened_bone])
	_done(h)

func test_a_stab_in_the_heart_kills_him_as_in_wrecksmith() -> void:
	var h := _court()
	var w := _wizard(h)
	var f := w.f
	var why := []
	f.died.connect(func(_f, cause): why.append(cause))
	await _steps(30)
	var tor := f.torso
	var c := Vector3.ZERO
	var hv := []
	for i in tor.organ.size():
		if tor.organ[i] == Anatomy.HEART:
			hv.append(i)
	for i in hv:
		c += tor.local_of(i)
	c /= float(hv.size())
	var got := []
	var k := 0
	while not got.has("heart") and k < 8:
		tor.hp = 1000.0
		var gt := tor.global_transform
		var fwd := gt.basis.orthonormalized() * Vector3(0, 0, 1)
		var res: Dictionary = f.apply_hit(tor, {"impulse": 40.0, "type": "point", "hardness": 0.9, "sharpness": 0.9, "point": gt * Vector3(c.x, c.y, tor.half_ext.z), "dir": -fwd, "axis": -fwd})
		got += res.get("organs", [])
		k += 1
		await _steps(4)
	t.check(got.has("heart"), "the thrust reaches the heart (%d, %s)" % [k, got])
	var n := 0
	while f.alive and n < 120 * 10:
		await get_tree().physics_frame
		n += 1
	t.check(not f.alive and why.has("heart"), "the heart stops and he dies in seconds (%.1f s, %s)" % [n / 120.0, why])
	_done(h)

func test_a_broken_arm_drops_the_wand_and_comes_off_in_a_second_stage() -> void:
	var h := _court()
	var w := _wizard(h)
	var f := w.f
	await _steps(30)
	var fo: VoxelPart = f.arm.R.fore
	var k := 0
	while not fo.fractured and k < 8:
		fo.hp = 1000.0
		var gt := fo.global_transform
		var bz := gt.basis.orthonormalized() * Vector3(0, 0, 1)
		f.apply_hit(fo, {"impulse": 45.0, "type": "blunt", "hardness": 0.9, "heavy": 1.0, "point": gt * Vector3(0, 0, fo.half_ext.z), "dir": -bz})
		k += 1
		await _steps(4)
	t.check(fo.fractured and not fo.severed, "first the bone breaks, the arm still on (%d blows)" % k)
	t.check(f.weapons.R == null, "and the wand falls from the broken hand")
	var j := 0
	while not fo.severed and j < 16:
		fo.hp = 1000.0
		var gt2 := fo.global_transform
		var bx := gt2.basis.orthonormalized()
		f.apply_hit(fo, {"impulse": 60.0, "type": "edge", "hardness": 0.9, "sharpness": 1.0, "point": gt2 * Vector3(fo.half_ext.x, 0.0, 0.0), "dir": -bx.x, "axis": bx.z, "edge": -bx.x, "weapon": true})
		j += 1
		await _steps(4)
	t.check(fo.severed, "then hard cuts take the broken arm off (%d cuts)" % j)
	_done(h)
