extends RefCounted
## Trace in the current drawn pose of each rigid part. The Jolt proxy is for
## locomotion and cannot tell a surviving page from a hole in that page.
## Distances along the sweep are fractions of the original world segment.

const EPS := 0.000001
## Specks of light that hover round a body: a spell flies through them to what it was aimed at.
const AIRY := ["glints"]

# Slab interval of a ray against an axis aligned box.
static func _clip(p: Vector3, v: Vector3, lo: Vector3, hi: Vector3, end: float) -> Vector2:
	var first := 0.0
	var last := end
	for axis in 3:
		if absf(v[axis]) < EPS:
			if p[axis] < lo[axis] or p[axis] > hi[axis]:
				return Vector2(2, -1)
			continue
		var a := (lo[axis] - p[axis]) / v[axis]
		var b := (hi[axis] - p[axis]) / v[axis]
		first = maxf(first, minf(a,b))
		last = minf(last, maxf(a,b))
		if first > last:
			return Vector2(2, -1)
	return Vector2(first,last)


# Exact contact with a rounded box for a spherical missile. Between two box
# plane crossings the squared distance to a voxel is a quadratic. This avoids
# treating the square corners of a radius-expanded AABB as solid material.
static func _touch(p: Vector3, v: Vector3, sz: Vector3, r: float, end: float) -> float:
	var pad := Vector3.ONE * r
	var bracket := _clip(p,v,-pad,sz+pad,end)
	if bracket.x > bracket.y:
		return 2.0
	if r <= EPS:
		return bracket.x
	var start := float(bracket.x)
	var point := p + v * start
	if point.distance_squared_to(point.clamp(Vector3.ZERO,sz)) <= r*r + EPS*EPS:
		return start
	for n in 7:
		var next := float(bracket.y)
		for i in 3:
			if absf(v[i]) > EPS:
				var a := -p[i] / v[i]
				var b := (sz[i]-p[i]) / v[i]
				if a > start: next = minf(next, a)
				if b > start: next = minf(next, b)
		if next <= start:
			break
		var mid := p + v * ((start+next)*0.5)
		var delta := Vector3.ZERO
		var vel := Vector3.ZERO
		for i in 3:
			if mid[i] < 0.0 or mid[i] > sz[i]:
				delta[i] = p[i] + v[i]*start - (sz[i] if mid[i] > sz[i] else 0.0)
				vel[i] = v[i]
		var c := delta.length_squared() - r*r
		if c <= EPS*EPS:
			return start
		var a := vel.length_squared()
		var b := delta.dot(vel)
		var disc := b*b - a*c
		if a > EPS*EPS and b < 0.0 and disc >= 0.0:
			var hit := start + c / (-b + sqrt(disc))
			if hit <= next + EPS:
				return hit
		start = next
	return 2.0


static func actor(a: Creature, from: Vector3, delta: Vector3, radius: float, limit: float = 1.0) -> Dictionary:
	var art = a.visual
	if not is_instance_valid(art) or not art.visible or (art.cells.is_empty() and not art._paper):
		return {}
	var best := {}
	if art._paper:
		best = _folding(a,from,delta,radius,limit)
		limit = best.get("fraction",limit)
	if art.bones != null:
		return _bending(a,from,delta,radius,limit)
	for id in art._parts.size():
		var model: MeshInstance3D = art._parts[id]
		if not is_instance_valid(model) or not model.visible:
			continue
		var pose := model.global_transform
		if absf(pose.basis.determinant()) < 1.0e-10:
			continue
		var inv := pose.affine_inverse()
		var p := inv * from
		var v := inv.basis * delta
		var axes := pose.basis.get_scale().abs()
		var pad := Vector3.ONE * radius / axes
		var bounds := model.get_aabb()
		var span := _clip(p,v,bounds.position-pad,bounds.end+pad,limit)
		if span.x > span.y:
			continue
		# Shift from the exported mesh pivot back into the common source grid.
		var origin: Vector3 = art._rest[id] + a.extent * 0.5
		var unit: float = art.voxel_m
		var base := (p+origin) / unit
		var step := v / unit
		var lead := step.abs().max_axis_index()
		if absf(step[lead]) < EPS:
			continue
		var r := pad / unit
		var x0 := base[lead] + step[lead]*span.x
		var x1 := base[lead] + step[lead]*span.y
		var lo := maxi(0, floori(minf(x0,x1)-r[lead]-EPS))
		var hi := mini(art._dims[lead]-1, floori(maxf(x0,x1)+r[lead]+EPS))
		var u := (lead+1)%3
		var w := (lead+2)%3
		var size := axes * unit
		var zero := Vector3i.ZERO
		# Scan successive grid slices near to far. The two other axes only
		# need the footprint swept while crossing this particular slice.
		for k in range(hi-lo+1):
			var x := lo+k if step[lead] > 0 else hi-k
			var begin := (x-r[lead]-base[lead])/step[lead]
			var end := (x+1+r[lead]-base[lead])/step[lead]
			var entry := maxf(span.x,minf(begin,end))
			if entry > limit + EPS:
				break
			var exit := minf(limit,maxf(begin,end))
			var first := base + step * entry
			var last := base + step * exit
			var low := Vector3i((first.min(last)-r-Vector3.ONE*EPS).floor()).max(zero)
			var high := Vector3i((first.max(last)+r+Vector3.ONE*EPS).floor()).min(art._dims - Vector3i.ONE)
			var cell := Vector3i.ZERO
			cell[lead] = x
			for y in range(low[u],high[u]+1):
				cell[u] = y
				for z in range(low[w],high[w]+1):
					cell[w] = z
					if not art.cells.has(cell) or art._ids[art._slots[cell]] != id:
						continue
					var corner := Vector3(cell) * unit - origin
					var time := _touch((p-corner)*axes, v*axes, size, radius, limit)
					if time > limit or (time == limit and not best.is_empty()):
						continue
					limit = time
					var center := p + v*time
					var closest := center.clamp(corner,corner+Vector3.ONE*unit)
					var normal := pose.basis * (center-closest)
					if normal.length_squared() < EPS*EPS:
						var face := ((closest-corner)/unit - Vector3.ONE*0.5)
						var major := face.abs().max_axis_index()
						normal = pose.basis[major] * signf(face[major])
					var part: String = art._names[id]
					best = {"position":pose*closest, "normal":normal.normalized(), "part":part,
							"fraction":time, "cell":cell, "actor":a, "collider":a.body_for(part)}
	return best


