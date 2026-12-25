class_name CreatureBones
extends RefCounted
## A soft skeleton inside a creature's voxels (art/creatures/source/bones.py bakes it; docs/tech/creature_motion.md). The model is
## one piece of cells; its bones bend it: every corner between cells follows up to four bones, so rows of cells curve and never tear.
## The same bend moves what is seen (the vertex shader), what is struck (bend, near) and what is touched (follow: the collider's
## boxes). A motion (scripts/creatures/motion/) only says how each bone stands; the weight of the body adds the follow-through.
## Space: metres from the middle of the model, as the creature's own body.
const DIR := "res://art/creatures/bones/"
const STRETCH := 1.6                 # how much farther apart a bend may pull the cells of a block
const SPILT := ["pool"]             # bones of what lies on the floor and is not flesh: no solid box follows them
const BLOCK := 8                    # cells a side: how the cells are looked up after a bend
const SHADER := """
uniform sampler2D bone_map : filter_nearest, repeat_disable;
uniform ivec3 corner_dims;
uniform vec3 half_size;
uniform vec4 bones[96];
vec3 bone_point(int b, vec3 p) { vec4 q = vec4(p,1.0); return vec3(dot(bones[b*3],q),dot(bones[b*3+1],q),dot(bones[b*3+2],q)); }
vec3 bone_way(int b, vec3 p) { return vec3(dot(bones[b*3].xyz,p),dot(bones[b*3+1].xyz,p),dot(bones[b*3+2].xyz,p)); }
void bone_bend(vec3 at, int layer, inout vec3 p, inout vec3 way) {
    ivec3 k = clamp(ivec3(round(at)),ivec3(0),corner_dims-ivec3(1));
    int i = 2*(k.x + corner_dims.x*(k.y + corner_dims.y*(k.z + corner_dims.z*layer)));
    ivec4 b = ivec4(texelFetch(bone_map,ivec2(i%2048,i/2048),0)*255.0+0.5);
    vec3 w = texelFetch(bone_map,ivec2(i%2048+1,i/2048),0).xyz;
    float first = 1.0-w.x-w.y-w.z;
    vec3 q = bone_point(b.x,p)*first;
    vec3 n = bone_way(b.x,way)*first;
    if (w.x > 0.0) { q += bone_point(b.y,p)*w.x; n += bone_way(b.y,way)*w.x; }
    if (w.y > 0.0) { q += bone_point(b.z,p)*w.y; n += bone_way(b.z,way)*w.y; }
    if (w.z > 0.0) { q += bone_point(b.w,p)*w.z; n += bone_way(b.w,way)*w.z; }
    p = q;
    way = normalize(n);
}
"""
static var _models := {}

var model: Dictionary
var ids: Array = []                 # bone names, parents before their children
var parent := PackedInt32Array()
var at := PackedVector3Array()
var length := PackedFloat32Array()
var frame: Array[Basis] = []        # each bone's own axes: x its side (nod), y its up (turn), z along it (roll)
var rot := PackedVector3Array()     # how far each stands from rest: nod, turn, roll (radians)
var size := PackedVector3Array()    # and how it swells: across x, across y, along
var shift := PackedVector3Array()   # and how far it has slid from its joint (model axes)
var now: Array[Transform3D] = []    # the bend itself, model space to model space
var _sway := PackedVector3Array()
var _rate := PackedVector3Array()
var _dims: Vector3i                 # corners
var _grid: PackedByteArray
var _unit: float
var _half: Vector3
var _blocks := {}                   # block -> cells
var _lists: Array = []              # the same blocks in order: their cells,
var _heart: Array[Vector3i] = []    # the cell in the middle of each,
var _reach := PackedFloat32Array()  # how far the others lie from it at rest (metres),
var _seen_at := PackedVector3Array() # and where that middle stands in this pose (empty: not asked yet)
var _all := AABB()
var _was := Vector3.ZERO
var _spin := Vector3.ZERO
var _begun := false


static func of(key: String, unit: float, extent: Vector3) -> CreatureBones:
	if not _models.has(key):
		var path := DIR+key+".json"
		_models[key] = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
		if not _models[key].is_empty():
			var info: Dictionary = _models[key]
			info.raw = Marshalls.base64_to_raw(info.grid).decompress(int(info.bytes),FileAccess.COMPRESSION_DEFLATE)
			info.erase("grid")
			var img := PackedByteArray(info.raw)
			var rows := ceili(img.size()/4.0/2048.0)
			img.resize(rows*2048*4)
			info.map = ImageTexture.create_from_image(Image.create_from_data(2048,rows,false,Image.FORMAT_RGBA8,img))
	if _models[key].is_empty():
		return null
	var b := CreatureBones.new()
	b._open(_models[key],unit,extent)
	return b


