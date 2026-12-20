extends RefCounted
## Foldling material coordinates. IDs are always x + 40*y on the original
## page. Grid addresses are resolved against the actual VOX file only on load.
const PAGE := "foldling_sheet"
const COUNT := 1200
const STEPS := 4
static var _maps: Dictionary = {}
static var _spec: Dictionary = {}
static var _poses: Dictionary = {}
static var _creases: Dictionary = {}


static func _load_pose(key: String) -> Dictionary:
	if _poses.has(key):
		return _poses[key]
	if _maps.is_empty():
		_maps = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/fold_map.json"))
		_spec = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/folding.json"))
	var data: Dictionary = _maps[key].value
	var dims := Vector3i(data.dimensions[0],data.dimensions[1],data.dimensions[2])
	var unit: float = _spec.look.voxel_m.value
	var lookup := {}
	var pts := PackedVector3Array()
	var parts := PackedStringArray()
	var totals := {}
	var origin := Vector3.ZERO
	var rune_count := 0
	for id in COUNT:
		var row: Array = data.cells[id]
		var address := int(row[0])
		assert(not lookup.has(address))
		lookup[address] = id
		var cell := Vector3(address % dims.x, (address / dims.x) % dims.y, address / (dims.x*dims.y))
		var p := (cell + Vector3.ONE * 0.5 - Vector3(dims)*0.5) * unit
		pts.append(p)
		var label: String = data.parts[int(row[1])]
		parts.append(label)
		totals[label] = int(totals.get(label,0))+1
		if is_rune(id):
			origin += p
			rune_count += 1
	var vox := FileAccess.get_file_as_bytes("res://art/creatures/voxels/"+key+".vox")
	assert(vox.decode_u32(56) == COUNT)
	var ordered := PackedInt32Array()
	for i in COUNT:
		var off := 60 + i*4
		var address := vox[off]+dims.x*(vox[off+2]+dims.y*(dims.z-1-vox[off+1]))
		ordered.append(lookup[address])
	_poses[key] = {"ids":ordered,"points":pts,"parts":parts,"totals":totals,"origin":origin/rune_count}
	return _poses[key]


static func ids(key: String) -> PackedInt32Array:
	return _load_pose(key).ids


static func positions(key: String) -> PackedVector3Array:
	return _load_pose(key).points


static func part(key: String, id: int) -> String:
	return _load_pose(key).parts[id]


static func is_rune(id: int) -> bool:
	return id%40 >= 17 and id%40 < 23 and id/40 >= 12 and id/40 < 18


static func rune_center(key: String) -> Vector3:
	return _load_pose(key).origin


static func rune_loss(holes: Dictionary) -> float:
	var missing := 0
	for id: int in holes:
		if is_rune(id):
			missing += 1
	return float(missing)/36.0


static func locked(key: String, holes: Dictionary) -> bool:
	var pose := _load_pose(key)
	var lost := {}
	for id: int in holes:
		var label: String = pose.parts[id]
		lost[label] = int(lost.get(label,0))+1
		if float(lost[label]) >= float(pose.totals[label])*float(_spec.body.form_lock_share.value):
			return true
	return false


static func step_position(source: String, target: String, id: int, step: int) -> Vector3:
	return step_positions(source,target,step)[id]


static func step_positions(source: String, target: String, step: int) -> PackedVector3Array:
	if step <= 0 or source == target:
		return positions(source)
	if step >= STEPS:
		return positions(target)
	var key := source + "/" + target + str(step)
	if _creases.has(key):
		return _creases[key]
	var sheet := positions(PAGE)
	var out := PackedVector3Array()
	out.resize(COUNT)
	# First open the old folds outwards, then turn the central ridge and
	# tuck the new folds. In reverse the same three poses play backwards.
	var form: String = target if source == PAGE or (target != PAGE and step >= 2) else source
	var phase: int = step if source == PAGE else STEPS-step if target == PAGE else absi(2-step)*2
	var pose := positions(form)
	var span: float = phase/4.0
	var theta: float = span * PI*0.5
	var middle: bool = source != PAGE and target != PAGE and step==2
	for id in COUNT:
		var p := sheet[id]
		if middle:
			# The sheet is hinged at its central spine, not stretched flat.
			out[id] = Vector3(p.x*cos(PI/6),p.y,absf(p.x)*sin(PI/6))
		else:
			var side_fold := Vector3(p.x*cos(theta),p.y,absf(p.x)*sin(theta))
			var bent := side_fold.rotated(Vector3.RIGHT,theta)
			out[id] = bent.lerp(pose[id],span)
	if not middle:
		_stitch(out)
	_creases[key] = out
	return out


# Work from the central rune outwards. Each sheet cell is attached to both
# inward neighbours, so its centre can move at most one cube along any axis
# from either. This keeps folded legs and wings attached between rest poses.
static func _stitch(points: PackedVector3Array) -> void:
	var width := int(_spec.look.sheet_cells.value[0])
	var height := int(_spec.look.sheet_cells.value[1])
	var gap := Vector3.ONE * float(_spec.look.voxel_m.value) * 0.98
	for j in height:
		var y := (height-1)/2 + (j+1)/2 * (1 if j%2 else -1)
		for i in width:
			var x := (width-1)/2 + (i+1)/2 * (1 if i%2 else -1)
			var id := x + y*width
			var lo := Vector3(-INF,-INF,-INF)
			var hi := Vector3(INF,INF,INF)
			if j>0:
				var up := points[id + (width if j%2==0 else -width)]
				lo = up-gap
				hi = up+gap
			if i>0:
				var side := points[id + (1 if i%2==0 else -1)]
				lo = lo.max(side-gap)
				hi = hi.min(side+gap)
			points[id] = points[id].clamp(lo,hi)
