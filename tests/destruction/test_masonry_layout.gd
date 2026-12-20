extends OrdanTest
## The structure asset the generator made (tools/gen_masonry_art.py -> art/voxel/dr_room_blocks.json; docs/tech/
## destruction.md test 2): its schema (v, ids contiguous, links in range), running bond, the openings (lintels over the
## windows, an arch with springers on both sides, an odd count of voussoirs with one keystone), no two box blocks overlap,
## every block held at build (the validator), block sizes within their family's buckets, every through-layer marked and
## wooden, no stone through-layer, the riders on blocks, the ward behind everything.

const NEED := {"ends": StructureGraph.NEED_ENDS, "all": StructureGraph.NEED_ALL}   # as Masonry.NEED

var _asset := {}


func _a() -> Dictionary:
	if _asset.is_empty():
		# Read here, not through Masonry: the logic suites run without the game's autoloads, which Masonry's
		# Structure and Breakable need to compile.
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://art/voxel/dr_room_blocks.json"))
		_asset = d if d is Dictionary else {}
	return _asset


func _fam() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/masonry.json")).families


func test_schema() -> void:
	var a := _a()
	eq(int(a.v), 1, "version")
	var bs: Array = a.blocks
	at_least(bs.size(), 1000, "blocks")
	at_most(bs.size(), Tuning.i("structure.max_nodes"), "blocks within structure.max_nodes")
	var bad := 0
	for i in bs.size():
		var b: Dictionary = bs[i]
		if int(b.id) != i:
			bad += 1
		for r in b.rests_on:
			if int(r) < 0 or int(r) >= bs.size() or int(r) == i:
				bad += 1
		for h in b.hangs_from:
			if int(h) < 0 or int(h) >= bs.size():
				bad += 1
		if (b.sides as Array).size() != (b.rests_on as Array).size():
			bad += 1
		if not (a.models as Dictionary).has(b.model):
			bad += 1
	eq(bad, 0, "ids contiguous, links in range, sides per link, models listed")


func test_held_at_build() -> void:
	var a := _a()
	var g := StructureGraph.new()
	for b: Dictionary in a.blocks:
		var need_v = b.need
		var need: int = NEED[need_v] if need_v is String else int(need_v)
		g.add(PackedInt32Array(b.rests_on), need, int(b.group), bool(b.grounded), PackedInt32Array(b.hangs_from), PackedInt32Array(b.sides))
	for gk in (a.groups as Dictionary):
		g.set_group(int(gk), PackedInt32Array(a.groups[gk].supports), PackedInt32Array(a.groups[gk].sides))
	eq(Array(g.finalize()), [], "nothing floats")
	eq(g.validate(), [], "the validator")


func test_running_bond() -> void:
	# In the outer walls' ashlar, a head joint (a block's end) never lies over the head joint of the course below.
	var a := _a()
	var joints := {}
	for b: Dictionary in a.blocks:
		if String(b.family) != "ashlar" or not String(b.tag) in ["north_wall", "south_wall"]:
			continue
		var ab: Array = b.aabb
		var key := "%s:%.2f" % [b.tag, float(ab[1])]
		if not joints.has(key):
			joints[key] = {}
		joints[key]["%.2f" % float(ab[0])] = true
		joints[key]["%.2f" % float(ab[3])] = true
	var over := 0
	var total := 0
	for key: String in joints:
		var tag := key.get_slice(":", 0)
		var y := float(key.get_slice(":", 1))
		var below := "%s:%.2f" % [tag, y - 0.5]
		if not joints.has(below):
			continue
		for x in joints[key]:
			total += 1
			if (joints[below] as Dictionary).has(x):
				over += 1
	at_least(total, 50, "head joints looked at")
	# (The ends of a wall and the jambs of its openings are straight joints by design.)
	at_most(float(over) / maxf(1.0, float(total)), 0.25, "share of head joints over a joint below")
	report("running bond: %d of %d head joints over a joint (ends and jambs)" % [over, total])


