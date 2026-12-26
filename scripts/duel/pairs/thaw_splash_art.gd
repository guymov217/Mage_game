extends RefCounted
## Cracked copper around a blue core. The cracks burst into hollow crowns
## of falling drops, leaving the target visible through the middle.
const HOT := Color("ff882a")
const COPPER := Color("d4430e")
const ICE := Color("6bdffa")
const FOAM := Color("e2fbff")
const LAKE := Color("2179c0")
const UP := Vector3.UP


static func ball(t: float, _speed: float, r: float) -> Array:
	var out := []
	for i in 9:
		var a := TAU*i/9.0+t*4.0
		var radial := Vector3(cos(a),sin(a),0.0)
		for j in range(-4,5):
			var u := float(j)/4.0
			var way := radial.rotated(Vector3.BACK,0.5*u)
			var p := r*(way*sqrt(1.0-u*u)+Vector3.FORWARD*u)
			var blue := (i+j+9) % 4 == 0
			out.append(VoxelShape.cube(p,r*(0.43 if blue else 0.58),ICE if blue else (HOT if j % 3 else COPPER),1.56))
		var tail := fposmod(t*4.7+i*0.27,1.0)
		out.append(VoxelShape.cube((radial*(1.0-tail)+Vector3.BACK*(1.0+tail*2.5))*r,r*0.55*(1.0-tail),HOT,1.5))
	out.append(VoxelShape.cube(Vector3.ZERO,r*1.44,FOAM,1.8))
	return out


static func _spring(out: Array, a: Vector3, height: float, t: float, scale: float) -> void:
	for i in 8:
		var d := Vector3.RIGHT.rotated(UP,TAU*i/8.0+0.24*t)
		for j in 10:
			var u := fposmod(t*1.4+j*0.1+i*0.031,1.0)
			var dy := height*u*(3.25-2.6*u)
			var p := a+d*(0.095+0.83*u*u)*scale+UP*(0.06+dy)
			out.append(VoxelShape.cube(p,scale*(0.13-0.065*u),HOT if u < 0.15 else (ICE if j % 3 else FOAM),0.58))
		for j in 4:
			var p := a+UP*0.06+d*(0.16+j*0.12)*scale
			out.append(VoxelShape.cube(p,0.13*scale,COPPER if j % 2 else HOT,0.75))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var cfg: Dictionary = c.cfg
	var forward: Vector3 = c.flat_aim()
	var side := forward.cross(UP).normalized()
	for s: Dictionary in c.sprays:
		var u := clampf(float(s.t)/float(cfg.spray_s),0.0,1.0)
		for i in 24:
			var d := forward.rotated(UP,TAU*i/24.0)
			for j in 4:
				var k := maxf(0.0,u-j*0.054)
				var h := k*(2.8-3.65*k)*(1.0+0.32*sin(i*7.5))
				var p: Vector3 = s.at+d*float(s.r)*sqrt(k)+UP*h
				var tint := HOT if k < 0.11 else (FOAM if j == 0 else ICE if j < 3 else LAKE)
				out.append(VoxelShape.cube(p,(0.12-0.016*j)*(1.0-u*u),tint,0.42,1.0,1.0))
	for i in c.posts.size():
		var foot: Vector3 = c.posts[i]
		# Alternating pairs of arcing vents leave open space between jets.
		# The orange pressure at the outlet fades to white spray at the crest.
		var lift := float(cfg.wall_h_m)*(0.84+0.14*cos(i*PI+t*3.7))
		for j: int in [-1,1]:
			var start := foot+side*(j*0.061)+UP*0.078
			out.append(VoxelShape.cube(start,0.181,COPPER,1.1))
			for k in 19:
				var u := fposmod(t*1.35+k/19.0+i*0.26,1.0)
				var p := start+UP*(4.0*lift*u*(1.0-u))+side*j*u*u*0.71
				p += forward*(0.21*float(j)*sin(PI*u))
				var tint := HOT if u < 0.19 else (FOAM if u > 0.43 else ICE)
				out.append(VoxelShape.cube(p,0.131-0.06*u,tint,0.99-0.68*u,1.0,1.0))
			for k in 4:
				var v := fposmod(t*2.25+k*0.25+i*0.32,1.0)
				var drop := start+side*j*(0.24+v*0.24)+UP*(lift+v*(1.0-v)*1.2)
				out.append(VoxelShape.cube(drop,0.079,FOAM,0.64))
	if c.geyser.is_finite():
		var u := clampf(t/float(cfg.tell_s),0.0,1.0)
		_spring(out,c.geyser,u*(1.37+0.3*cos((t-float(cfg.tell_s))*TAU/float(cfg.pulse_s))),t,1.15)
	if not c.trap.is_empty():
		_spring(out,c.trap.at,0.15*clampf(t/float(cfg.arm_s),0.0,1.0),t,0.8)
		for i in 6:
			var d := forward.rotated(UP,TAU*i/6.0)
			for j in 10:
				var k := j/9.0
				var p: Vector3 = c.trap.at+UP*0.044+d.rotated(UP,k*0.79)*c.trap.r*(0.27+0.62*k)
				out.append(VoxelShape.cube(p,0.11,ICE if j % 3 else HOT,0.88))
	if not c.jet.is_empty():
		var start: Vector3 = c.jet.from
		var end: Vector3 = c.jet.to
		var n := clampi(ceili(start.distance_to(end)/0.085),1,220)
		for i in n:
			var u := (i+fposmod(t*29.0,1.0))/n
			var p := start.lerp(end,u)
			var off := side.rotated(c.jet.dir,0.47*i-t*12.0)*0.082
			out.append(VoxelShape.cube(p+off,0.1,HOT if i % 7 else FOAM,1.36))
			out.append(VoxelShape.cube(p-off,0.097,ICE,0.48))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 48:
			var u := fposmod(i/48.0+t*0.77,1.0)
			var d := forward.rotated(UP,TAU*u*2.8+t*3.4)
			var p: Vector3 = c.source.torso.global_position+d*(0.35+0.14*u)+UP*(0.46-1.3*u)
			out.append(VoxelShape.cube(p,0.082,ICE if u > 0.36 else HOT,0.9))