func _open(info: Dictionary, unit: float, extent: Vector3) -> void:
	model = info
	_unit = unit
	_half = extent*0.5
	_dims = Vector3i(int(info.dims[0]),int(info.dims[1]),int(info.dims[2]))
	_grid = info.raw
	for row: Dictionary in info.bones:
		ids.append(row.id)
		parent.append(int(row.parent))
		var p := Vector3(row.at[0],row.at[1],row.at[2])
		var way := Vector3(row.tip[0],row.tip[1],row.tip[2])-p
		at.append(p)
		length.append(way.length())
		var z := way.normalized() if way.length() > 0.001 else Vector3.BACK
		# Its side: square to it and level, or the model's own side for a bone that stands upright.
		var x := Vector3.BACK if absf(z.z) < 0.7 else Vector3.RIGHT
		x = (x-z*x.dot(z)).normalized()
		frame.append(Basis(x,z.cross(x),z))
		rot.append(Vector3.ZERO)
		size.append(Vector3.ONE)
		shift.append(Vector3.ZERO)
		now.append(Transform3D.IDENTITY)
		_sway.append(Vector3.ZERO)
		_rate.append(Vector3.ZERO)


func index(id: String) -> int:
	return ids.find(id)


func rest() -> void:
	for i in ids.size():
		rot[i] = Vector3.ZERO
		size[i] = Vector3.ONE
		shift[i] = Vector3.ZERO


## Where each bone stands now, from `rot`, `size`, `shift` and the follow-through.
func settle() -> void:
	for i in ids.size():
		var turn := rot[i]+_sway[i]
		var f := frame[i]
		var b := f*Basis.from_euler(Vector3(turn.x,turn.y,turn.z))
		if size[i] != Vector3.ONE:
			b = b.scaled_local(size[i])
		b = b*f.transposed()
		var own := Transform3D(b,at[i]-b*at[i]+shift[i])
		now[i] = now[parent[i]]*own if parent[i] >= 0 else own
	_seen_at = PackedVector3Array()


## The body's own weight: what hangs far from its middle is left behind when it sets off or turns, and swings on when it stops.
## `loose`: how far each bone gives (0: none), `k`, `c`: how hard it is drawn back and how soon it is still.
func follow_through(body: Node3D, velocity: Vector3, spin: Vector3, dt: float, loose: PackedFloat32Array, k: float, c: float, most := 0.5) -> void:
	if dt <= 0.0:
		return
	if not _begun:
		_begun = true
		_was = velocity
		_spin = spin
	var turn := body.global_basis.orthonormalized().inverse()
	var a := turn*((velocity-_was)/dt).limit_length(40.0)
	var alpha := turn*((spin-_spin)/dt).limit_length(40.0)
	var drag := turn*velocity
	_was = velocity
	_spin = spin
	for i in ids.size():
		if loose[i] <= 0.0:
			continue
		var tip := at[i]+frame[i].z*length[i]
		var pull := -(a+alpha.cross(tip))*0.55-drag*1.6      # (what holds it back, at its own place)
		var f := frame[i]
		# A pull along the bone's up nods it, one along its side turns it.
		var want := Vector3(-pull.dot(f.y),pull.dot(f.x),0.0)*loose[i]
		_rate[i] += (want-_sway[i]*k-_rate[i]*c)*dt
		_sway[i] = (_sway[i]+_rate[i]*dt).limit_length(most)


## A blow at `p` (model space) with `way`: the bones near it are thrown and come back.
func strike(p: Vector3, way: Vector3, k: float) -> void:
	for i in range(1,ids.size()):
		var mid := now[i]*(at[i]+frame[i].z*length[i]*0.5)
		var near := clampf(1.0-mid.distance_to(p)/(_half.length()*0.6),0.0,1.0)
		if near > 0.0:
			var f := (now[i].basis*frame[i]).orthonormalized()
			_rate[i] += Vector3(-way.dot(f.y),way.dot(f.x),0.0)*k*near


func _corner(c: Vector3i, layer: int) -> int:
	return 8*(c.x+_dims.x*(c.y+_dims.y*(c.z+_dims.z*layer)))


