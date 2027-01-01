extends RefCounted
## What an eye meets that looks into a wound: rays at the very boxes his parts are DRAWN as (the robe and the skin, the cells a wound
## bares, the flesh laid behind them, the linen), each where it is drawn. Counting the voxels he is made of is not enough: a voxel can
## live and not be drawn, and then one looks into an empty shell, or clean through him (test_heart_fair.gd).

const NONE := 0
const SKIN := 1      # a fine voxel of his skin or his robe
const FLESH := 2     # a wound's cell, or the flesh laid behind it
const LIVING := 3    # living flesh that is not drawn
const DEAD := 4      # where a voxel is gone
const PAD := 16

var grids := []
var lo_hi := PackedVector3Array()   # two for each box: its corners, in its part
var kind := PackedByteArray()
var faces := PackedVector3Array()   # the way a fine voxel's skin faces, in its part
var of_part := []
var grown := 1.0   # his skin and robe drawn this much larger (no look slips through a hairline between two of their voxels)
var of_voxel := PackedInt32Array()


func _init(f, skin_k := 1.0) -> void:
	grown = skin_k
	for p: VoxelPart in f.parts:
		if p.fine.is_empty() or not p.fine.has("xf") or not p.fine.has("code"):
			continue
		var fsz: float = p.fine.fsz
		var dim := p.grid*2+Vector3i.ONE*PAD*2
		var g := {"p":p,"inv":p.global_transform.affine_inverse(),"fsz":fsz,"lo":-Vector3(p.grid)*fsz-Vector3.ONE*fsz*PAD,"dim":dim,"bins":{}}
		var wound: Dictionary = p.fine.wound
		var fill: Dictionary = p.fine.get("fill",{})
		var code: PackedInt32Array = p.fine.code
		var lps := p.local_positions()
		var su := ClothLayer.surface(p,false)
		for i in p.fx.size():
			var bared: bool = p.alive[i] == 1 and wound.has(i)
			var linen: bool = su != null and su.lin.has(i)
			if p.alive[i] == 1 and not bared and fill.has(i):
				_box(g,FineBody.fill_at(p,i),FLESH,i)
			for k in 8:
				var deep := (code[i]>>(2*k))&3
				var at := lps[i]+(Vector3(k&1,(k>>1)&1,(k>>2)&1)-Vector3.ONE*0.5)*fsz
				if p.alive[i] == 0:
					if deep > 0:
						_box(g,FineBody.mapped(p,p.fine.d,at),DEAD,i)
				elif bared:
					if deep > 0:
						_box(g,FineBody.mapped(p,p.fine.d,at,0.97 if deep == 1 else 1.0),FLESH,i)
				elif deep == 1 and linen:
					_box(g,FineBody.mapped(p,p.fine.d,at,0.97),SKIN,i)
				elif deep > 1 and not fill.has(i):
					_box(g,FineBody.mapped(p,p.fine.d,at),LIVING,i)
		var xf: Array = p.fine.xf
		var par: PackedInt32Array = p.fine.par
		var na: PackedFloat32Array = p.fine.na
		for s in xf.size():
			var t: Transform3D = xf[s]
			if par[s] >= 0 and p.alive[par[s]] == 0:
				_box(g,Transform3D(Basis(),t.origin),DEAD,par[s])
			elif t.basis.x.length_squared() > 1e-9 and (su == null or (su.px[s*4]&(ClothSurface.GONE|ClothSurface.FLAP)) == 0):
				_box(g,t,SKIN,par[s],_way(na[s]) if s < na.size() else Vector3.ZERO)
		grids.append(g)


func _box(g: Dictionary, t: Transform3D, what: int, voxel: int, face := Vector3.ZERO) -> void:
	var half := Vector3(t.basis.x.x,t.basis.y.y,t.basis.z.z)*float(g.fsz)*0.5*(grown if what == SKIN else 1.0)
	var n := kind.size()
	lo_hi.append(t.origin-half)
	lo_hi.append(t.origin+half)
	kind.append(what)
	faces.append(face)
	of_part.append(g.p)
	of_voxel.append(voxel)
	var a := Vector3i(((t.origin-half*0.999-g.lo)/g.fsz).floor())
	var b := Vector3i(((t.origin+half*0.999-g.lo)/g.fsz).floor())
	for x in range(a.x,b.x+1):
		for y in range(a.y,b.y+1):
			for z in range(a.z,b.z+1):
				var o: int = (x*g.dim.y+y)*g.dim.z+z
				if not g.bins.has(o):
					g.bins[o] = []
				g.bins[o].append(n)


static func _way(code: float) -> Vector3:
	if code <= 1.5:
		return Vector3.ZERO
	var k := floorf(code-1.5)
	var e := Vector2(floorf(k/32.0),fmod(k,32.0))/31.0*2.0-Vector2.ONE
	var w := Vector3(e.x,e.y,1.0-absf(e.x)-absf(e.y))
	var under := clampf(-w.z,0.0,1.0)
	w.x += -under if w.x >= 0.0 else under
	w.y += -under if w.y >= 0.0 else under
	return w.normalized()


