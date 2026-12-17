extends Node
## The wizard's look (scripts/ordan/wizard_look.gd, wizard_hat.gd; tools/gen_wizard_body.py, gen_wizard_head.py):
## an entirely new character on Wrecksmith's detailed-look tech (Physique "human": FineBody / FineHead / FineSmooth),
## never the classic or strong blocks and never the gladiator (Guy's standing order). Each identity (the young adept,
## the scholar, the old master) builds in the detailed look with its own head and hat; the robe is cloth down to the
## shins; the pointed hat is his highest point and flies off on a hard blow; a cut through the robe tears the cloth and
## opens onto skin, fat, flesh and bone (never hollow); the same wizard is built the same each time (deterministic).
## Drawing only: the voxels, organs and bones under it are Wrecksmith's. Physique.forced is put back after each test.

var t

const ROBE_PAINT := 2   # tools/gen_wizard_body.py P_ROBE (palette slot 1, the robe's cloth)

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

func _wizard(h: Node3D, id: String, at := Vector3(-6, 0, 0)) -> Wizard:
	var robe := Color.html(String(WizardLook.identity(id).get("robe_hex", "#4a4f63")))
	return Wizard.spawn(h, at, at + Vector3(12, 0, 0), robe, 0, "ice", "Wizard " + id, id)

func _done(h: Node3D) -> void:
	h.queue_free()
	Physique.forced = ""

func _key(p: VoxelPart, i: int) -> Vector3i:
	return Vector3i(p.fx[i], p.fy[i], p.fz[i])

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

## The fine cells of part `p` painted `paint` (FineBody cells: ix, iy, iz, voxel x, y, z, shade, ao, paint).
func _painted(p: VoxelPart, paint: int) -> Array:
	var out := []
	if not p.fine.has("cells"):
		return out
	var cells: PackedInt32Array = p.fine.cells
	for s in cells.size() / FineBody.CELL:
		if cells[s * FineBody.CELL + 8] == paint:
			out.append(Vector3i(cells[s * FineBody.CELL + 3], cells[s * FineBody.CELL + 4], cells[s * FineBody.CELL + 5]))
	return out

func test_each_identity_builds_in_the_detailed_look_never_the_blocks() -> void:
	var h := _court()
	var ids := WizardLook.identities()
	t.check(ids.size() >= 3, "at least three identities (%s)" % [ids])
	var x := -6.0
	for id in ids:
		var w := _wizard(h, String(id), Vector3(x, 0, 4))
		x += 2.0
		var f := w.f
		var style := String(f.get_meta("physique", ""))
		t.check(style == "human", "%s: drawn in Physique human (%s)" % [id, style])
		t.check(style != "classic" and style != "strong", "%s: never the classic or strong blocks" % id)
		t.check(FineBody.is_wizard(String(f.build_pref).get_slice("~", 0)), "%s: a wizard's own build (%s), not a gladiator's" % [id, f.build_pref])
		t.check(not FineBody.BUILDS.has(String(f.build_pref)), "%s: none of the gladiators' builds" % id)
		var fine := 0
		for p: VoxelPart in f.parts:
			if p.fine.has("cells"):
				fine += 1
		t.check(fine >= 8, "%s: trunk and limbs drawn as FineBody (%d parts)" % [id, fine])
		t.eq(String(f.get_meta("own_head", "")), "wizard_" + String(id), "%s: his own head and face" % id)
		t.check(w.hat != null and w.hat.cell_count > 1000, "%s: his pointed hat (%d cells)" % [id, w.hat.cell_count if w.hat != null else 0])
	await _steps(10)
	_done(h)

func test_the_robe_is_cloth_down_to_the_shins() -> void:
	var h := _court()
	for id in WizardLook.identities():
		var w := _wizard(h, String(id))
		var f := w.f
		var tor := _painted(f.torso, ROBE_PAINT).size()
		var thigh := _painted(f.by_name.thighR, ROBE_PAINT).size()
		var shin: VoxelPart = f.by_name.shinR
		var low := shin.grid.y
		for c: Vector3i in _painted(shin, ROBE_PAINT):
			low = mini(low, c.y)
		# The shin is wholly below the knee: robe on it, down past the middle of the shin, is a robe to the shins.
		t.check(tor > 500 and thigh > 200, "%s: the robe over trunk and thighs (%d, %d cells)" % [id, tor, thigh])
		t.check(low < int(shin.grid.y * 0.6), "%s: the robe reaches below the knee, down the shin (lowest row %d of %d)" % [id, low, shin.grid.y])
		w.queue_free()
	_done(h)