## Where the middle of cell `k` stands (model space).
func cell(k: Vector3i) -> Vector3:
	var p := (Vector3(k)+Vector3.ONE*0.5)*_unit-_half
	var i := _corner(k,int(_grid[_corner(k,0)+7]))
	var held := now[_grid[i]]*p
	var out := held
	for n in range(1,4):
		var w := _grid[i+3+n]
		if w > 0:
			out += (now[_grid[i+n]]*p-held)*(w/255.0)
	return out


func layer_of(k: Vector3i) -> int:
	return _grid[_corner(k,0)+7]


func bone_of(k: Vector3i) -> int:
	return _grid[_corner(k,int(_grid[_corner(k,0)+7]))]


## A place of the body at rest, where the bend has carried it (the layer of the cell there, or the first).
func bend(p: Vector3) -> Vector3:
	var k := Vector3i(((p+_half)/_unit).floor()).clamp(Vector3i.ZERO,_dims-Vector3i.ONE*2)
	return cell(k)+p-((Vector3(k)+Vector3.ONE*0.5)*_unit-_half)


## How the flesh at `p` has turned and gone: for a mark that lies on the skin.
func frame_at(p: Vector3) -> Transform3D:
	var k := Vector3i(((p+_half)/_unit).floor()).clamp(Vector3i.ZERO,_dims-Vector3i.ONE*2)
	var i := _corner(k,layer_of(k))
	return now[_grid[i]].interpolate_with(now[_grid[i+1]],float(_grid[i+4])/255.0)


## How the flesh nearest to `p` has turned and gone (model space at rest -> now), as one stiff piece: for what is painted on the
## body, hangs from it or floats just off it. The nearest cell is looked for once a place.
var _skin := {}
func flesh(p: Vector3) -> Transform3D:
	var spot := Vector3i((p*50.0).round())
	if not _skin.has(spot):
		if _skin.size() > 600:
			_skin.clear()
		_skin[spot] = _nearest_cell(p)
	var k: Vector3i = _skin[spot]
	var r := (Vector3(k)+Vector3.ONE*0.5)*_unit-_half
	var turn := frame_at(r).basis.orthonormalized()
	return Transform3D(turn,cell(k)-turn*r)


func _nearest_cell(p: Vector3) -> Vector3i:
	var f := (p+_half)/_unit-Vector3.ONE*0.5
	var best := INF
	var at_ := Vector3i(f.round()).clamp(Vector3i.ZERO,_dims-Vector3i.ONE*2)
	var order := []
	for b: Vector3i in _blocks:
		order.append([(Vector3(b*BLOCK)+Vector3.ONE*(BLOCK-1)*0.5).distance_to(f),b])
	order.sort_custom(func(x,y): return x[0] < y[0])
	for row: Array in order:
		if row[0]-BLOCK > best:
			break
		for k: Vector3i in _blocks[row[1]]:
			var gap := Vector3(k).distance_to(f)
			if gap < best:
				best = gap
				at_ = k
	return at_


func sort_cells(cells: Dictionary) -> void:
	_blocks.clear()
	for k: Vector3i in cells:
		var b := k/BLOCK
		if not _blocks.has(b):
			_blocks[b] = []
		_blocks[b].append(k)
	_heart.clear()
	_reach.clear()
	for b: Vector3i in _blocks:
		var list: Array = _blocks[b]
		var box := AABB(list[0],Vector3.ZERO)
		for k: Vector3i in list:
			box = box.expand(k)
		var mid := box.get_center()
		var best: Vector3i = list[0]
		for k: Vector3i in list:
			if Vector3(k).distance_squared_to(mid) < Vector3(best).distance_squared_to(mid):
				best = k
		var far := 0.0
		for k: Vector3i in list:
			far = maxf(far,Vector3(k).distance_to(best))
		_heart.append(best)
		_reach.append((far+0.9)*_unit)
	_lists = _blocks.values()
	_seen_at = PackedVector3Array()


## The blocks of cells a ball of radius `r` may touch on its way from `p` over `v`, nearest first: [[the earliest share of the way,
## the cells], ...]. Model space, bent. Where the blocks stand is worked out once a pose, and only when something asks.
func along(p: Vector3, v: Vector3, r: float, limit: float) -> Array:
	_look()
	var out := []
	var end := p+v*limit
	if not _all.grow(r).has_point(p) and not _all.grow(r).intersects_segment(p,end):
		return out
	for i in _seen_at.size():
		var at_ := _enter(p,v,_seen_at[i],_reach[i]*STRETCH+r,limit)
		if at_ <= limit:
			out.append([at_,_lists[i],i])
	out.sort_custom(func(x,y): return x[0] < y[0])
	return out


