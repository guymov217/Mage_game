extends Node
## Independent verifier's checks on the wizard (not the builder's): for EVERY identity the trunk, head and arms hold
## Wrecksmith's organs and bones (counted by organ/bone data, never by colour); a cut through the robe on the CHEST
## (not the thigh the builder tested) tears cloth cells and opens onto skin/fat/flesh half cells and inner flesh/bone/
## organ voxels; a severed limb is still drawn in the detailed look (no classic cube fallback on the piece); a wizard
## spawned while the player's setting is the "strong" blocks AND Physique.forced is empty is still detailed;
## two spawns of every identity give identical cell arrays (deterministic).

var t

const ROBE_PAINT := 2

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
	bs.size = Vector3(40, 1, 40)
	cs.shape = bs
	fl.add_child(cs)
	h.add_child(fl)
	fl.position = Vector3(0, -0.5, 0)
	Wizard.stage(h, true)
	return h

func _wizard(h: Node3D, id: String, at := Vector3(-6, 0, 0)) -> Wizard:
	var robe := Color.html(String(WizardLook.identity(id).get("robe_hex", "#4a4f63")))
	return Wizard.spawn(h, at, at + Vector3(12, 0, 0), robe, 0, "ice", "V " + id, id)

func _done(h: Node3D) -> void:
	h.queue_free()
	Physique.forced = ""

func _of(p: VoxelPart, organ: int) -> int:
	var n := 0
	for i in p.organ.size():
		if p.organ[i] == organ and p.alive[i]:
			n += 1
	return n

func _bone(p: VoxelPart) -> int:
	var n := 0
	for i in p.bone.size():
		if p.bone[i] != 0 and p.alive[i]:
			n += 1
	return n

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
		var all6 := true
		for d in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]:
			if not at.has(c + d):
				all6 = false
		if all6:
			out[at[k]] = true
	return out

func _painted(p: VoxelPart, paint: int) -> Dictionary:
	var out := {}
	if not p.fine.has("cells"):
		return out
	var cells: PackedInt32Array = p.fine.cells
	for s in cells.size() / FineBody.CELL:
		if cells[s * FineBody.CELL + 8] == paint:
			out[Vector3i(cells[s * FineBody.CELL + 3], cells[s * FineBody.CELL + 4], cells[s * FineBody.CELL + 5])] = true
	return out

func test_every_identity_has_organs_and_bones_in_trunk_head_and_arms() -> void:
	var h := _court()
	var x := -8.0
	for id in WizardLook.identities():
		var w := _wizard(h, String(id), Vector3(x, 0, 5))
		x += 3.0
		var f := w.f
		var tor := f.torso
		var line := "%s:" % id
		for o in [Anatomy.HEART, Anatomy.LUNG_R, Anatomy.LUNG_L, Anatomy.LIVER, Anatomy.STOMACH, Anatomy.GUTS, Anatomy.SPINE, Anatomy.RIBS, Anatomy.PELVIS]:
			t.check(_of(tor, o) >= 8, "%s trunk has %s (%d)" % [id, Anatomy.organ_name(o), _of(tor, o)])
			line += " %s=%d" % [Anatomy.organ_name(o), _of(tor, o)]
		t.check(_of(f.head, Anatomy.BRAIN) >= 40, "%s head has a brain (%d)" % [id, _of(f.head, Anatomy.BRAIN)])
		t.check(_of(f.head, Anatomy.SKULL) >= 100, "%s head has a skull (%d)" % [id, _of(f.head, Anatomy.SKULL)])
		line += " brain=%d skull=%d" % [_of(f.head, Anatomy.BRAIN), _of(f.head, Anatomy.SKULL)]
		for pn in ["upperArmR", "forearmR", "upperArmL", "forearmL"]:
			var p: VoxelPart = f.by_name[pn]
			t.check(_bone(p) > 10, "%s %s has bone (%d)" % [id, pn, _bone(p)])
			line += " %s.bone=%d" % [pn, _bone(p)]
		var inn := _inner(tor).size()
		t.check(inn > tor.fx.size() / 2, "%s trunk solid (%d of %d inner)" % [id, inn, tor.fx.size()])
		print("     ", line)
	_done(h)

