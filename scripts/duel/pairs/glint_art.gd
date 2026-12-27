extends RefCounted
## A twin crescent of sun-metal and sky blue. The thin planes are clipped
## at actual surfaces, leaving visible shadows behind pillars.
const Edge := preload("res://scripts/duel/pairs/searing_art.gd")
const WHITE := Color("fffbe0")
const BLUE := Color("5fbfe8")
const ROSE := Color("f68e85")
const GOLD := Color("ffcd50")
const UP := Vector3.UP


static func wing(out: Array,at: Vector3,d: Vector3,turn: float,r: float,t: float) -> void:
	var e := Edge.edge(d,turn)
	for i in range(-8,9):
		var u := i / 8.0
		var arch := 1.0 - u*u
		var spot := at + r * (u*e + d*(arch * 0.57-0.29))
		var pulse := pow(clampf(cos(t*10.0 + u*4.0),0.0,1.0),4.0)
		out.append(VoxelShape.cube(spot,r * 0.187,WHITE,1.03 + pulse*0.37))
		out.append(VoxelShape.cube(spot - d * (0.092+0.33*arch)*r, r * 0.137,BLUE.lerp(ROSE,u*0.5+0.5),0.9))
		if i % 4 == 0:
			for j in [-1,1]:
				out.append(VoxelShape.cube(spot + e.cross(d)*j*r*0.11,r*0.109,GOLD,1.19))


static func flight(t: float,_speed: float,turn: float,half_m: float) -> Array:
	var out := []
	wing(out,Vector3.ZERO,Vector3.FORWARD,turn,half_m*1.94,t)
	var side := Edge.edge(Vector3.FORWARD,turn)
	for i in 18:
		var u := fposmod(t*4.2 + i / 18.0,1.0)
		var at := side * half_m * (1.4-u) * (-1.0 if i % 2 else 1.0) + Vector3.BACK * (0.16 + u*0.83)
		out.append(VoxelShape.cube(at,0.064*(1.0-u),BLUE if i % 2 else GOLD,1.36-u))
	return out


static func paint(c: Node,out: Array) -> void:
	var t: float = c.age
	var flat: Vector3 = c.flat_aim()
	for s: Dictionary in c.disks:
		var u := clampf((t - float(s.born)) / float(c.cfg.disk_s),0.0,1.0)
		var wave := 1.0 - (1.0-u)*(1.0-u)
		for i in s.rays.size():
			var end: Vector3 = s.rays[i]
			var n := mini(15,ceili(end.distance_to(s.at)/0.153))
			for j in n:
				var v := (j + 0.5) / float(n)
				if v < wave-0.51 or v > wave+0.082:
					continue
				var p := end.lerp(s.at,1.0-v)
				var hot := clampf(1.0 - absf(wave-v)*2.38,0.0,1.0)
				out.append(VoxelShape.cube(p,0.119-0.066*u,(BLUE if i%3==0 else ROSE).lerp(WHITE,hot),1.5*hot))
				if j%5 == 1:
					out.append(VoxelShape.cube(p+s.n*0.069,0.056,GOLD,1.1))
	if not c.saw.is_empty():
		var a: Vector3 = c.saw.from
		var b: Vector3 = c.saw.to
		var n := clampi(ceili(a.distance_to(b)/0.068),1,224)
		for i in n:
			var point := a.lerp(b,(i+fposmod(t*28.0,1.0))/n)
			out.append(VoxelShape.cube(point,0.079,GOLD if i%5 else BLUE,1.17))
			if i % 13 == 5:
				wing(out,point,c.saw.dir,sin(t*14.0)*0.6,0.205,t+i)
	for i in c.posts.size():
		for j in 3:
			var v := fposmod(t*0.54+i*0.17+j/3.0,1.0)
			var at: Vector3 = c.posts[i] + UP*(0.09+v*1.73)
			wing(out,at,-UP,Vector3.FORWARD.signed_angle_to(flat,UP)-PI/6.0,0.39,t+i)
	if not c.trap.is_empty():
		var base: Vector3 = c.trap.at + UP*0.069
		for i in 8:
			var d := flat.rotated(UP,TAU*i/8.0)
			wing(out,base+d*float(c.trap.r)*0.67,d,-PI/6.0,0.292,t+i)
			for j in 8:
				var v := fposmod(t*1.2+j/8.0,1.0)
				var at := base+d.rotated(UP,0.54*v)*float(c.trap.r)*0.68*v
				out.append(VoxelShape.cube(at,0.086-v*0.036,BLUE.lerp(GOLD,v),1.0))
	if c.hunt.is_finite():
		for i in 3:
			var at: Vector3 = c.hunt + UP*float(c.cfg.rise_m)*minf(1.0,t/float(c.cfg.hunt_s))
			var d := flat.rotated(UP,t*3.8+i*TAU/3.0)
			wing(out,at + d*0.244,d,t*2.3,0.303,t)
	if c.fan.is_finite():
		for i in 13:
			var v := flat.rotated(UP,i*TAU/13.0)
			wing(out,c.fan+v*t/float(c.cfg.ring_s)*float(c.spec.radius_m),v,-PI/6.0,0.343,t)
	for lodged: Dictionary in c.stuck:
		if is_instance_valid(lodged.b):
			wing(out,lodged.b.to_global(lodged.a),lodged.b.global_basis * lodged.d,0.0,0.23,t)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for side: String in ["L","R"]:
			var p: VoxelPart = c.source.arm[side].fore
			if is_instance_valid(p) and not p.severed:
				wing(out,p.global_position,p.global_basis.y,t*4.0,0.219,t)