## Of block `i`, the cells whose middle may come within `r` of the line from `p` over `v`: judged by how the block's own middle lies,
## with room for the bend inside it, so that hardly a cell has to be placed for nothing.
func beside(i: int, p: Vector3, v: Vector3, r: float) -> Array:
	var out := []
	var f := frame_at((Vector3(_heart[i])+Vector3.ONE*0.5)*_unit-_half)
	var way := v.normalized()
	var o := f*(Vector3.ONE*0.5*_unit-_half)-p
	var b := f.basis*_unit
	var room := r+_reach[i]*(STRETCH-1.0)
	room *= room
	for k: Vector3i in _lists[i]:
		var d := o+b*Vector3(k)
		var s := d.dot(way)
		if d.length_squared()-s*s <= room:
			out.append(k)
	return out


func _look() -> void:
	if not _seen_at.is_empty():
		return
	_seen_at.resize(_heart.size())
	_all = AABB()
	for i in _heart.size():
		var c := cell(_heart[i])
		_seen_at[i] = c
		var room := _reach[i]*STRETCH
		var box := AABB(c-Vector3.ONE*room,Vector3.ONE*room*2.0)
		_all = box if i == 0 else _all.merge(box)


## When the way from `p` over `v` first comes within `r` of `c` (2: never before `limit`).
static func _enter(p: Vector3, v: Vector3, c: Vector3, r: float, limit: float) -> float:
	var d := p-c
	var gap := d.length_squared()-r*r
	if gap <= 0.0:
		return 0.0
	var a := v.length_squared()
	var b := d.dot(v)
	var disc := b*b-a*gap
	if a < 1.0e-12 or b >= 0.0 or disc < 0.0:
		return 2.0
	var t := (-b-sqrt(disc))/a
	return t if t <= limit else 2.0


## The live cell of the parts `only` nearest to `p` (model space, bent): [cell, distance], or nothing nearer than `most`.
func nearest(p: Vector3, cells: Dictionary, ids_: PackedByteArray, slots: Dictionary, only: Dictionary, most: float) -> Array:
	_look()
	var order := []
	for i in _seen_at.size():
		var gap := _seen_at[i].distance_to(p)-_reach[i]*STRETCH
		if gap < most:
			order.append([gap,i])
	order.sort_custom(func(x,y): return x[0] < y[0])
	var best := most
	var out := []
	for row: Array in order:
		if row[0] > best:
			break
		var i: int = row[1]
		# How the block's middle lies tells about where the rest are; only those that may beat the best are placed exactly.
		var f := frame_at((Vector3(_heart[i])+Vector3.ONE*0.5)*_unit-_half)
		var o := f*(Vector3.ONE*0.5*_unit-_half)-p
		var b := f.basis*_unit
		var slack := _reach[i]*(STRETCH-1.0)
		var likely := []
		var least := INF
		for k: Vector3i in _lists[i]:
			var d := (o+b*Vector3(k)).length()
			if d < minf(best,least)+slack and cells.has(k) and only.has(ids_[slots[k]]):
				least = minf(least,d)
				likely.append([d,k])
		likely.sort_custom(func(x,y): return x[0] < y[0])
		for it: Array in likely:
			if it[0] > best+slack:
				break
			var d := cell(it[1]).distance_to(p)
			if d < best:
				best = d
				out = [it[1],d]
	return out


func bind(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("bone_map",model.map)
	mat.set_shader_parameter("corner_dims",_dims)
	mat.set_shader_parameter("half_size",_half)


## The bend as the shader reads it.
func rows() -> PackedVector4Array:
	var out := PackedVector4Array()
	out.resize(96)
	for i in mini(ids.size(),32):
		var t := now[i]
		out[i*3] = Vector4(t.basis.x.x,t.basis.y.x,t.basis.z.x,t.origin.x)
		out[i*3+1] = Vector4(t.basis.x.y,t.basis.y.y,t.basis.z.y,t.origin.y)
		out[i*3+2] = Vector4(t.basis.x.z,t.basis.y.z,t.basis.z.z,t.origin.z)
	return out
