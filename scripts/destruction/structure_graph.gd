class_name StructureGraph
extends RefCounted
## The cross-Breakable support graph (docs/tech/destruction.md section 6): pure data and logic, no nodes, so the logic
## suites test it without physics. Structure (the map's node) owns one and adds the waking, the budgets and the effects.
##
## A node (a masonry block, a floor tile, a prop, a hanging thing) is HELD when:
##   - it is grounded (it stands on the bedrock, or on something outside the graph that never falls); or
##   - enough of what it rests on is held: need 1 or 2 (that many of them), NEED_ALL (every one), NEED_ENDS (at least one
##     on each side: a lintel on its two jambs, a slab on its two walls, a joist on its two corbels); or
##   - everything it hangs from is held (a chain from a joist, a lantern from its chain, a corbel bonded into a wall);
##   - and a node of a GROUP (an arch ring) is held only as the whole group is: every member alive and the group's own
##     supports (its springers, outside the group) held on both sides. Links inside the group are not counted.
## A node not held falls. Everything is ordered by integers (node ids in build order, the same on every peer): the same
## losses give the same falls in the same order everywhere (section 6.5).
##
## When a node is lost (`lose`), only what stood on it can change: the nodes reachable from it upward (what it carries,
## what hangs from it, its group) are re-decided by a least fixpoint over that set alone, everything else keeping its
## state (it was held and does not depend on the lost node). Measured in the probe at 21-103 µs for a 15-block fall in a
## 1920-block map; it does not grow with the map (section 1.3). `flood` decides every node from the ground (tests, the
## build-time validator).

const NEED_ALL := -1
const NEED_ENDS := -2

var rests_on: Array[PackedInt32Array] = []
var sides: Array[PackedInt32Array] = []      # per rests_on entry: 0 or 1 (for NEED_ENDS)
var carries: Array[PackedInt32Array] = []
var hangs: Array[PackedInt32Array] = []
var hung_by: Array[PackedInt32Array] = []
var need := PackedInt32Array()
var group := PackedInt32Array()
var grounded := PackedByteArray()
var alive := PackedByteArray()               # still there and carrying
var held := PackedByteArray()                # held up (the last decision)
var groups := {}                             # gid -> {"members": PackedInt32Array, "supports": PackedInt32Array, "sides": PackedInt32Array}
var last_us := 0                             # the last lose()'s cost (µs)
var last_scope := 0                          # and how many nodes it re-decided


func size() -> int:
	return need.size()


## A node: what it rests on (with their sides for NEED_ENDS), its need, its group (-1), grounded, what it hangs from.
func add(rests: PackedInt32Array, need_: int, group_ := -1, grounded_ := false, hangs_ := PackedInt32Array(), sides_ := PackedInt32Array()) -> int:
	var id := need.size()
	rests_on.append(rests)
	var sd := sides_
	if sd.size() != rests.size():
		sd = PackedInt32Array()
		sd.resize(rests.size())
	sides.append(sd)
	carries.append(PackedInt32Array())
	hangs.append(hangs_)
	hung_by.append(PackedInt32Array())
	need.append(need_)
	group.append(group_)
	grounded.append(1 if grounded_ else 0)
	alive.append(1)
	held.append(1)
	return id


## A group's own supports (outside it) and their sides; its members are the nodes added with this group id.
func set_group(gid: int, supports: PackedInt32Array, sides_: PackedInt32Array) -> void:
	var g: Dictionary = groups.get(gid, {"members": PackedInt32Array()})
	g["supports"] = supports
	g["sides"] = sides_
	groups[gid] = g


## The reverse links, the groups' member lists; then every node decided from the ground. Returns the nodes NOT held
## (a valid map has none: the validator).
func finalize() -> PackedInt32Array:
	for i in size():
		carries[i] = PackedInt32Array()
		hung_by[i] = PackedInt32Array()
	for gid in groups:
		(groups[gid] as Dictionary)["members"] = PackedInt32Array()
	for i in size():
		for r in rests_on[i]:
			carries[r].append(i)
		for h in hangs[i]:
			hung_by[h].append(i)
		if group[i] >= 0:
			if not groups.has(group[i]):
				groups[group[i]] = {"members": PackedInt32Array(), "supports": PackedInt32Array(), "sides": PackedInt32Array()}
			# Packed arrays are values: appending to the one read out of the dictionary would change a copy.
			var mem: PackedInt32Array = groups[group[i]]["members"]
			mem.append(i)
			groups[group[i]]["members"] = mem
	# A group's supports carry every member (a support lost re-decides the whole ring).
	for gid in groups:
		var g: Dictionary = groups[gid]
		for s in (g["supports"] as PackedInt32Array):
			for m in (g["members"] as PackedInt32Array):
				if not carries[s].has(m):
					carries[s].append(m)
	return flood()


## Every node decided from the ground up (the least fixpoint over the whole graph). Writes `held`; returns the alive
## nodes that are not held.
func flood() -> PackedInt32Array:
	var all := PackedInt32Array()
	for i in size():
		all.append(i)
	return _decide(all, {})


## The rule for node `n`, reading `held` (nodes of `scope` read their current decision, the rest their old state).
func _rule(n: int) -> bool:
	if alive[n] == 0:
		return false
	if group[n] >= 0:
		return _group_ok(group[n])
	return _base(n)


