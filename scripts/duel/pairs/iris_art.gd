extends RefCounted
## The almond is hollow, even at full dilation. Keep the silhouette
## clear of the victim's reticle and the held page.
const UP := Vector3.UP
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const GOLD := Color("edc977")
const SMOKE := Color("544d6a")
const INK := Color("161021")
const LINEN := Color("e7d8ce")


static func almond(out: Array,at: Vector3,side: Vector3,lift: Vector3,w: float,dilate: float) -> void:
	var size := clampf(0.092*w,0.034,0.158)
	var n := 31 if w>1.2 else 15
	for j: int in n:
		var u := float(j)/float(n-1)
		var height := sin(u*PI)*w*0.48
		var a := at + side*(u-0.5)*w*2.0
		out.append(VoxelShape.cube(a+lift*height,size*1.34,INK,0.08))
		out.append(VoxelShape.cube(a-lift*height,size,GOLD,0.92))
		if j%3==1:
			out.append(VoxelShape.cube(a+lift*(height+size),size*0.72,LINEN,1.03))
	for i: int in n:
		var d := side*cos(TAU*i/n)+lift*sin(TAU*i/n)
		out.append(VoxelShape.cube(at+d*w*(0.109+dilate*0.215),size,INK,0.055))
		out.append(VoxelShape.cube(at+d*w*(0.16+dilate*0.215),size*0.62,GOLD,0.96))


static func paint(c: Node,out: Array) -> void:
	var side: Vector3 = c.flat_aim().cross(UP)
	var t := 0.0 if c.quiet else float(c.age)
	var widen := 0.66 if c.quiet else smoothstep(0.0,0.58,t)
	if not c.posts.is_empty():
		var a: Vector3 = c.posts.front()
		var b: Vector3 = c.posts.back()
		var w := maxf(1.53,a.distance_to(b)*0.51)
		almond(out,a.lerp(b,0.5)+UP*(0.37+w*0.48),side,UP,w,widen)
		for foot: Vector3 in c.posts:
			for j in 5:
				out.append(VoxelShape.cube(foot+UP*(0.053+j*0.095),0.105-j*0.011,SMOKE,0.21))
	if c.halo.is_finite():
		var r := float(c.spec.radius_m)*clampf(c.age/float(c.cfg.ring_s),0.13,1.0)
		for i in 7:
			var d := side.rotated(UP,i*TAU/7.0)
			almond(out,c.halo+d*r,d.cross(UP),UP,0.36,widen)
	if not c.trap.is_empty():
		almond(out,c.trap.at+UP*0.074,side,c.flat_aim(),1.04,widen)
	if c.lamp.is_finite():
		almond(out,c.lamp,side,UP,0.52,widen)
	if c.coat>0.0 and is_instance_valid(c.source.head):
		var head: VoxelPart = c.source.head
		almond(out,head.to_global(UP*0.28),head.global_basis.x,head.global_basis.y,0.266,0.0)
	for q: Dictionary in c.puffs:
		var r := Tuning.f("combo.dark_adapt.radius_m")
		for i in 19:
			var a := i*2.4+t*0.43
			var p: Vector3 = q.at+Vector3(cos(a),0.31*sin(i*1.8+t),sin(a))*r
			out.append(VoxelShape.cube(p,0.166 if i%3==0 else 0.113,SMOKE,0.22))
	for q: Dictionary in c.eyes.values():
		if is_instance_valid(q.f):
			var point := Sight.point(q.f)
			if point.is_finite():
				almond(out,point+UP*0.41,side,UP,0.36,0.84 if c.quiet else smoothstep(0.0,0.32,c.age-float(q.born)))
