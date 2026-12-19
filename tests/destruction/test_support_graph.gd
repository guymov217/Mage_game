extends OrdanTest
## The cross-Breakable support graph (docs/tech/destruction.md section 6, test 1): held / not held for need 1, 2, all and
## ends; arch groups (AND over the ring, held on both springers); hangs_from; the local search equals a full flood on
## 200 seeded random structures under random removals (the property test); the frontier's order is deterministic; the
## validator refuses what floats and cycles with no ground.


func _ids(a: PackedInt32Array) -> Array:
	var out := Array(a)
	out.sort()
	return out


## A column of n blocks on the ground: 0 grounded, each on the one below.
func _stack(g: StructureGraph, n: int) -> Array:
	var ids := []
	for i in n:
		ids.append(g.add(PackedInt32Array([ids[i - 1]]) if i > 0 else PackedInt32Array(), 1, -1, i == 0))
	return ids


func test_need_one_two_all() -> void:
	var g := StructureGraph.new()
	var a := g.add(PackedInt32Array(), 1, -1, true)
	var b := g.add(PackedInt32Array(), 1, -1, true)
	var c := g.add(PackedInt32Array(), 1, -1, true)
	var one := g.add(PackedInt32Array([a, b]), 1)
	var two := g.add(PackedInt32Array([a, b, c]), 2)
	var all := g.add(PackedInt32Array([a, b]), StructureGraph.NEED_ALL)
	eq(_ids(g.finalize()), [], "all held at build")
	eq(_ids(g.lose(a)), [all], "a lost: only the need-all node falls")
	eq(_ids(g.lose(b)), [one, two], "b lost too: need 1 on a,b and need 2 of 3 fall")
	eq(g.held[c], 1, "c stands")


func test_need_ends() -> void:
	var g := StructureGraph.new()
	var w0 := _stack(g, 3)
	var w1 := _stack(g, 3)
	var lintel := g.add(PackedInt32Array([w0[2], w1[2]]), StructureGraph.NEED_ENDS, -1, false, PackedInt32Array(), PackedInt32Array([0, 1]))
	var on := g.add(PackedInt32Array([lintel]), 1)
	eq(_ids(g.finalize()), [], "held at build")
	eq(_ids(g.lose(w1[1])), [w1[2], lintel, on], "one jamb broken: the jamb above it, the lintel and what it carries fall")
	eq(g.held[w0[2]], 1, "the other jamb stands")


func test_arch_group() -> void:
	var g := StructureGraph.new()
	var sp0 := _stack(g, 2)
	var sp1 := _stack(g, 2)
	var ring := []
	for k in 5:
		ring.append(g.add(PackedInt32Array(), 1, 0))
	g.set_group(0, PackedInt32Array([sp0[1], sp1[1]]), PackedInt32Array([0, 1]))
	var over := g.add(PackedInt32Array([ring[2]]), 1)
	eq(_ids(g.finalize()), [], "the ring holds on its two springers")
	var fell := g.lose(ring[2])
	var want := [ring[0], ring[1], ring[3], ring[4], over]
	want.sort()
	eq(_ids(fell), want, "keystone out: the whole ring and what rested on it fall")
	var g2 := StructureGraph.new()
	var a0 := _stack(g2, 2)
	var a1 := _stack(g2, 2)
	var r2 := []
	for k in 3:
		r2.append(g2.add(PackedInt32Array(), 1, 0))
	g2.set_group(0, PackedInt32Array([a0[1], a1[1]]), PackedInt32Array([0, 1]))
	g2.finalize()
	var f2 := _ids(g2.lose(a1[1]))
	eq(f2, r2, "a springer out: the ring falls")


func test_hangs() -> void:
	var g := StructureGraph.new()
	var w := _stack(g, 2)
	var beam := g.add(PackedInt32Array([w[1]]), 1)
	var chain := g.add(PackedInt32Array(), 1, -1, false, PackedInt32Array([beam]))
	var lantern := g.add(PackedInt32Array(), 1, -1, false, PackedInt32Array([chain]))
	eq(_ids(g.finalize()), [], "hanging things held")
	eq(_ids(g.lose(beam)), [chain, lantern], "the beam gone: the chain and the lantern fall")
	eq(g.held[w[1]], 1, "the wall stands")