func test_a_chest_cut_through_the_robe_opens_onto_flesh_bone_organs() -> void:
	var h := _court()
	for id in WizardLook.identities():
		var w := _wizard(h, String(id))
		var f := w.f
		await _steps(30)
		var tor := f.torso
		var robe0 := _painted(tor, ROBE_PAINT)
		t.check(robe0.size() > 300, "%s: chest under the robe (%d cloth cells)" % [id, robe0.size()])
		var inner0 := _inner(tor)
		var alive0 := tor.alive.duplicate()
		var k := 0
		var deep := 0
		while k < 5 and deep < 20:
			tor.hp = 1000.0
			var gt := tor.global_transform
			var bz := gt.basis.orthonormalized()
			f.apply_hit(tor, {"impulse": 45.0, "type": "edge", "hardness": 0.9, "sharpness": 1.0, "point": gt * Vector3(0.0, tor.half_ext.y * 0.25, tor.half_ext.z), "dir": -bz.z, "axis": bz.y, "edge": -bz.z, "weapon": true})
			k += 1
			await _steps(3)
			deep = 0
			var i1 := _inner(tor)
			for i in inner0:
				if tor.alive[i] and not i1.has(i):
					deep += 1
		var g := tor.grid
		var sub: PackedInt32Array = tor.fine.sub
		var codes := [0, 0, 0, 0]
		var dead := {}
		for i in tor.fx.size():
			if alive0[i] and not tor.alive[i]:
				dead[_key(tor, i)] = true
				var s := sub[(tor.fx[i] * g.y + tor.fy[i]) * g.z + tor.fz[i]]
				for b in 8:
					codes[(s >> (2 * b)) & 3] += 1
		var torn := 0
		for c in robe0:
			if dead.has(c):
				torn += 1
		var bone := 0
		var organ := 0
		var flesh := 0
		var i2 := _inner(tor)
		for i in inner0:
			if tor.alive[i] and not i2.has(i):
				if tor.bone[i] != 0:
					bone += 1
				elif tor.organ[i] != 0:
					organ += 1
				else:
					flesh += 1
		t.check(dead.size() > 0 and torn > 0, "%s: the chest cut takes voxels (%d) and tears robe cells (%d)" % [id, dead.size(), torn])
		t.check(codes[1] > 0 and codes[3] > 0, "%s: under the cloth skin (%d) fat (%d) flesh (%d) half cells" % [id, codes[1], codes[2], codes[3]])
		t.check(flesh + bone + organ > 0, "%s: opens onto inner flesh %d / bone %d / organ %d" % [id, flesh, bone, organ])
		print("     %s chest cut x%d: dead %d, robe torn %d, skin %d fat %d flesh %d; opened flesh %d bone %d organ %d" % [id, k, dead.size(), torn, codes[1], codes[2], codes[3], flesh, bone, organ])
		w.queue_free()
		await _steps(2)
	_done(h)

func test_a_severed_forearm_is_still_drawn_detailed() -> void:
	var h := _court()
	var w := _wizard(h, "scholar")
	var f := w.f
	await _steps(30)
	var fo: VoxelPart = f.arm.L.fore
	var k := 0
	while not fo.severed and k < 16:
		fo.hp = 1000.0
		var side := (fo.global_position - f.torso.global_position)
		side.y = 0.0
		side = side.normalized().rotated(Vector3.UP, float(k) * 2.4)
		var p := fo.global_position + side * (maxf(fo.half_ext.x, fo.half_ext.z) + 0.02)
		f.apply_hit(fo, {"impulse": 30.0, "type": "blunt", "hardness": 0.6, "point": p, "dir": -side, "blast": p, "blast_r": 0.14, "blast_power": 40.0, "blast_radius": 1.0})
		k += 1
		await _steps(3)
	await _steps(30)
	t.check(fo.severed, "forearm severed (%d blasts)" % k)
	print("     severed forearm: missing=%s fine cells=%s alive=%d" % [fo.missing, fo.fine.has("cells"), fo.alive_count])
	t.eq(String(f.get_meta("physique", "")), "human", "the body is still in the detailed look after the sever")
	# The rest of him (trunk, other arm) keep their fine cells.
	t.check(f.torso.fine.has("cells") and (f.arm.R.fore as VoxelPart).fine.has("cells"), "trunk and the other forearm still fine-drawn")
	_done(h)

func test_low_graphics_with_no_forced_style_still_detailed() -> void:
	var h := _court()
	Save.set_value("settings", {"quality": "low"})
	Physique.forced = ""
	var w := Wizard.spawn(h, Vector3(0, 0, 8), Vector3(0, 0, -4), Color(0.3, 0.3, 0.4), 1, "fire", "Low", "master")
	t.eq(String(w.f.get_meta("physique", "")), "human", "wizard detailed though the setting picks strong")
	Physique.forced = ""
	Physique.dress(w.f)   # a redress by the setting (as an Options change would)
	print("     redress with setting low, forced empty -> %s" % String(w.f.get_meta("physique", "")))
	t.eq(String(w.f.get_meta("physique", "")), "human", "a redress by the low setting keeps him detailed")
	Physique.dress(w.f, "strong")   # even asked for the blocks by name
	t.eq(String(w.f.get_meta("physique", "")), "human", "a redress asking for strong keeps him detailed")
	Physique.dress(w.f, "classic")
	t.eq(String(w.f.get_meta("physique", "")), "human", "a redress asking for classic keeps him detailed")
	t.check(w.f.torso.fine.has("cells") and (w.f.torso.fine.cells as PackedInt32Array).size() > 0, "and his trunk still has its fine cells")
	Save.set_value("settings", {})
	_done(h)

func test_identical_builds_every_identity() -> void:
	var h := _court()
	for id in WizardLook.identities():
		var a := _wizard(h, String(id), Vector3(-6, 0, 6))
		var b := _wizard(h, String(id), Vector3(-6, 0, -6))
		var same := true
		var cells := 0
		for i in a.f.parts.size():
			var pa: VoxelPart = a.f.parts[i]
			var pb: VoxelPart = b.f.parts[i]
			if pa.fx.size() != pb.fx.size() or pa.organ != pb.organ or pa.bone != pb.bone:
				same = false
			if pa.fine.has("cells"):
				cells += (pa.fine.cells as PackedInt32Array).size() / FineBody.CELL
				if (pa.fine.cells as PackedInt32Array) != (pb.fine.cells as PackedInt32Array):
					same = false
		t.check(same, "%s builds identically (%d fine cells)" % [id, cells])
		t.eq(a.hat.cell_count, b.hat.cell_count, "%s same hat" % id)
		a.queue_free()
		b.queue_free()
		await _steps(2)
	_done(h)
