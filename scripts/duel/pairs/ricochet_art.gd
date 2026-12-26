extends RefCounted
## Ochre impact stone. When it fractures, a violet hand curls around each
## brown shard, tips it toward the old mark, then opens to pitch it away.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const STONE := [Color("473641"),Color("80533e"),Color("ac7953"),Color("dda371"),Color("f8d3a1")]
const LILAC := Color("9554f9")
const RIM := Color("f1caff")
const UP := Vector3.UP


static func _chip(out: Array, at: Vector3, s: float, angle: float, warm: float) -> void:
	var axes := Basis(Vector3(0.34,0.8,0.5).normalized(),angle)
	for x in range(-1,2):
		for y in range(-1,2):
			for z in range(-1,2):
				if absi(x)+absi(y)+absi(z) > 2 or (y < 0 and x > 0):
					continue
				var id := clampi(2+y+(1 if x < 0 else 0)-absi(z),0,4)
				var mark := z == 1 and (x == 0 or y == 0)
				var color: Color = STONE[id].lerp(RIM,warm) if mark else STONE[id]
				out.append(VoxelShape.cube(at+axes*Vector3(x,y,z)*s,s*1.19,color,warm if mark else 0.0))


static func rock(t: float, speed: float) -> Array:
	var out := []
	_chip(out,Vector3.ZERO,0.121,7.0*t,0.05)
	for j in 3:
		for i in 6:
			var a := j*TAU/3.0+t*4.0-i*0.17
			var q := Vector3(cos(a),sin(a),0.0)*(0.205-i*0.012)+Vector3.BACK*(i*0.007*speed)
			out.append(VoxelShape.cube(q,0.084-0.009*i,STONE[4-i%4],0.18))
	return out


static func chunk(t: float, speed: float, weight: float) -> Array:
	var out := []
	_chip(out,Vector3.ZERO,0.070*sqrt(weight),15.0*t,1.0-clampf(t*4.0,0.0,0.85))
	for i in 5:
		out.append(VoxelShape.cube(Vector3.BACK*(0.11+0.007*i*speed),0.07-0.009*i,RIM if i < 2 else LILAC,1.4-0.19*i))
	return out


static func _blocks(c: Node3D, out: Array) -> void:
	for b: Dictionary in c.wall_blocks:
		var xf: Transform3D = b.body.global_transform
		for row in 5:
			for x in 4:
				var torn := row == 4 and x in [1,2]
				if torn:
					continue
				var p := xf*Vector3((x-1.5)*b.size.x/4.0,(row-2)*b.size.y/5.0,0)
				out.append(VoxelShape.cube(p,0.277,STONE[(row+x)%3+1],0.0))
				if row == 2:
					for sign_ in [-1.0,1.0]:
						out.append(VoxelShape.cube(p+xf.basis.z*0.158*sign_,0.074,LILAC,1.05))
		Hand.far_cubes(out,Hand.facing(b.at+UP*0.71,c.flat_aim()),0.44,0.72)
	if (c.post as Vector3).is_finite():
		for i in 8:
			var y := (i+0.5)*float(c.cfg.tall_m)/8.0
			var p: Vector3 = c.post+UP*y
			for j in 5:
				var a := TAU*j/5.0+i*0.30+sin(float(c.age)*2.9+i*0.16)*0.12
				var d := Vector3(cos(a),0,sin(a))
				out.append(VoxelShape.cube(p+d*(0.215+0.048*cos(i*2.1)),0.268,STONE[(i+j)%4],0.0))
				if i%2 == 1:
					out.append(VoxelShape.cube(p+d*0.38-UP*0.105,0.08,LILAC,1.15))
		Hand.far_cubes(out,Hand.facing(c.post+UP*float(c.cfg.tall_m),c.flat_aim()),0.59,0.36)


static func paint(c: Node3D, out: Array) -> void:
	_blocks(c,out)
	for b: Dictionary in c.held_stones:
		var w := clampf((float(c.grip.t)-float(c.cfg.catch_s))/float(c.cfg.warm_s),0.0,1.0)
		var curl := sin(PI*w*0.93)
		var dir := (b.at as Vector3).direction_to(b.to)
		var hand := Hand.facing(b.at+UP*0.155-dir*0.065,dir)
		Hand.far_cubes(out,hand,0.37+0.11*curl,0.15+0.83*curl,0.65+w,int(b.i)%2==0)
		_chip(out,b.at,0.070*sqrt(float(b.weight)),w*3.2+int(b.i),w)
	if not c.ray.is_empty():
		var beam: Dictionary = c.ray
		var n := clampi(ceili((beam.from as Vector3).distance_to(beam.to)*8.0),2,130)
		for i in n:
			var u := (i+fposmod(float(c.age)*9.0,1.0))/n
			var p := (beam.from as Vector3).lerp(beam.to,u)
			out.append(VoxelShape.cube(p,0.083 if i%4 else 0.132,LILAC if i%4 else STONE[4],0.84))
	if not c.trap.is_empty():
		# A cracked paving slab with three raised chevrons.
		var dir: Vector3 = c.flat_aim()
		var side := dir.cross(UP)
		for x in range(-3,4):
			for z in range(-3,4):
				var p: Vector3 = c.trap.at+side*0.146*x+dir*0.146*z
				var cut := z == 2-absi(x) or z == -1-absi(x)
				out.append(VoxelShape.cube(p+UP*(0.075 if cut else 0.008),0.154,LILAC if cut else STONE[(x+z+6)%3],1.0 if cut else 0.0))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 5:
			var a := float(c.age)*1.4+i*TAU/5.0
			var p: Vector3 = c.source.torso.global_position+Vector3(0.46*cos(a),0.22+0.15*sin(a*2.0),0.46*sin(a))
			_chip(out,p,0.067,a,0.48)