func test_the_hat_is_his_highest_point() -> void:
	var h := _court()
	var w := _wizard(h, "adept")
	var f := w.f
	await _steps(60)
	var tip := w.hat.tip_world()
	var hi := -INF
	for p: VoxelPart in f.parts:
		if p.missing or p.severed:
			continue
		var gt := p.global_transform
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					hi = maxf(hi, (gt * Vector3(sx * p.half_ext.x, sy * p.half_ext.y, sz * p.half_ext.z)).y)
	t.check(tip.y > hi + 0.25, "the hat's tip (%.2f m) is well above the top of his body and head (%.2f m)" % [tip.y, hi])
	t.check(tip.y > w.tip().y, "and above the wand's tip (%.2f m)" % w.tip().y)
	_done(h)

func test_a_hard_blow_knocks_the_hat_off() -> void:
	var h := _court()
	var w := _wizard(h, "master")
	var f := w.f
	await _steps(240)
	t.check(not w.hat.flown, "the hat sits on his head as he stands (2 s)")
	var hd := f.head
	var p := hd.global_transform * Vector3(0.0, hd.half_ext.y * 0.9, hd.half_ext.z)
	var into := (hd.global_transform.basis.orthonormalized() * Vector3(0.0, -0.15, -1.0)).normalized()
	var res: Dictionary = f.apply_hit(hd, {"impulse": 45.0, "type": "blunt", "hardness": 0.6, "point": p, "dir": into, "weapon": true})
	print("     blow on the brow: dmg %.1f, hat plates %d of %d left" % [float(res.get("dmg", 0.0)), int(w.hat.ad.get("alive", -1)), (w.hat.ad.on as PackedByteArray).size()])
	await _steps(60)
	t.check(w.hat.flown, "a hard blow to the head knocks it off")
	var gap := w.hat.tip_world().distance_to(hd.global_position)
	t.check(gap > 0.2, "and it is off his head (%.2f m from it)" % gap)
	_done(h)

func test_a_cut_through_the_robe_tears_the_cloth_and_opens_skin_fat_flesh_bone() -> void:
	var h := _court()
	var w := _wizard(h, "scholar")
	var f := w.f
	await _steps(30)
	var th: VoxelPart = f.by_name.thighR
	var inner0 := _inner(th)
	var alive0 := th.alive.duplicate()
	var robe0 := {}
	for c: Vector3i in _painted(th, ROBE_PAINT):
		robe0[c] = true
	t.check(robe0.size() > 200, "his thigh is under the robe (%d cloth cells)" % robe0.size())
	var bone_open := 0
	var k := 0
	while bone_open == 0 and k < 6:
		th.hp = 1000.0
		var gt := th.global_transform
		var bz := gt.basis.orthonormalized()
		f.apply_hit(th, {"impulse": 45.0, "type": "edge", "hardness": 0.9, "sharpness": 1.0, "point": gt * Vector3(0.0, 0.0, th.half_ext.z), "dir": -bz.z, "axis": bz.x, "edge": -bz.z, "weapon": true})
		k += 1
		await _steps(3)
		var inner1 := _inner(th)
		bone_open = 0
		for i in inner0:
			if th.alive[i] and not inner1.has(i) and th.bone[i] != 0:
				bone_open += 1
	# What the cut took: the cloth over it torn, and its voxels' half cells skin, fat and the flesh under them.
	var g := th.grid
	var sub: PackedInt32Array = th.fine.sub
	var codes := [0, 0, 0, 0]
	var torn := 0
	var dead := {}
	for i in th.fx.size():
		if alive0[i] and not th.alive[i]:
			dead[_key(th, i)] = true
			var s := sub[(th.fx[i] * g.y + th.fy[i]) * g.z + th.fz[i]]
			for b in 8:
				codes[(s >> (2 * b)) & 3] += 1
	for c in robe0:
		if dead.has(c):
			torn += 1
	var flesh := 0
	var bone := 0
	var organ := 0
	var inner1b := _inner(th)
	for i in inner0:
		if th.alive[i] and not inner1b.has(i):
			if th.bone[i] != 0:
				bone += 1
			elif th.organ[i] != 0:
				organ += 1
			else:
				flesh += 1
	t.check(dead.size() > 0, "the cut takes voxels (%d, %d cuts)" % [dead.size(), k])
	t.check(torn > 0, "the robe's cloth over them is torn away (%d cloth cells)" % torn)
	t.check(codes[1] > 0 and codes[2] > 0 and codes[3] > 0, "under the cloth: skin %d, fat %d, flesh %d half cells" % [codes[1], codes[2], codes[3]])
	t.check(flesh > 0 and bone > 0, "and it opens onto flesh (%d) and bone (%d) voxels, never a hollow" % [flesh, bone])
	print("     cut through the robe: %d voxels, %d cloth cells torn; skin %d fat %d flesh %d; opened flesh %d bone %d organ %d" % [dead.size(), torn, codes[1], codes[2], codes[3], flesh, bone, organ])
	_done(h)

