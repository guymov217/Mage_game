extends RefCounted
## Three glass faces and a red-hot point just before contact. Gravity
## paints from the wound down to the feet, never up the silhouette.
const BLUE := Color("348bca")
const GLASS := Color("8ae9fc")
const WHITE := Color("eaffff")
const TIP := Color("ff6824")
const DEEP := Color("124969")
const UP := Vector3.UP


static func needle(t: float, _speed: float, k: float, look: Dictionary) -> Array:
	var out := []
	var scale := 0.62+0.38*sqrt(k)
	if look.bare:
		for i in 19:
			var u := float(i)/19.0
			var p := Vector3.RIGHT.rotated(Vector3.FORWARD,TAU*u*2.0+t*7.0)*0.097*(1.0-u)
			out.append(VoxelShape.cube(p+Vector3.BACK*u*0.52,scale*(0.105-0.056*u),GLASS if i % 3 else WHITE,0.52))
		return out
	for i in 3:
		var side := Vector3.RIGHT.rotated(Vector3.FORWARD,t*4.6+TAU*i/3.0)
		for j in 10:
			var u := j/9.0
			var d := scale*(0.021+0.14*u)
			var p := Vector3.BACK*(0.52*u-0.32)*scale+side*d
			var color := TIP if look.hot and j < 5 else (GLASS if i % 2 else BLUE)
			out.append(VoxelShape.cube(p,scale*0.074,color,1.94 if look.hot and j < 5 else 0.68))
			out.append(VoxelShape.cube(p-side*d*0.64,scale*0.089,WHITE if j % 3 else color,0.94))
		for j in 4:
			out.append(VoxelShape.cube(side*(0.17-j*0.037)*scale+Vector3.BACK*(0.21+0.055*j)*scale,scale*0.055,GLASS,0.29))
	return out


static func _trail(out: Array, s: Dictionary, cfg: Dictionary) -> void:
	if not is_instance_valid(s.f) or not is_instance_valid(s.p) or s.p.severed:
		return
	var start: Vector3 = s.on.at() if s.on.holds() else s.p.to_global(s.local)
	var n: Vector3 = s.on.out() if s.on.holds() else Vector3.FORWARD
	var side := n.cross(UP)
	side = side.normalized() if side.length_squared() > 0.01 else Vector3.RIGHT
	var t := float(s.t)
	var life := clampf((float(s.end)-t)/float(cfg.fade_s),0.0,1.0)
	var fall := 0.5*float(cfg.gravity)*t*t
	var hot := maxf(0.0,1.0-t/0.31) if s.hot else 0.0
	for i in 9:
		var d := side.rotated(n,TAU*i/9.0)
		out.append(VoxelShape.cube(start+n*0.05+d*0.078,0.062*life,WHITE.lerp(TIP,hot),hot*2.4))
	var foot: Vector3 = s.f.torso.global_position
	var low := start.y-0.11
	for row: Dictionary in s.down:
		var q: VoxelPart = row.p
		if is_instance_valid(q) and not q.severed:
			low = minf(low,q.global_position.y-q.half_ext.y)
	var depth := maxf(0.0,minf(fall,start.y-low))
	var count := clampi(ceili(depth/0.038),1,60)
	for j in range(count+1):
		var u := float(j)/count
		var p := start+UP*(-depth*u)+n.slide(UP)*0.047
		var k := clampf(depth*u/maxf(0.15,start.y-low),0.0,1.0)
		var below := foot+n.slide(UP)*(0.24+0.04*sin(k*PI))
		p.x = lerpf(p.x,below.x,k)
		p.z = lerpf(p.z,below.z,k)
		for stripe in range(-1,2):
			var a := p+side*(0.045*stripe+0.016*sin(k*12.0+stripe*2.8))
			var glint := fposmod(k-t*1.52+stripe*0.32,0.41) < 0.052
			var tint := WHITE if glint else (DEEP if stripe else BLUE)
			out.append(VoxelShape.cube(a,0.058*life,tint,0.35 if glint else 0.04,1.0,1.0))
	for row: Dictionary in s.down:
		var q: VoxelPart = row.p
		if not row.has("passed") or not is_instance_valid(q) or q.severed:
			continue
		var radius := minf(0.18,maxf(q.half_ext.x,q.half_ext.z))
		for i in 6:
			var u := fposmod(i/6.0+t*2.1,1.0)
			var spot := q.global_position+n.slide(UP)*(radius+0.025)+UP*(0.7-u*1.55)*q.half_ext.y
			if spot.y <= start.y:
				out.append(VoxelShape.cube(spot,0.063*life,GLASS if i % 3 == 0 else DEEP,0.15,1.0,1.0))