func _base(n: int) -> bool:
	if grounded[n] == 1:
		return true
	var rs := rests_on[n]
	var nd := need[n]
	if rs.size() > 0:
		if nd == NEED_ENDS:
			var s0 := false
			var s1 := false
			var sd := sides[n]
			for k in rs.size():
				if held[rs[k]] == 1:
					if sd[k] == 0:
						s0 = true
					else:
						s1 = true
			if s0 and s1:
				return true
		else:
			var c := 0
			for r in rs:
				if held[r] == 1:
					c += 1
			if (nd == NEED_ALL and c == rs.size()) or (nd > 0 and c >= nd):
				return true
	var hs := hangs[n]
	if hs.size() > 0:
		for h in hs:
			if held[h] == 0:
				return false
		return true
	return false


func _group_ok(gid: int) -> bool:
	var g: Dictionary = groups[gid]
	for m in (g["members"] as PackedInt32Array):
		if alive[m] == 0:
			return false
	var sup: PackedInt32Array = g["supports"]
	var sd: PackedInt32Array = g["sides"]
	var s0 := false
	var s1 := false
	for k in sup.size():
		if held[sup[k]] == 1:
			if sd[k] == 0:
				s0 = true
			else:
				s1 = true
	return s0 and s1


## The least fixpoint over `scope` (sorted ids): all of it starts not held, then a worklist raises what its rule holds,
## re-checking what each raised node carries. Returns the alive nodes of the scope left not held, by id.
func _decide(scope: PackedInt32Array, _dist: Dictionary) -> PackedInt32Array:
	var in_scope := {}
	for n in scope:
		in_scope[n] = true
		held[n] = 0
	var work: Array[int] = []
	for n in scope:
		work.append(n)
	var queued := in_scope.duplicate()
	var wi := 0
	while wi < work.size():
		var n: int = work[wi]
		wi += 1
		queued.erase(n)
		if held[n] == 1:
			continue
		if _rule(n):
			held[n] = 1
			for c in carries[n]:
				if in_scope.has(c) and held[c] == 0 and not queued.has(c):
					queued[c] = true
					work.append(c)
			for c in hung_by[n]:
				if in_scope.has(c) and held[c] == 0 and not queued.has(c):
					queued[c] = true
					work.append(c)
			if group[n] >= 0:
				for m in (groups[group[n]]["members"] as PackedInt32Array):
					if in_scope.has(m) and held[m] == 0 and not queued.has(m):
						queued[m] = true
						work.append(m)
	var out := PackedInt32Array()
	for n in scope:
		if alive[n] == 1 and held[n] == 0:
			out.append(n)
	return out


## Node `n` stops carrying (broken, burnt through, chipped below masonry.carry_frac, woken to fall). Returns the nodes
## that are no longer held because of it, ordered by graph distance from `n`, then id: they must fall.
func lose(n: int) -> PackedInt32Array:
	var t0 := Time.get_ticks_usec()
	if n < 0 or n >= size() or alive[n] == 0:
		return PackedInt32Array()
	alive[n] = 0
	held[n] = 0
	# The scope: everything above it (what it carries, what hangs from it, the rest of its group), breadth first.
	var dist := {n: 0}
	var q: Array[int] = [n]
	var qi := 0
	while qi < q.size():
		var a: int = q[qi]
		qi += 1
		var d: int = dist[a]
		var nexts: Array[int] = []
		for c in carries[a]:
			nexts.append(c)
		for c in hung_by[a]:
			nexts.append(c)
		if group[a] >= 0:
			for m in (groups[group[a]]["members"] as PackedInt32Array):
				nexts.append(m)
		for c in nexts:
			if not dist.has(c) and alive[c] == 1:
				dist[c] = d + 1
				q.append(c)
	var scope := PackedInt32Array()
	for k in dist:
		if k != n:
			scope.append(k)
	scope.sort()
	last_scope = scope.size()
	var was := {}
	for k in scope:
		if held[k] == 1:
			was[k] = true
	var lost_set := _decide(scope, dist)
	# Only what this loss brings down: a node already falling (not held before) was reported by the loss that did it.
	var arr: Array = Array(lost_set).filter(func(k): return was.has(k))
	arr.sort_custom(func(a, b): return dist[a] < dist[b] or (dist[a] == dist[b] and a < b))
	last_us = Time.get_ticks_usec() - t0
	return PackedInt32Array(arr)


## The nodes that are alive and not held (they should have fallen): empty in a consistent graph.
func floating() -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in size():
		if alive[i] == 1 and held[i] == 0:
			out.append(i)
	return out


## The build-time validator (section 6.6): every node held from the ground, links in range, no hangs_from to nothing,
## every NEED_ENDS node with supports on both sides, every group with supports on both sides. Problems as text.
func validate() -> Array[String]:
	var out: Array[String] = []
	for i in size():
		for r in rests_on[i]:
			if r < 0 or r >= size() or r == i:
				out.append("node %d rests on %d (out of range)" % [i, r])
		for h in hangs[i]:
			if h < 0 or h >= size() or h == i:
				out.append("node %d hangs from %d (out of range)" % [i, h])
		if need[i] == NEED_ENDS and rests_on[i].size() > 0 and group[i] < 0:
			var s0 := false
			var s1 := false
			for k in rests_on[i].size():
				if sides[i][k] == 0:
					s0 = true
				else:
					s1 = true
			if not (s0 and s1) and hangs[i].is_empty():
				out.append("node %d needs both ends but rests on one side only" % i)
		if need[i] > 0 and rests_on[i].size() < need[i] and grounded[i] == 0 and hangs[i].is_empty() and group[i] < 0:
			out.append("node %d needs %d supports, has %d" % [i, need[i], rests_on[i].size()])
	for gid in groups:
		var sd: PackedInt32Array = groups[gid]["sides"]
		if not (sd.has(0) and sd.has(1)):
			out.append("group %d does not stand on both sides" % gid)
	var saved := held.duplicate()
	for n in flood():
		out.append("node %d is not held at build" % n)
	held = saved
	return out
