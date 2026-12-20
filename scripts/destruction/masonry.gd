class_name Masonry
extends RefCounted
## Places a structure asset (docs/tech/destruction.md section 5): art/voxel/<name>_blocks.json (made by
## tools/gen_masonry_art.py) becomes one sleeping Breakable per block (its whole shape: box, cylinder or the model's
## convex hull; its hit points by material x its volume over masonry.hp_ref_m3, held to masonry.hp_scale_min/_max, x the
## block's own hp_mul), registered in the map's Structure with what it rests on and hangs from (ids are the asset's, in
## order), and drawn by MasonryDraw's batches. Every model's pieces are read and their shapes made here (Breakable.warm),
## so the first blow never stalls a fight. Returns the asset with "ids" (asset id -> node id) and "by_tag".

const NEED := {"ends": StructureGraph.NEED_ENDS, "all": StructureGraph.NEED_ALL}


static func load_asset(name_: String) -> Dictionary:
	var txt := FileAccess.get_file_as_string("res://art/voxel/%s_blocks.json" % name_)
	var d = JSON.parse_string(txt)
	return d if d is Dictionary else {}


## `xf` moves the whole asset (a sliced map asset is made in its map's frame: identity).
static func place(holder: Node3D, name_: String, s: Structure, drawn: bool, xf := Transform3D.IDENTITY) -> Dictionary:
	var asset := load_asset(name_)
	if asset.is_empty():
		push_error("Masonry: no asset %s" % name_)
		return {}
	var blocks: Array = asset.blocks
	if blocks.size() + s.size() > Tuning.i("structure.max_nodes"):
		push_error("Masonry: %s would hold more than structure.max_nodes" % name_)
		return {}
	var hf := "res://art/voxel/%s_hulls.json" % name_
	if FileAccess.file_exists(hf):
		var hd = JSON.parse_string(FileAccess.get_file_as_string(hf))
		if hd is Dictionary:
			Breakable.hulls.merge(hd, true)
	var models: Array = (asset.models as Dictionary).keys()
	models.sort()
	for m in models:
		Breakable.warm(String(m), true)
	var base := s.size()
	var stack_base := s.stacks.size()
	var group_base := s.graph.groups.size()
	var stack_names: Array = asset.get("stacks", [])
	var stack_lists := []
	for _i in stack_names.size():
		stack_lists.append([])
	var hp_ref := Tuning.f("masonry.hp_ref_m3")
	var celled := asset.has("cells")
	var yaw0 := xf.basis.get_euler().y
	var ids := []
	var by_tag := {}
	for bd: Dictionary in blocks:
		var model := String(bd.model)
		var sh: Dictionary = bd.shape
		var shape: Shape3D
		var at := Vector3.ZERO
		match String(sh.type):
			"box":
				var bs := BoxShape3D.new()
				bs.size = _v3(sh.size)
				shape = bs
				at = _v3(sh.get("at", [0, 0, 0]))
			"prism":
				# (A floor tile that does not fill its box: a flat-topped prism over its footprint, tools/slice_map_art.py.)
				var pts := PackedVector3Array()
				var fl: Array = sh.points
				for i in range(0, fl.size() - 2, 3):
					pts.append(Vector3(float(fl[i]), float(fl[i + 1]), float(fl[i + 2])))
				var cp := ConvexPolygonShape3D.new()
				cp.points = pts
				shape = cp
			"cyl":
				var cy := CylinderShape3D.new()
				cy.radius = float(sh.r)
				cy.height = float(sh.h)
				shape = cy
			_:
				shape = MasonryDraw.convex(model)
		var vol_m3 := float(bd.litres) / 1000.0
		var hp_mul := clampf(vol_m3 / hp_ref, Tuning.f("masonry.hp_scale_min"), Tuning.f("masonry.hp_scale_max")) * float(bd.get("hp_mul", 1.0))
		var b := Breakable.make(holder, model, String(bd.kind), xf * _v3(bd.pos), float(bd.yaw) + yaw0, shape, at, [], {}, false, hp_mul)
		b.solid_rubble = true
		b.masonry = true
		b.family = String(bd.family)
		b.litres_total = float(bd.litres)
		var wb: Array = bd.aabb
		var world_box := xf * AABB(Vector3(wb[0], wb[1], wb[2]), Vector3(float(wb[3]) - float(wb[0]), float(wb[4]) - float(wb[1]), float(wb[5]) - float(wb[2])))
		b.local_box = b.global_transform.affine_inverse() * world_box
		if bool(bd.get("through", false)):
			b.set_meta("through", true)
		b.set_meta("tag", String(bd.tag))
		var rests := PackedInt32Array()
		for r in bd.rests_on:
			rests.append(base + int(r))
		var sides := PackedInt32Array()
		for x in bd.get("sides", []):
			sides.append(int(x))
		var hangs := PackedInt32Array()
		for h in bd.get("hangs_from", []):
			hangs.append(base + int(h))
		var need_v = bd.need
		var need: int = NEED[need_v] if need_v is String else int(need_v)
		var st := int(bd.get("stack", -1))
		var gid := int(bd.group)
		var id := s.register(b, rests, need, gid + group_base if gid >= 0 else -1, bool(bd.grounded), hangs, sides, b.family, st + stack_base if st >= 0 else -1)
		ids.append(id)
		if st >= 0:
			(stack_lists[st] as Array).append(id)
		var tag := String(bd.tag)
		if not by_tag.has(tag):
			by_tag[tag] = []
		(by_tag[tag] as Array).append(id)
		if drawn and s.draw != null and not celled:
			s.draw.add(id, model, b.global_transform)
	for gk in (asset.get("groups", {}) as Dictionary):
		var g: Dictionary = asset.groups[gk]
		var sup := PackedInt32Array()
		for x in g.supports:
			sup.append(base + int(x))
		var sd := PackedInt32Array()
		for x in g.get("sides", []):
			sd.append(int(x))
		s.graph.set_group(int(gk) + group_base, sup, sd)
	# Stacks: bottom first (by height, then id).
	for i in stack_lists.size():
		var l: Array = stack_lists[i]
		l.sort_custom(func(a: int, b: int) -> bool:
			var ya := (s.blocks[a] as Breakable).global_position.y
			var yb := (s.blocks[b] as Breakable).global_position.y
			return ya < yb or (ya == yb and a < b))
		s.stacks.append(PackedInt32Array(l))
	if drawn and s.draw != null:
		if celled:
			for c: Dictionary in asset.cells:
				var cid := []
				for i in c.blocks:
					cid.append(int(ids[int(i)]))
				s.draw.add_cell(String(c.model), cid, xf)
		s.draw.build()
	asset["ids"] = ids
	asset["by_tag"] = by_tag
	return asset


static func _v3(a) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))