## The local search re-decides only what stood on the lost node; a full flood decides everything. On 200 random
## structures and random removals they must agree on every node.
func test_local_equals_flood() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261217
	var cases := 0
	var bad := 0
	for s in 200:
		var g := StructureGraph.new()
		var layers := 3 + rng.randi() % 5
		var width := 3 + rng.randi() % 6
		var prev: Array = []
		var all_ids := []
		for l in layers:
			var cur := []
			for x in width:
				if l == 0:
					cur.append(g.add(PackedInt32Array(), 1, -1, true))
				else:
					var rs := PackedInt32Array()
					var sd := PackedInt32Array()
					for dx in [-1, 0, 1]:
						if x + dx >= 0 and x + dx < width and rng.randf() < 0.6:
							rs.append(prev[x + dx])
							sd.append(0 if dx < 0 else 1)
					var kind := rng.randi() % 4
					var need := 1 if kind < 2 else (2 if kind == 2 else StructureGraph.NEED_ENDS)
					var hangs := PackedInt32Array()
					if rs.is_empty() and rng.randf() < 0.5 and x > 0:
						hangs.append(cur[x - 1])
					cur.append(g.add(rs, need, -1, false, hangs, sd))
				all_ids.append(cur[x])
			prev = cur
		g.finalize()
		var dead := {}
		for k in 1 + rng.randi() % 6:
			var n: int = all_ids[rng.randi() % all_ids.size()]
			if dead.has(n):
				continue
			dead[n] = true
			g.lose(n)
			# The same structure flooded from the ground with the same nodes dead.
			var f := StructureGraph.new()
			for i in g.size():
				f.add(g.rests_on[i], g.need[i], g.group[i], g.grounded[i] == 1, g.hangs[i], g.sides[i])
			for i in dead:
				f.alive[i] = 0
			f.finalize()
			cases += 1
			for i in g.size():
				if dead.has(i):
					continue
				if g.held[i] != f.held[i]:
					bad += 1
					break
	eq(bad, 0, "local search disagreeing with the flood (of %d cases)" % cases)
	report("support graph property: %d removals on 200 random structures, %d disagreements" % [cases, bad])


func test_order_deterministic() -> void:
	var a := []
	for run in 2:
		var g := StructureGraph.new()
		var base := _stack(g, 1)
		var row := []
		for x in 6:
			row.append(g.add(PackedInt32Array([base[0]]), 1))
		for x in 6:
			g.add(PackedInt32Array([row[x], row[(x + 1) % 6]]), 2)
		g.finalize()
		a.append(Array(g.lose(base[0])))
	eq(a[0], a[1], "the same loss, the same order")
	check(a[0].size() == 12, "everything above falls")
	# Ordered by distance then id: the first row before the second.
	check(int(a[0][0]) < int(a[0][6]), "nearer first")


func test_validator() -> void:
	var g := StructureGraph.new()
	var a := g.add(PackedInt32Array(), 1, -1, true)
	g.add(PackedInt32Array([a]), 1)
	g.finalize()
	eq(g.validate().size(), 0, "a sound graph validates")
	var c := StructureGraph.new()
	var x := c.add(PackedInt32Array([1]), 1)
	c.add(PackedInt32Array([x]), 1)
	c.finalize()
	check(c.validate().size() >= 2, "a cycle with no ground floats: refused")
	var e := StructureGraph.new()
	var w := e.add(PackedInt32Array(), 1, -1, true)
	e.add(PackedInt32Array([w]), StructureGraph.NEED_ENDS, -1, false, PackedInt32Array(), PackedInt32Array([0]))
	e.finalize()
	check(e.validate().size() >= 1, "a span on one end only: refused")