func test_the_same_wizard_is_built_the_same_each_time() -> void:
	var h := _court()
	var a := _wizard(h, "master", Vector3(-6, 0, 3))
	var b := _wizard(h, "master", Vector3(-6, 0, -3))
	t.eq(String(a.f.build_pref), String(b.f.build_pref), "the same build key")
	t.eq(a.hat.cell_count, b.hat.cell_count, "the same hat")
	var same := true
	for i in a.f.parts.size():
		var pa: VoxelPart = a.f.parts[i]
		var pb: VoxelPart = b.f.parts[i]
		if pa.fine.has("cells") != pb.fine.has("cells") or pa.fx.size() != pb.fx.size():
			same = false
		elif pa.fine.has("cells") and (pa.fine.cells as PackedInt32Array) != (pb.fine.cells as PackedInt32Array):
			same = false
	t.check(same, "the same cells, part by part")
	t.check(String(a.f.build_pref) != String(_wizard(h, "adept", Vector3(-3, 0, 0)).f.build_pref), "and another identity is another build")
	_done(h)

## The angle (degrees) of a part's line from hanging straight down (its -y in the world).
func _from_hanging(p: VoxelPart) -> float:
	var dn := p.global_transform.basis.orthonormalized() * Vector3.DOWN
	return rad_to_deg(acos(clampf(-dn.y, -1.0, 1.0)))

## He stands as his robe is cut for (data/wizard_identities.json "tailored_stance": the skirt hangs straight from his
## waist in that pose, tools/gen_wizard_body.py), his trunk upright and his wand arm up: a robe that pushes his own
## body about (a wide sleeve's shells did: he leant back and his arms hung) fails here. His sleeves are wide: the
## forearm's cloth stands out round it to near the sleeve's mouth as the identity has it.
func test_he_stands_in_the_stance_his_robe_is_cut_for_in_wide_sleeves() -> void:
	var tf := FileAccess.open(WizardLook.FILE, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(tf.get_as_text())
	var st: Dictionary = (parsed as Dictionary).get("tailored_stance", {})
	var tol := float(st.get("tolerance_deg", 4.0))
	for id in WizardLook.identities():
		var h := _court()
		var w := _wizard(h, String(id))
		await _steps(240)
		var f := w.f
		var lean := _from_hanging(f.torso)
		var fore := _from_hanging(f.by_name.forearmR)
		t.check(lean < 6.0, "%s: his trunk upright (%.1f degrees)" % [id, lean])
		t.check(fore > 60.0, "%s: his wand arm up (forearm %.1f degrees from hanging)" % [id, fore])
		for side in ["R", "L"]:
			var th := _from_hanging(f.by_name["thigh" + side])
			var sh := _from_hanging(f.by_name["shin" + side])
			t.check(absf(th - absf(float(st.thigh_deg))) < tol and absf(sh - absf(float(st.shin_deg))) < tol,
				"%s: thigh%s %.1f, shin %.1f degrees, as the skirt is cut for (%.1f, %.1f)" % [id, side, th, sh, absf(float(st.thigh_deg)), absf(float(st.shin_deg))])
		# The sleeve's width, off the build: how far the forearm's cloth stands out round its line.
		var p: VoxelPart = f.by_name.forearmR
		var cells: PackedInt32Array = p.fine.cells
		var vox := p.vf * p.part_scale
		var fsz := vox / 2.0
		var lo := -Vector3(p.grid) * vox * 0.5
		var reach := 0.0
		for s in cells.size() / FineBody.CELL:
			var q := lo + (Vector3(cells[s * FineBody.CELL], cells[s * FineBody.CELL + 1], cells[s * FineBody.CELL + 2]) + Vector3.ONE * 0.5) * fsz
			reach = maxf(reach, Vector2(q.x, q.z).length())
		var mouth := float((WizardLook.identity(String(id)).get("robe", {}) as Dictionary).get("sleeve", 0.0)) * p.part_scale
		t.check(reach > mouth * 0.75 and reach > 0.12 * p.part_scale, "%s: a wide sleeve (its cloth %.3f m off the arm's line; the mouth %.3f)" % [id, reach, mouth])
		_done(h)
		await _steps(2)