# A body with bones: every cell stands where the bend has carried it, turned as the flesh there is. Parts that stand on the same
# frame are swept together; those on a joint of their own (CreatureRig.BENT) each on theirs.
static func _bending(a: Creature, from: Vector3, delta: Vector3, radius: float, limit: float) -> Dictionary:
	var art = a.visual
	var bones: CreatureBones = art.bones
	var unit: float = art.voxel_m
	var best := {}
	var groups := []
	for id in art._parts.size():
		var model: MeshInstance3D = art._parts[id]
		if not is_instance_valid(model) or not model.visible or art._names[id] in AIRY:
			continue
		var pose := model.global_transform.translated_local(-art._rest[id])
		var mine := []
		for g: Array in groups:
			if (g[0] as Transform3D).is_equal_approx(pose):
				mine = g
		if mine.is_empty():
			mine = [pose,{}]
			groups.append(mine)
		mine[1][id] = true
	for g: Array in groups:
		var pose: Transform3D = g[0]
		if absf(pose.basis.determinant()) < 1.0e-10:
			continue
		var inv := pose.affine_inverse()
		var p := inv*from
		var v := inv.basis*delta
		var scale := pose.basis.get_scale().abs().x
		var r := radius/scale
		var size := Vector3.ONE*unit
		var reach := r+unit*0.9
		for row: Array in bones.along(p,v,r,limit):
			if row[0] > limit:
				break
			for k: Vector3i in bones.beside(row[2],p,v,reach):
				if not art.cells.has(k) or not g[1].has(art._ids[art._slots[k]]):
					continue
				var c := bones.cell(k)
				if CreatureBones._enter(p,v,c,reach,limit) > limit:
					continue
				var turn := bones.now[bones.bone_of(k)].basis.orthonormalized()
				var back := turn.transposed()
				var q := back*(p-c)+size*0.5
				var w := back*v
				var time := _touch(q,w,size,r,limit)
				if time > limit or (time == limit and not best.is_empty()):
					continue
				limit = time
				var center := q+w*time
				var closest := center.clamp(Vector3.ZERO,size)
				var normal := center-closest
				if normal.length_squared() < EPS*EPS:
					var face := closest/unit-Vector3.ONE*0.5
					var major := face.abs().max_axis_index()
					normal = Vector3.ZERO
					normal[major] = signf(face[major])
				var part: String = art._names[art._ids[art._slots[k]]]
				best = {"position":pose*(turn*(closest-size*0.5)+c), "normal":(pose.basis*(turn*normal)).normalized(), "part":part,
						"fraction":time, "cell":k, "actor":a, "collider":a.body_for(part)}
	return best


# During a refold all four static poses are hidden. The moving sheet and
# separate solid rune still have their own physical cells in the current pose.
static func _folding(a: Creature, from: Vector3, delta: Vector3, radius: float, limit: float) -> Dictionary:
	var art = a.visual
	var paper = art._paper
	var best := {}
	var unit: float = art.voxel_m
	for knot in [true,false]:
		if not knot and paper.positions.is_empty():
			continue
		var pose: Transform3D = paper._rune.global_transform if knot else paper._moving.global_transform
		var inv := pose.affine_inverse()
		var p := inv * from
		var v := inv.basis * delta
		var axes := pose.basis.get_scale().abs()
		var reach := float(paper.KNOT_WIDTH)*unit*0.5 if knot else 1.8
		var half := Vector3.ONE*reach + Vector3.ONE*radius/axes
		if _clip(p,v,-half,half,limit).x > limit:
			continue
		var count: int = paper.KNOT_COUNT if knot else paper.positions.size()
		var size := Vector3.ONE * unit
		for i in count:
			if (knot and paper._knot_losses.has(i)) or (not knot and not art.cells.has(paper.keys[i])):
				continue
			var center: Vector3 = paper._knot_point(i) if knot else paper.positions[i]
			var corner := center - size * 0.5
			var time := _touch((p - corner)*axes, v*axes, size*axes, radius, limit)
			if time > limit or (time == limit and not best.is_empty()):
				continue
			limit = time
			var sphere := p + v*time
			var closest := sphere.clamp(corner,corner+size)
			var outward := pose.basis * (sphere-closest)
			var part: String = "knot" if knot else art.part_name_at(paper.keys[i])
			best = {"fraction":time,"part":part,"cell":paper._knot_grid(i) if knot else paper.keys[i],
					"position":pose*closest, "normal":outward.normalized() if outward.length_squared()>EPS*EPS else -delta.normalized(),
					"actor":a,"collider":a.body_for(part)}
	return best
