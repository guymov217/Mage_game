extends Node
## The man an anvil lands on is not hollow (user, #440: "when the anvil hits him, a strange sight: the man it hit is hollow inside"). Two things made him so. The crater of the crush was a ball taken out of the
## front of his trunk that reached through to the skin of his back (the anvil's 1920 voxels of 3520), a shell round a hole; now the far CRUSH_KEEP of his thickness along the blow stands, a floor to the crater
## (Fighter._crush_spare). And the plates over the hole stayed, a cuirass whole round nothing; now those with no flesh of his under them fall with it (Fighter.shed_unsupported), on the guests' screens too
## (the `m` of the host's "vox" message). A blow that is not a crushing one is as it was.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _match() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 5})
	m.me.f.state = "dead"
	return m

func _man(m: Match, kit: Array, x := 0.0) -> Dictionary:
	var e = m.spawn_fighter({"kind": "bot", "name": "Target", "loadout": {"main": "gladius", "off": "", "armor": kit}, "team": 1, "pos": Vector3(x, 0.1, 0), "yaw": PI})
	e.erase("bot")
	e.drive = func(_e): return {}
	return e

## The anvil lands on his trunk as a thrown one does (Throwables.on_item "strike"): from his front (he faces -z), flying level (`dir` +z), or falling on his shoulders (`dir` down).
func _anvil(m: Match, f: Fighter, dir: Vector3) -> void:
	var tor: VoxelPart = f.torso
	var at := tor.global_position + (Vector3(0, tor.half_ext.y, 0) if dir.y < -0.9 else Vector3(0, 0, -tor.half_ext.z))
	m.throwables.on_item({"kind": "strike", "part": tor, "speed": 7.2, "mass": 30.0, "p": at, "dir": dir, "char": f, "item": {"owner": null, "type": "pot_anvil"}})

## The layer along `axis` (0 x, 1 y, 2 z) of the part's grid that the living voxel nearest the world point `p` is in.
func _layer_at(part: VoxelPart, axis: int, p: Vector3) -> int:
	var best := INF
	var layer := 0
	var ix: PackedInt32Array = [part.fx, part.fy, part.fz][axis]
	for i in part.fx.size():
		if part.alive[i]:
			var d: float = (part.global_transform * part.local_of(i)).distance_squared_to(p)
			if d < best:
				best = d
				layer = ix[i]
	return layer

## How many voxels of the part lie `deep` layers or more from `front`, along `axis`, and are alive.
func _far_alive(part: VoxelPart, axis: int, front: int, deep: int) -> int:
	var ix: PackedInt32Array = [part.fx, part.fy, part.fz][axis]
	var n := 0
	for i in part.fx.size():
		if part.alive[i] and absi(ix[i] - front) >= deep and part.organ[i] != Anatomy.SPINE:   # (the spine is broken by the blow as it always was: see below)
			n += 1
	return n

func _plates(f: Fighter, part_name: String, id: String) -> int:
	for ad in (f.by_name[part_name] as VoxelPart).get_meta("armor", []):
		if String(ad.id) == id:
			return int(ad.alive)
	return 0

## The plates of a piece on the part that stand on the far side of its middle (in the part's own frame, `side` +1) or on the near side (-1) of the blow's line `ld`.
func _plates_on(f: Fighter, part_name: String, id: String, ld: Vector3, side: float) -> int:
	var part: VoxelPart = f.by_name[part_name]
	var n := 0
	for ad in part.get_meta("armor", []):
		if String(ad.id) != id:
			continue
		for ci in ad.on.size():
			if ad.on[ci] == 1 and (ad.pts[ci] as Vector3).dot(ld) * side > 0.04:
				n += 1
	return n

## (his trunk's own frame: where the blow goes in it)
func _local_dir(f: Fighter, dir: Vector3) -> Vector3:
	return (f.torso.global_transform.basis.orthonormalized().inverse() * dir).normalized()

func _far_side_stands(dir: Vector3, axis: int, deep: int, label: String) -> void:
	var m := _match()
	var f: Fighter = _man(m, []).f
	await _steps(60)
	var tor: VoxelPart = f.torso
	var at := tor.global_position + (Vector3(0, tor.half_ext.y, 0) if dir.y < -0.9 else Vector3(0, 0, -tor.half_ext.z))
	var front := _layer_at(tor, axis, at)
	var layers := int([tor.grid.x, tor.grid.y, tor.grid.z][axis])
	var far0 := _far_alive(tor, axis, front, deep)
	var all0 := tor.alive_count
	_anvil(m, f, dir)
	await _steps(10)
	var gone := all0 - tor.alive_count
	var far1 := _far_alive(tor, axis, front, deep)
	print("   anvil %s: %d of %d voxels gone; the far layers (%d or more of %d from the front): %d of %d left" % [label, gone, all0, deep, layers, far1, far0])
	t.check(far0 > 500, "%s: his trunk is %d layers thick that way, %d voxels in the far ones" % [label, layers, far0])
	t.check(gone >= 1200, "%s: the anvil still destroys what it lands on (%d of %d voxels gone; it was 1900)" % [label, gone, all0])
	t.check(far1 >= int(0.985 * float(far0)), "%s: and the far side of him stands, a back to the crater, not a skin round a hole (%d of %d voxels)" % [label, far1, far0])
	if axis == 2:
		t.check(f.cord_legs < 0.05, "%s: but his back is broken, as the anvil always did it: the cord cut, his legs gone (carries %.2f of it)" % [label, f.cord_legs])
	m.queue_free()