func test_openings() -> void:
	var a := _a()
	var lintels := 0
	var keystones := 0
	for b: Dictionary in a.blocks:
		if String(b.family) == "lintel":
			lintels += 1
			eq(String(b.need), "ends", "a lintel needs both ends")
		if String(b.family) == "keystone":
			keystones += 1
	at_least(lintels, 3, "lintels over the window, the door and the columns")
	var g: Dictionary = a.groups["0"]
	var members: Array = g.members
	eq(members.size() % 2, 1, "an odd count of ring stones")
	eq(keystones, 1, "one keystone")
	eq((g.supports as Array).size(), 2, "two springers")
	var sd: Array = (g.sides as Array).map(func(v): return int(v))
	check(sd.has(0) and sd.has(1), "springers on both sides")


func test_no_overlaps() -> void:
	var a := _a()
	var cell := {}
	var boxes := []
	for b: Dictionary in a.blocks:
		if String(b.shape.type) != "box":
			boxes.append(null)
			continue
		var ab: Array = b.aabb
		var box := AABB(Vector3(ab[0], ab[1], ab[2]), Vector3(float(ab[3]) - float(ab[0]), float(ab[4]) - float(ab[1]), float(ab[5]) - float(ab[2])))
		boxes.append(box)
		for cx in range(floori(box.position.x), floori(box.end.x) + 1):
			for cz in range(floori(box.position.z), floori(box.end.z) + 1):
				var k := Vector2i(cx, cz)
				if not cell.has(k):
					cell[k] = []
				(cell[k] as Array).append(int(b.id))
	var bad := 0
	var seen := {}
	for k in cell:
		var l: Array = cell[k]
		for i in l.size():
			for j in range(i + 1, l.size()):
				var key := Vector2i(mini(l[i], l[j]), maxi(l[i], l[j]))
				if seen.has(key):
					continue
				seen[key] = true
				var x: AABB = (boxes[l[i]] as AABB).intersection(boxes[l[j]])
				if x.size.x > 0.011 and x.size.y > 0.011 and x.size.z > 0.011:
					bad += 1
	eq(bad, 0, "box blocks overlapping")


func test_sizes_in_buckets() -> void:
	var a := _a()
	var fam := _fam()
	var bad := []
	for b: Dictionary in a.blocks:
		if String(b.shape.type) != "box":
			continue
		var f: Dictionary = fam[b.family]
		var vals: Array = (f.len as Array) + (f.h as Array) + (f.depth as Array)
		var lo := 99.0
		var hi := 0.0
		for v in vals:
			lo = minf(lo, float(v))
			hi = maxf(hi, float(v))
		for d in b.shape.size:
			if float(d) < lo - 0.011 or float(d) > hi + 0.011:
				bad.append("%s %s" % [b.family, d])
	eq(bad.size(), 0, "block dimensions outside their family's sizes: %s" % [bad.slice(0, 5)])


func test_through_layers() -> void:
	# What breaks through is wood (boards, joists) with no bedrock under it; nothing stone is a through-layer.
	var a := _a()
	var n := 0
	for b: Dictionary in a.blocks:
		if bool(b.through):
			n += 1
			eq(String(b.kind), "wood", "a through-layer block is wood")
			check(not bool(b.grounded), "a through-layer never rests on the bedrock")
		# (The fountain's own floor tiles lie on its platform, not on the bedrock.)
		if String(b.family) == "tile" and String(b.tag) != "fountain_floor":
			check(bool(b.grounded), "every floor tile lies on the bedrock (%s)" % b.tag)
	at_least(n, 10, "the gallery's boards and joists are marked")


func test_ward_behind_everything() -> void:
	var a := _a()
	var w: Dictionary = a.ward
	var out := 0
	for b: Dictionary in a.blocks:
		var ab: Array = b.aabb
		if float(ab[0]) < float(w.x0) or float(ab[3]) > float(w.x1) or float(ab[2]) < float(w.z0) or float(ab[5]) > float(w.z1) or float(ab[4]) > float(w.lid):
			out += 1
	eq(out, 0, "blocks outside the academy ward")
	for r: Dictionary in a.riders:
		check(int(r.block) >= 0, "rider %s rides on a block" % r.kind)
