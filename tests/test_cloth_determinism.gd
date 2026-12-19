extends Node
## (Clothes, docs/tech/clothes.md 4, 7.16) The cloth is deterministic: what the blows did is a list of ops in the part's
## own frame (ClothLayer.ops: what NetMsg.CLOTH will carry); the host's ops applied to the same wizard on another peer
## (a second courtyard here) give the same cloth, byte for byte (ClothLayer.state_hash); the same blows on the same
## wizard twice give the same cloth.

var t
const Kit := preload("res://tests/cloth_kit.gd")


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _blows(f: Fighter, src: Vector3) -> void:
	for b in Kit.matrix(f):
		Kit.strike(f, b[1], src, b[2], b[3], b[4], b[5])
	ClothLayer.sweep(f, f.arm.L.fore.global_transform * (Kit.loose_mid(f.arm.L.fore, ClothLayout.R_BELL_L) - Vector3(0.2, 0, 0)), f.arm.L.fore.global_transform * (Kit.loose_mid(f.arm.L.fore, ClothLayout.R_BELL_L) + Vector3(0.2, 0, 0)), 0.01, "cut", 0.0, f.arm.L.fore.global_transform.basis * Vector3(0, 0, 0.3))
	Kit.strike(f, f.torso, src, "blunt", "ice", 0.0, -0.15)
	Kit.strike(f, f.torso, src, "blunt", "earth", 12.0, -0.15)


func test_the_hosts_ops_give_the_same_cloth_on_a_peer() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	_blows(f, src)
	var host_ops: Array = []
	for o in ClothLayer.current.ops:
		host_ops.append((o as Dictionary).duplicate(true))
	var host := ClothLayer.state_hash(f)
	var host_px := {}
	for sf: ClothSurface in ClothLayer.surfaces_of(f):
		host_px[sf.slot_i] = sf.px.duplicate()
	var host_open := 0
	for p in f.parts:
		host_open += Kit.opened(p)
	c.queue_free()
	await _steps(3)
	# The peer: the same wizard, the host's ops as they came.
	var c2 := Courtyard.open(self, true)
	await _steps(90)
	var g: Fighter = (c2.wizards[1] as Wizard).f
	var n := 0
	for o in host_ops:
		ClothLayer.current.apply_op(g, o)
		n += 1
	var peer := ClothLayer.state_hash(g)
	for sf: ClothSurface in ClothLayer.surfaces_of(g):
		var hp: PackedByteArray = host_px.get(sf.slot_i, PackedByteArray())
		var diff := [0, 0, 0, 0]
		var ex := []
		for i in mini(hp.size(), sf.px.size()):
			if hp[i] != sf.px[i]:
				diff[i % 4] += 1
				if ex.size() < 3:
					ex.append([i / 4, hp[i], sf.px[i]])
		if diff != [0, 0, 0, 0] or hp.size() != sf.px.size():
			print("     surface %d differs: flags/char/wet/frost %s, e.g. %s (sizes %d / %d)" % [sf.slot_i, diff, ex, hp.size(), sf.px.size()])
	var peer_open := 0
	for p in g.parts:
		peer_open += Kit.opened(p)
	print("     host: %d ops, %d cells open, hash %d; peer after the ops: %d open, hash %d" % [n, host_open, host, peer_open, peer])
	t.check(host_open > 0 and peer == host, "the peer's cloth is the host's, byte for byte")
	c2.queue_free()


func test_the_same_ops_twice_give_the_same_cloth() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var a: Fighter = (c.wizards[1] as Wizard).f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	_blows(a, src)
	var ops: Array = []
	for o in ClothLayer.current.ops:
		ops.append((o as Dictionary).duplicate(true))
	var h1 := ClothLayer.state_hash(a)
	c.queue_free()
	await _steps(3)
	var hs := []
	for k in 2:
		var c2 := Courtyard.open(self, true)
		await _steps(30)
		var g: Fighter = (c2.wizards[1] as Wizard).f
		for o in ops:
			ClothLayer.current.apply_op(g, o)
		hs.append(ClothLayer.state_hash(g))
		c2.queue_free()
		await _steps(3)
	print("     the same ops twice: %s (host %d)" % [hs, h1])
	t.check(hs[0] == hs[1] and hs[0] == h1, "the same cloth each time")