func test_the_anvil_leaves_the_back_of_his_trunk_standing() -> void:
	# (From the front: his thickness is 10 layers of the grid's z; the far three are layers 7 to 9 from the front one.)
	await _far_side_stands(Vector3(0, 0, 1), 2, 7, "from the front")

func test_the_anvil_that_falls_on_him_leaves_the_bottom_of_his_trunk_standing() -> void:
	# (From above: 22 layers of y, the lowest seven or so of them stand. The old ball did not reach them from here either: this guards the sign of the direction.)
	await _far_side_stands(Vector3(0, -1, 0), 1, 15, "from above")

func test_the_plates_over_the_hole_fall_with_the_flesh() -> void:
	var m := _match()
	var f: Fighter = _man(m, ["lorica"]).f
	await _steps(60)
	var dir := Vector3(0, -0.2, 1).normalized()
	var ld := _local_dir(f, dir)
	var all0 := _plates(f, "torso", "lorica")
	var behind0 := _plates_on(f, "torso", "lorica", ld, 1.0)
	var near0 := _plates_on(f, "torso", "lorica", ld, -1.0)
	var pieces := Chunk.all.size()
	t.check(all0 > 150 and behind0 > 60 and near0 > 60, "he wears a whole lorica (%d plates, %d on his far side of the blow, %d on the near)" % [all0, behind0, near0])
	_anvil(m, f, dir)
	await _steps(10)
	var all1 := _plates(f, "torso", "lorica")
	var behind1 := _plates_on(f, "torso", "lorica", ld, 1.0)
	var near1 := _plates_on(f, "torso", "lorica", ld, -1.0)
	print("   anvil on a lorica: %d of %d plates left; far side %d of %d, near side %d of %d" % [all1, all0, behind1, behind0, near1, near0])
	# (A torn hole has a rim of flesh stubs, Fighter._ragged, that hold the plates over them: three fifths of the plates over a round one, two thirds of them over a torn.)
	t.check(near1 <= int(0.66 * float(near0)), "the cuirass over the hole fell with the flesh it stood over (%d of %d plates left on that side)" % [near1, near0])
	t.check(behind1 >= int(0.9 * float(behind0)), "the plates of his back stayed, there is flesh under them (%d of %d)" % [behind1, behind0])
	var torso: VoxelPart = f.torso
	var hung := 0
	for ad in torso.get_meta("armor", []):
		for ci in ad.on.size():
			if ad.on[ci] == 1 and torso.voxels_within(ad.pts[ci], Fighter.V * f.S * Fighter.HELD_BY, 1).is_empty():
				hung += 1
	t.eq(hung, 0, "and no plate is left in the air over nothing")
	t.check(Chunk.all.size() >= pieces + 2, "they fell as a piece of their own, besides the flesh (%d new pieces)" % (Chunk.all.size() - pieces))
	m.queue_free()

func test_the_guests_see_the_cuirass_fall_too() -> void:
	var m := _match()
	var host := _man(m, ["lorica"], -2.0)
	var guest := _man(m, ["lorica"], 2.0)
	var guest2 := _man(m, ["lorica"], 5.0)
	var f: Fighter = host.f
	await _steps(60)
	# What the host tells the guests of the blow: the voxels lost, and that it was a crushing one.
	var told := []
	f.voxels_lost.connect(func(_f, part_index: int, indices: Array, _v: Array): told.append({"part": part_index, "idx": indices.duplicate(), "m": f.crushing}))
	var plates0 := _plates(guest.f, "torso", "lorica")
	_anvil(m, f, Vector3(0, -0.2, 1).normalized())
	await _steps(10)
	t.check(not told.is_empty() and told.any(func(x): return x.m), "the host's loss of voxels is told as a crushing one (%d messages)" % told.size())
	for x in told:
		m.guest_vox({"id": guest.id, "part": x.part, "idx": x.idx})
	t.eq(_plates(guest.f, "torso", "lorica"), plates0, "told without that, a guest's cuirass stays whole round the hole (as it did)")
	for x in told:
		m.guest_vox({"id": guest2.id, "part": x.part, "idx": x.idx, "m": x.m})
	var host_plates := _plates(f, "torso", "lorica")
	var guest_plates := _plates(guest2.f, "torso", "lorica")
	print("   cuirass plates: host %d, guest %d (of %d)" % [host_plates, guest_plates, plates0])
	t.check(guest_plates < plates0 - 20, "told it was a crushing blow, the plates fall on his screen (%d of %d left)" % [guest_plates, plates0])
	t.check(absi(guest_plates - host_plates) <= 3, "as on the host's (%d plates there, %d here)" % [host_plates, guest_plates])
	m.queue_free()

func test_a_blow_that_is_not_a_crushing_one_leaves_the_cuirass() -> void:
	var m := _match()
	var f: Fighter = _man(m, ["lorica"]).f
	await _steps(60)
	var before := _plates(f, "torso", "lorica")
	var tor: VoxelPart = f.torso
	# A hammer's blow on his chest: a heavy one, no anvil.
	f.apply_hit(tor, {"impulse": 60.0, "type": "blunt", "hardness": 0.8, "sharpness": 0.0, "point": tor.global_position + Vector3(0, 0.0, -tor.half_ext.z), "dir": Vector3(0, 0, 1), "heavy": 0.5, "crush": 0.12})
	await _steps(10)
	var after := _plates(f, "torso", "lorica")
	t.check(after >= before - 30, "a heavy blow without the weight of an anvil knocks off the plates it hits and no more (%d of %d left)" % [after, before])
	m.queue_free()
