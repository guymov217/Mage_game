extends Node
## A limb that comes off whole at its joint is torn, not turned (the owner, of a giant's leg: "such a perfect, symmetrical amputation, it looks absurd; and the lower part looks like a hollow cylinder"): the part
## it hung from had a flat disc left at its end, the tissues' rings laid bare in perfect circles, and the piece was a smooth cylinder. Fighter.sever tears both ends (Fighter._torn_end) when the whole part goes,
## not when a blade cuts it through (that leaves its own face) nor when a stone limb snaps (bloodless).

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _giant() -> Array:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 5, "decrees": [], "hazards": []})
	m.me.f.teleport(Vector3(14, 0, 14))
	var e = m.spawn_fighter(m.enemy_spec({"e": "cyclops", "boss": true}, 0, 1))
	e.erase("bot")
	e.drive = func(_e): return {}
	var v: Fighter = e.f
	v.teleport(Vector3(0, 0.1, 0))
	await _steps(150)
	return [m, v]

func _man() -> Array:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 5, "decrees": [], "hazards": []})
	m.me.f.teleport(Vector3(14, 0, 14))
	var e = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": Vector3(0, 0.1, 0), "yaw": PI})
	e.erase("bot")
	e.drive = func(_e): return {}
	await _steps(60)
	return [m, e.f]

func _free(m: Match) -> void:
	m.queue_free()
	await _steps(2)
	Fighter.torn_ends_on = true

## How far the end of `p` (its +y end when `top`, else its -y end) is eaten into, column by column (the fine voxels' x and z): {mean, sd} of the depth in voxels, over the columns the part was built with.
func _end_depth(p: VoxelPart, top: bool) -> Dictionary:
	var built := {}
	var kept := {}
	for i in p.fx.size():
		var key := int(p.fx[i]) * 4096 + int(p.fz[i])
		var y := int(p.fy[i])
		var a: Array = built.get(key, [y, y])
		a[0] = mini(a[0], y)
		a[1] = maxi(a[1], y)
		built[key] = a
		if p.alive[i] == 1:
			var k: Array = kept.get(key, [y, y])
			k[0] = mini(k[0], y)
			k[1] = maxi(k[1], y)
			kept[key] = k
	var ds := []
	for key in built:
		var b: Array = built[key]
		var d := 0
		if kept.has(key):
			d = (b[1] - kept[key][1]) if top else (kept[key][0] - b[0])
		else:
			continue   # (a column nothing of is left: counted by the volume, not here)
		ds.append(float(d))
	var mean := 0.0
	for d in ds:
		mean += d
	mean /= maxf(1.0, float(ds.size()))
	var sd := 0.0
	for d in ds:
		sd += (d - mean) * (d - mean)
	sd = sqrt(sd / maxf(1.0, float(ds.size())))
	return {"mean": mean, "sd": sd, "columns": ds.size()}

## The whole of `child_name` taken off at its joint, as Fighter._drop_unheld does it: the part it hung from (`host`), and the piece, as {host_lost, piece_lost, host_end, piece_end}.
func _off(who: Array, child_name: String, tear: bool, bloodless := false) -> Dictionary:
	Fighter.torn_ends_on = tear
	var v: Fighter = who[1]
	var child: VoxelPart = v.by_name[child_name]
	var host: VoxelPart = child.parent_part
	var h0 := host.alive_count
	var c0 := child.alive_count
	var all := PackedInt32Array()
	for i in child.fx.size():
		if child.alive[i]:
			all.append(i)
	var res := {"removed": [], "severed": []}
	v.sever(child, res, all, bloodless)
	await _steps(2)
	var out := {"host_lost": h0 - host.alive_count, "piece_lost": c0 - child.alive_count, "host_of": h0, "piece_of": c0, "host_end": _end_depth(host, false), "piece_end": _end_depth(child, true), "severed": child.severed}
	return out

