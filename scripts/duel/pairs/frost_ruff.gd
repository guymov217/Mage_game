extends RefCounted
## A folding ruff of facets sits exactly at the joint. Its teeth unfold
## during the warning time and lock into a single bright cold seam.
const UP := Vector3.UP
const RIME := Color("c0fbff")
const MILK := Color("f8ffff")
const CYAN := Color("53cfe9")
const SLATE := Color("25487a")
const VIOLET := Color("a595ef")


static func _tusk(out: Array, root: Vector3, length: Vector3, width: float, n: int) -> void:
	for i in n:
		var u := (i+0.5)/n
		var p := root + length*u
		var shade := MILK if i == n-1 else CYAN if i%3 == 0 else RIME if i > 1 else SLATE
		out.append(VoxelShape.cube(p,width*(1.0-0.65*u),shade,0.42+u*0.6,0.88,0.97))


static func flight(out: Array, t: float) -> void:
	var axis := Vector3.FORWARD
	for i in 7:
		var d := UP.rotated(axis,TAU*i/7.0 - t*3.37)
		var p := d*0.171 + axis*0.11
		_tusk(out,p,d*0.229 - axis*0.6,0.109,8)
		out.append(VoxelShape.cube(p - axis*0.212,0.091,VIOLET,0.67,1.0,0.91))


static func _ruff(c: Node, out: Array, q: Dictionary, t: float) -> void:
	if not c._live(q):
		return
	var p: VoxelPart = q.p
	var f: Fighter = q.f
	var point: Vector3 = c._site(f,p)
	var lift := smoothstep(0.0,float(c.cfg.show_s),t-float(q.born))
	var thaw := clampf((float(q.end)-t)/0.14,0.0,1.0)
	var height := 0.14 + 0.08*lift
	var r := clampf(maxf(p.half_ext.x,p.half_ext.z)+0.029,0.153,0.423)
	var top := p.global_basis.y
	var edge := p.global_basis.x
	for i in 15:
		var u := i/15.0
		var dir := edge.rotated(top,u*TAU)
		var root := point + dir*r
		var high := height*(0.68+0.36*absf(sin(3.0*PI*u)))
		var rib := (dir*(0.97-0.54*lift) + top*(0.16+0.84*lift))*high*thaw
		_tusk(out,root - top*0.058,rib,0.086*thaw,4)
		out.append(VoxelShape.cube(root - top*0.035,0.093*thaw,MILK if lift >= 1.0 else VIOLET,0.83+lift*0.49,0.97,0.95))
		if i%3 == 0:
			_tusk(out,root,(-top + dir*0.78)*high*thaw,0.069*thaw,4)


static func _pane(c: Node, out: Array, t: float) -> void:
	var centre: Vector3 = c.pane.at
	var side: Vector3 = c.pane.side
	var span := float(c.pane.r)
	var fall := float(c.gaze.wall_h)
	var rise := smoothstep(0.0,0.29,t)
	for k: int in [-1,1]:
		# Wide, horizontal frost feathers recede into the brow. Two
		# hooked tusks frame a large arch of negative space below it.
		for i in 5:
			var shoulder := centre + side*k*span*(0.39+0.072*i)
			var wing := side*k*(0.81+span*0.24-0.11*i) + UP*(0.82-0.2*i)
			_tusk(out,shoulder,wing*rise,0.263,11)
			for j in 4:
				var u := (j+1)*0.18
				var at := shoulder + wing*u*rise
				var h := UP * rise * (0.451 - 0.071*j)
				_tusk(out,at,h + side*k*0.173,0.108,5)
		for i in 9:
			var u := (i+0.5)/9
			var at := centre + side*k*u*span - UP*0.173
			var tooth := -UP * (fall-0.172) * pow(u,1.82) + side*k*(1.0-u)*0.29
			_tusk(out,at,tooth*rise,0.158,9)
			if i%3 == 1:
				out.append(VoxelShape.cube(at+tooth*rise,0.083,VIOLET,0.84))
		for i in 8:
			var u := fposmod(t*0.71+i/8.0,1.0)
			var p := centre + side*k*(span*0.76+0.141*cos(2.3*i)) - UP*fall*u
			out.append(VoxelShape.cube(p,0.071*(1.0-u),RIME,0.67))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var way: Vector3 = c.flat_aim()
	var side := way.cross(UP)
	for q: Dictionary in c.collars.values():
		_ruff(c,out,q,t)
	if not c.pane.is_empty():
		_pane(c,out,t)
	if c.tower.is_finite():
		var foot: Vector3 = c.tower - UP*float(c.gaze.pipe_h)
		var crown := foot.lerp(c.tower,smoothstep(0.0,float(c.gaze.pipe_s),t))
		for i in 9:
			var dir := way.rotated(UP,TAU*i/9.0)
			var p := foot+dir*0.58
			_tusk(out,p,crown-p+dir*0.19,0.191,12)
			_tusk(out,crown+dir*0.37,UP*(0.41+i%3*0.153)+dir*0.24,0.171,7)
	if not c.trap.is_empty():
		for i in 6:
			var d := way.rotated(UP,TAU*i/6.0)
			_tusk(out,c.trap.at+d*0.4,d*0.52+UP*0.23,0.127,7)
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		var base: Vector3 = c.source.torso.global_position
		for i in 6:
			var d := way.rotated(UP,TAU*i/6.0+t*1.61)
			_tusk(out,base + d*0.37,d*0.184-UP*0.39,0.091,5)
	if not c.jet.is_empty():
		for i in 11:
			var u := fposmod(i/11.0 + t*0.76,1.0)
			var dir: Vector3 = side.rotated(c.jet.dir,u*TAU+t*2.64)
			var at: Vector3 = c.jet.from.lerp(c.jet.to,u) + dir*0.069
			_tusk(out,at,c.jet.dir*0.33+dir*0.19,0.108,5)
	for q: Dictionary in c.gleams:
		var u := clampf((t - float(q.born))/float(c.gaze.ease_s),0.0,1.0)
		for i in 12:
			var dir: Vector3 = q.axis.rotated(UP,float(q.half)*((i+0.5)/6.0-1.0))
			var at: Vector3 = q.at + dir * u * float(q.r)
			_tusk(out,at,-UP*(0.31+u*0.43),0.117,7)
	for q: Dictionary in c.chips:
		var u := (t-float(q.born))/float(c.cfg.chip_s)
		for i in 15:
			var d := way.rotated(UP,i*2.4)
			var at: Vector3 = q.at + d*0.42*u + UP*u*(0.28-1.11*u)
			out.append(VoxelShape.cube(at,0.097*(1.0-u),RIME if i%2 else VIOLET,0.49,1.0,0.93))