func _enter(n: int, eye: Vector3, inv: Vector3) -> float:
	var a := (lo_hi[n*2]-eye)*inv
	var b := (lo_hi[n*2+1]-eye)*inv
	var near := a.min(b)
	var far := a.max(b)
	var t := maxf(near.x,maxf(near.y,near.z))
	return t if t <= minf(far.x,minf(far.y,far.z)) and t > 0.0 else INF


## Along `dir` from `eye`: {"wound": it goes in where a voxel of his is gone, "hit": what it meets (NONE: nothing, it looks through
## him), of which "part" and "voxel", "inside": the inner side of the robe or the skin, "missed": the part whose living flesh it passes, not drawn (or null)}.
func look(eye: Vector3, dir: Vector3, reach := 1.7) -> Dictionary:
	var best := INF
	var got := -1
	var dead := INF
	var living := INF
	var missed = null
	for g in grids:
		var e: Vector3 = g.inv*eye
		var d: Vector3 = (g.inv as Transform3D).basis*dir
		var inv := Vector3.ONE/d
		var from: Vector3 = (e-g.lo)/g.fsz
		var by: Vector3 = d*0.35
		var dim: Vector3i = g.dim
		var bins: Dictionary = g.bins
		var was := -1
		for n in int(reach/(float(g.fsz)*0.35)):
			if (n-2)*0.35*float(g.fsz) > best:
				break
			var c := from+by*n
			if c.x < 0.0 or c.y < 0.0 or c.z < 0.0 or c.x >= dim.x or c.y >= dim.y or c.z >= dim.z:
				continue
			var o := (int(c.x)*dim.y+int(c.y))*dim.z+int(c.z)
			if o == was or not bins.has(o):
				continue
			was = o
			for b: int in bins[o]:
				var t := _enter(b,e,inv)
				if t == INF:
					continue
				match kind[b]:
					DEAD: dead = minf(dead,t)
					LIVING:
						if t < living:
							living = t
							missed = g.p
					_:
						if t < best:
							best = t
							got = b
	var out := {"wound":dead < best,"hit":NONE,"inside":false,"missed":missed if living < best else null,"part":null,"voxel":-1}
	if got >= 0:
		out.hit = int(kind[got])
		out.part = of_part[got]
		out.voxel = of_voxel[got]
		out.inside = out.hit == SKIN and faces[got].dot((out.part as VoxelPart).global_basis.inverse()*dir) > 0.45
	return out


## From `turns` sides round `at`, `rays` by `rays` looks each: [looks that go into a wound; of them past living flesh that is not drawn
## and then clean through him; the same onto the inside of his robe; onto the inside of his robe with no flesh in the way]. `why`, a
## Dictionary, counts each kind and side.
func round_him(at: Vector3, turns := 12, rays := 40, why = null) -> PackedInt32Array:
	var k := PackedInt32Array([0,0,0,0])
	for a in turns:
		var way := Vector3.FORWARD.rotated(Vector3.UP,TAU*a/turns)
		var eye := at+way+Vector3.UP*0.1
		var z := eye.direction_to(at)
		var x := z.cross(Vector3.UP).normalized()
		var y := x.cross(z)
		for iy in rays:
			for ix in rays:
				var r := look(eye,(z+x*((ix+0.5)/rays-0.5)*0.5+y*((iy+0.5)/rays-0.5)*0.6).normalized())
				if not r.wound:
					continue
				k[0] += 1
				if r.hit == NONE and r.missed != null:
					k[1] += 1
				elif r.inside:
					k[2 if r.missed != null else 3] += 1
				else:
					continue
				if why != null:
					var s := "%s past %s @%d" % ["through" if r.hit == NONE else "inside "+String(r.part.part_name),"nothing" if r.missed == null else String(r.missed.part_name),a*360/turns]
					why[s] = int(why.get(s,0))+1
	return k


## Looks from all round and from above that meet the flesh behind a wound though they go into none: it stands out through his robe.
func stands_out(at: Vector3, turns := 12, rays := 50, why = null) -> int:
	var k := 0
	for a in turns*2:
		var eye := at+Vector3.FORWARD.rotated(Vector3.UP,TAU*a/turns)+Vector3.UP*(0.1 if a < turns else 1.2)
		var z := eye.direction_to(at)
		var x := z.cross(Vector3.UP).normalized()
		var y := x.cross(z)
		for iy in rays:
			for ix in rays:
				var r := look(eye,(z+x*((ix+0.5)/rays-0.5)*0.7+y*((iy+0.5)/rays-0.5)*0.9).normalized())
				if r.hit == FLESH and not r.wound:
					k += 1
					if why != null:
						var v := "%s %s" % [r.part.part_name,Vector3i(r.part.fx[r.voxel],r.part.fy[r.voxel],r.part.fz[r.voxel])]
						why[v] = int(why.get(v,0))+1
	return k