func test_a_giants_shin_torn_off_at_the_knee_is_torn_at_both_ends() -> void:
	var torn_who: Array = await _giant()
	var torn: Dictionary = await _off(torn_who, "shinR", true)
	await _free(torn_who[0])
	var flat_who: Array = await _giant()
	var flat: Dictionary = await _off(flat_who, "shinR", false)
	await _free(flat_who[0])
	print("   a giant's shin off at the knee: torn, the thigh %d of %d voxels lost (end eaten %.2f voxels deep, sd %.2f), the shin %d of %d (%.2f, sd %.2f); flat: %d and %d lost" % [torn.host_lost, torn.host_of, torn.host_end.mean, torn.host_end.sd, torn.piece_lost, torn.piece_of, torn.piece_end.mean, torn.piece_end.sd, flat.host_lost, flat.piece_lost])
	t.check(torn.severed and flat.severed, "the shin comes off, torn or not")
	t.check(flat.host_lost == 0 and flat.piece_lost == 0, "not torn, its end is the flat disc it was (%d, %d voxels lost)" % [flat.host_lost, flat.piece_lost])
	t.check(torn.host_lost >= 15 and torn.host_lost <= int(0.2 * float(torn.host_of)), "the thigh's end is torn, a fifth of it at the most (%d of %d voxels)" % [torn.host_lost, torn.host_of])
	t.check(torn.piece_lost >= 15 and torn.piece_lost <= int(0.2 * float(torn.piece_of)), "the shin's end is torn, a fifth of it at the most (%d of %d voxels)" % [torn.piece_lost, torn.piece_of])
	t.check(float(torn.host_end.sd) >= 0.5 and float(torn.piece_end.sd) >= 0.5, "and not level: the depth the columns are eaten to wanders (sd %.2f and %.2f voxels, a flat end 0)" % [torn.host_end.sd, torn.piece_end.sd])

func test_the_same_man_is_torn_the_same_way() -> void:
	var a_who: Array = await _man()
	var a: Dictionary = await _off(a_who, "shinR", true)
	await _free(a_who[0])
	var b_who: Array = await _man()
	var b: Dictionary = await _off(b_who, "shinR", true)
	await _free(b_who[0])
	t.check(a.host_lost == b.host_lost and a.piece_lost == b.piece_lost and a.host_lost > 0, "a man's shin torn off twice is torn alike (%d and %d, %d and %d voxels)" % [a.host_lost, b.host_lost, a.piece_lost, b.piece_lost])

func test_a_stone_limb_snaps_clean_and_a_blades_cut_is_its_own() -> void:
	var who: Array = await _man()
	var snapped: Dictionary = await _off(who, "shinL", true, true)
	t.check(snapped.host_lost == 0 and snapped.piece_lost == 0, "a stone limb snapped off (bloodless) is not torn (%d, %d)" % [snapped.host_lost, snapped.piece_lost])
	await _free(who[0])
	# a cut across the middle of a shin: the distal half goes, the near half stays on the thigh as its stump: nothing of the thigh is taken
	var cut_who: Array = await _man()
	var v: Fighter = cut_who[1]
	var shin: VoxelPart = v.by_name["shinR"]
	var host: VoxelPart = shin.parent_part
	var h0 := host.alive_count
	var keep := PackedInt32Array()
	for i in shin.fx.size():
		if shin.alive[i] and shin.fy[i] < int(shin.grid.y / 2):
			keep.append(i)
	v.sever(shin, {"removed": [], "severed": []}, keep)
	await _steps(2)
	t.check(host.alive_count == h0, "a cut through the shin's middle leaves the thigh as it was (%d, %d voxels)" % [host.alive_count, h0])
	await _free(cut_who[0])

func test_the_tear_can_be_lifted() -> void:
	var who: Array = await _man()
	var flat: Dictionary = await _off(who, "shinR", false)
	t.check(flat.host_lost == 0 and flat.piece_lost == 0, "with the tear lifted a man's shin comes off flat as it did (%d, %d)" % [flat.host_lost, flat.piece_lost])
	await _free(who[0])
