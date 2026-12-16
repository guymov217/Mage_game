extends Node
## Armour does not hang where it was with no flesh under it (user: "I threw an anvil on an enemy's head: his head fell, and the helmet stayed floating where his head had been"). A helmet is
## drawn with the head's own body, so a head the anvil took every voxel of left its helmet drawn round nothing, and then fell with the empty body of the head down through the sand. A part left
## with under a fifth of its voxels now loses every plate still on it at once (Fighter.shed_armor), as one piece that falls; a head cut off whole takes its helmet with it, as it did.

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

func _man(m: Match, kit: Array) -> Fighter:
	var e = m.spawn_fighter({"kind": "bot", "name": "Target", "loadout": {"main": "gladius", "off": "", "armor": kit}, "team": 1, "pos": Vector3(0, 0.1, 0), "yaw": PI})
	e.erase("bot")
	e.drive = func(_e): return {}
	return e.f

## The plates of the piece `id` still on the part `part_name`: [on, of].
func _plates(f: Fighter, part_name: String, id: String) -> Array:
	for ad in (f.by_name[part_name] as VoxelPart).get_meta("armor", []):
		if String(ad.id) == id:
			return [int(ad.alive), (ad.cells as Array).size()]
	return [0, 0]

## An anvil lands on the top of his head, as a thrown one does (Throwables.on_item "strike"), at `speed` m/s.
func _anvil(m: Match, f: Fighter, speed: float) -> void:
	var head: VoxelPart = f.head
	var ev := {"kind": "strike", "part": head, "speed": speed, "mass": 30.0, "p": head.global_position + Vector3(0, 0.12, 0), "dir": Vector3.DOWN, "char": f, "item": {"owner": null, "type": "pot_anvil"}}
	m.throwables.on_item(ev)

func test_a_head_the_anvil_took_all_of_does_not_keep_its_helmet() -> void:
	var m := _match()
	var f := _man(m, ["helmet", "lorica"])
	await _steps(60)
	var before := _plates(f, "head", "helmet")
	var trunk := _plates(f, "torso", "lorica")
	var pieces := Chunk.all.size()
	t.check(before[0] > 40 and before[0] == before[1], "he wears a whole helmet (%d plates)" % before[0])
	_anvil(m, f, 7.2)
	await _steps(30)
	t.check(f.head.integrity < Fighter.SHED_BELOW, "the anvil took the head (%.0f%% of its voxels left)" % (f.head.integrity * 100.0))
	var after := _plates(f, "head", "helmet")
	t.eq(after[0], 0, "and no plate of the helmet is left on the empty head")
	t.check(Chunk.all.size() >= pieces + 2, "they fell as a piece of their own, besides the head's flesh (%d new pieces)" % (Chunk.all.size() - pieces))
	t.check(_plates(f, "torso", "lorica")[0] >= int(trunk[0]) - 12, "his chest plate is as it was: the anvil was on his head")
	m.queue_free()

func test_a_head_that_is_whole_keeps_its_helmet_when_cut_off() -> void:
	var m := _match()
	var f := _man(m, ["helmet", "lorica"])
	await _steps(60)
	var head: VoxelPart = f.head
	var before := _plates(f, "head", "helmet")
	var all := PackedInt32Array()
	for i in head.fx.size():
		if head.alive[i]:
			all.append(i)
	var res := {"removed": [], "severed": []}
	f.sever(head, res, all)
	await _steps(30)
	t.check(head.severed and not f.alive, "his head is off")
	t.eq(_plates(f, "head", "helmet"), before, "and the helmet is on it, every plate, to fall with it")
	m.queue_free()

func test_a_head_only_hurt_keeps_its_helmet() -> void:
	var m := _match()
	var f := _man(m, ["helmet", "lorica"])
	await _steps(60)
	var before := _plates(f, "head", "helmet")
	_anvil(m, f, 1.2)   # (a tap)
	await _steps(30)
	t.check(f.head.integrity > 0.5, "the head is hurt, not gone (%.0f%% of its voxels left)" % (f.head.integrity * 100.0))
	t.check(_plates(f, "head", "helmet")[0] >= before[0] - 14, "the helmet is still on it, but for the plates the blow knocked off (%d of %d)" % [_plates(f, "head", "helmet")[0], before[0]])
	m.queue_free()

## A head that leaves him with every voxel it had, or pulped, leaves his neck an empty tube of clean skin (user, #438: "the trapezius looks hollow, from the inside"): the blood from it soaks the flesh and the
## skin round the base of the neck (Fighter.NECK_SOAK), so it is a wound to look into and not a bowl.
func test_a_head_that_leaves_soaks_the_neck_with_blood() -> void:
	var m := _match()
	var f := _man(m, [])
	await _steps(60)
	var tor: VoxelPart = f.torso
	var head: VoxelPart = f.head
	var at: Vector3 = tor.anchor_point(head)
	var near: Array = []
	var far: Array = []
	for i in tor.fx.size():
		if tor.alive[i]:
			var d: float = tor.local_of(i).distance_to(at)
			if d < 0.1:
				near.append(i)
			elif d > 0.2:
				far.append(i)   # (the soak reaches 0.12 m)
	var red := func(idx: Array) -> float:
		var s := 0.0
		for i in idx:
			s += tor.colors[i].g   # (blood is a dark red: it is green that it takes out of skin)
		return s / maxf(1.0, float(idx.size()))
	var near0: float = red.call(near)
	var far0: float = red.call(far)
	var all := PackedInt32Array()
	for i in head.fx.size():
		if head.alive[i]:
			all.append(i)
	f.sever(head, {"removed": [], "severed": []}, all)
	await _steps(5)
	var near1: float = red.call(near)
	var far1: float = red.call(far)
	t.check(head.severed, "his head is off")
	t.check(near1 < near0 - 0.08, "the flesh round the base of his neck is soaked with blood, the green gone from it (%.2f, was %.2f)" % [near1, near0])
	t.check(absf(far1 - far0) < 0.02, "and the rest of his trunk is not (%.3f, was %.3f)" % [far1, far0])
	m.queue_free()