static func _ice(out: Array, c: Node, s: Dictionary, t: float) -> void:
	var h := float(s.height)
	var a: Vector3 = s.at
	var forward: Vector3 = c.flat_aim()
	var side := forward.cross(UP)
	var slices := 12 if s.pillar else 4
	var w := float(s.width)
	var edge := w*0.27
	var n := maxi(1,ceili(h/edge))
	for i in slices:
		var d := forward.rotated(UP,TAU*i/slices) if s.pillar else forward
		var rim := d*w*0.49 if s.pillar else side*w*((i+0.5)/slices-0.5)
		for j in n:
			var u := (j+0.5)/n
			var p := a+UP*u*h+rim
			var tint := GLASS if (i+2*j) % 5 else BLUE
			if j == n-1:
				tint = TIP if s.hot and i % 3 else WHITE
			out.append(VoxelShape.cube(p,edge*1.14,tint,0.63 if j == n-1 else 0.17,1.0,1.0))
		for j in 4:
			var u := fposmod(t*1.84+j*0.24+i*0.15,1.0)
			var p := a+UP*h*(1.0-u*u)+rim+d*edge*(0.71+u*0.6)
			out.append(VoxelShape.cube(p,0.063,WHITE if j % 2 else BLUE,0.53))
	if not s.pillar:
		# A hot seam travels down each face and turns to blue drops.
		# Keep the foot of the cascade visible from either side.
		for sign_ in [-1.0,1.0]:
			for j in 11:
				var u := fposmod(t*0.94+j/11.0,1.0)
				var v := u*u
				var flow := a+UP*h*(1.0-v)+forward*float(sign_)*(edge*0.67+v*0.16)
				var glint := WHITE.lerp(TIP if s.hot else GLASS,1.0-v)
				out.append(VoxelShape.cube(flow,0.103-u*0.037,glint,1.45-v*0.9))
	if s.pillar:
		for i in 12:
			var u := fposmod(t+i/12.0,1.0)
			var d := side.rotated(UP,TAU*i/12.0)
			var p := a+d*(w*0.55+u*float(c.cfg.pillar_r)*0.7)+UP*h*(1.0-u*u)
			out.append(VoxelShape.cube(p,0.088,GLASS,0.51))


static func paint(c: Node,out: Array) -> void:
	var t: float = c.age
	var flat: Vector3 = c.flat_aim()
	var side := flat.cross(UP)
	for s: Dictionary in c.flows:
		_trail(out,s,c.cfg)
	for s: Dictionary in c.panes:
		_ice(out,c,s,t)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var count := clampi(ceili(a.distance_to(b)/0.08),1,210)
		for i in count:
			var u := (i+fposmod(t*38.0,1.0))/count
			var p := a.lerp(b,u)
			var off := side*sin(i*2.03-t*11.0)*0.038+UP*cos(i*1.61+t*8.0)*0.042
			out.append(VoxelShape.cube(p+off,0.095,GLASS if i % 4 else WHITE,0.58))
			if i % 2 == 0:
				out.append(VoxelShape.cube(p-off,0.074,BLUE,0.39))
	if c.rain.is_finite():
		for i in 44:
			var u := clampf(t/float(c.cfg.rain_s),0.0,1.0)
			var d := flat.rotated(UP,TAU*i/44.0)
			for j in 4:
				var k := maxf(0.0,u-j*0.026)
				var p: Vector3 = c.rain+d*k*c.spec.radius_m+UP*k*(1.0-2.25*k)
				out.append(VoxelShape.cube(p,0.083,WHITE if j == 0 else GLASS,0.57))
	if not c.trap.is_empty():
		for i in 3:
			var d := flat.rotated(UP,TAU*i/3.0)
			var start: Vector3 = c.trap.at+d*c.trap.r*0.79+UP*0.05
			var end: Vector3 = c.trap.at+d.rotated(UP,TAU/3.0)*c.trap.r*0.79+UP*0.05
			for j in 22:
				out.append(VoxelShape.cube(start.lerp(end,j/22.0),0.103,GLASS if j % 4 else WHITE,0.8))
			for j in 7:
				var k := j/6.0
				var p := start-d*k*0.36+UP*k*minf(1.0,t/float(c.cfg.arm_s))*0.24
				out.append(VoxelShape.cube(p,0.135-0.072*k,TIP if j == 6 else BLUE,0.87))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 21:
			var d := flat.rotated(UP,TAU*i/21.0)
			for j in 4:
				var u := fposmod(t*1.48+i*0.13+j*0.23,1.0)
				var p: Vector3 = c.source.torso.global_position+d*(0.31+u*0.1)+UP*(0.25-0.83*u)
				out.append(VoxelShape.cube(p,0.079,GLASS if j % 2 else WHITE,0.48))
