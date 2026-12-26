extends RefCounted
## Water in reverse. A double rope of water around the shins, a pair of
## closing hands under the heels and the white wash racing back up the lane.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const UP := Vector3.UP
const BLUE := Color("1c79ae")
const INK := Color("102e5f")
const VIOLET := Color("904cee")
const CREST := Color("43c1de")
const FOAM := Color("b5edff")
const SPRAY := [BLUE,CREST,FOAM]


static func _dot(out: Array, p: Vector3, size: float, tint: Color, e := 0.1) -> void:
	out.append(VoxelShape.cube(p,size,tint,e,1.0,0.82))


static func _rope(out: Array, a: Vector3, b: Vector3, r: float, t: float) -> void:
	var way := a.direction_to(b)
	if way.length() < 0.2:
		return
	var axis := way.cross(UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	var length := a.distance_to(b)
	var n := maxi(5,ceili(length/0.068))
	for i in n:
		var k := i/float(n)
		var w := axis.rotated(way,t*7.0+k*length*8.5)
		var q := a.lerp(b,k)
		_dot(out,q,0.092,INK)
		_dot(out,q+w*r,0.075,FOAM if i%9 == 0 else CREST,0.34)
		_dot(out,q-w*r,0.071,VIOLET if i%6 == 0 else BLUE,0.34)


static func ball(t: float, speed: float) -> Array:
	var out := []
	_rope(out,Vector3.FORWARD*0.32,Vector3.BACK*minf(1.7,0.52+speed*0.044),0.114,t)
	for side: float in [-1.0,1.0]:
		var at := Vector3.RIGHT.rotated(Vector3.FORWARD,t*4.0)*side*0.18
		Hand.far_cubes(out,Hand.facing(at,Vector3.FORWARD),0.22,0.5,0.78,side < 0.0)
		for i in 6:
			var k := (i+1)/6.0
			_dot(out,at*(1.0-k*0.8)+Vector3.FORWARD*k*0.42,0.12,BLUE if i < 4 else CREST)
	return out


static func _floor(c, out: Array, t: float) -> void:
	var flow: Vector3 = c.flat_aim()
	for k: Vector2i in c.lane.cells:
		var cell: Dictionary = c.lane.cells[k]
		var p: Vector3 = c.lane.place(k)
		var age := float(cell.t)
		var seed := int(cell.n)
		var wave := sin(p.dot(flow)*7.1+t*8.2+sin(p.x*3.0+p.z*2.4))
		var edge: bool = not c.lane.cells.has(k+Vector2i.RIGHT) or not c.lane.cells.has(k+Vector2i.DOWN)
		var size := 0.206*clampf((float(cell.life)-age)*3.0,0.1,1.0)
		var tint := INK.lerp(BLUE,0.45+0.4*wave)
		_dot(out,p+UP*(-0.079+0.012*wave),size,tint.lerp(CREST,0.36) if edge else tint)
		if (wave > 0.86 and seed%2 == 0) or (edge and seed%3 == 1):
			_dot(out,p+UP*0.04,0.065+0.013*wave,FOAM if edge else CREST,0.36)


static func _column(out: Array, foot: Vector3, t: float) -> void:
	for i in 24:
		var k := float(i)/23.0
		var w := Vector3.RIGHT.rotated(UP,k*8.1-t*3.0)*(0.22+0.3*k*k)
		var at := foot+UP*(1.96*k+0.24*sin(k*PI))
		_dot(out,at,0.24,INK)
		for s: float in [-1.0,1.0]:
			_dot(out,at+w*s,0.154,BLUE if i%6 else FOAM,0.33)
			if i%4 == 2:
				var fall := fposmod(t*1.1+k,1.0)
				_dot(out,foot+w*s*(1.0+fall)+UP*(2.08-2.0*fall*fall),0.088,CREST)
	Hand.far_cubes(out,Hand.facing(foot+UP*1.74,UP),0.49,0.4+0.25*sin(t*4.0),0.76)


static func _ankles(out: Array, s: Dictionary, t: float) -> void:
	var f: Fighter = s.f
	if not is_instance_valid(f) or not is_instance_valid(f.torso):
		return
	var heels := RuneTrap.feet_of(f)
	if heels.is_empty():
		heels = [f.torso.global_position-UP*f.torso.half_ext.y]
	var dir: Vector3 = s.dir
	var joint := Vector3.ZERO
	for heel: Vector3 in heels:
		joint += heel
		for i in 19:
			var k := i/18.0
			var side := dir.rotated(UP,k*TAU*1.8+t*6.0)
			_dot(out,heel+UP*(0.052+k*0.23)+side*0.132,0.083,CREST if i%4 else FOAM,0.36)
		Hand.far_cubes(out,Hand.round_limb(heel+UP*0.14,UP,dir,0.08,0.30),0.30,0.77,0.76)
	joint /= heels.size()
	var end := joint+((s.to as Vector3)-joint).limit_length(1.75)
	_rope(out,joint+UP*0.13,end+UP*0.09,0.056,t)
	for i in 13:
		var u := fposmod(i*0.153+t*2.8,1.0)
		var sign_ := 1 if i%2 else -1
		_dot(out,joint-dir*(0.24+u*0.65)+dir.cross(UP)*sign_*(0.10+u*0.29)+UP*0.25*sin(u*PI),0.063,FOAM,0.34)


static func paint(c, out: Array, beam: Dictionary) -> void:
	var t := float(c.age)
	var way: Vector3 = c.flat_aim()
	var side := way.cross(UP)
	_floor(c,out,t)
	for j: Dictionary in c.jets:
		var k := clampf(float(j.t)/0.42,0.0,1.0)
		var p := (j.from as Vector3).lerp(j.to,k)
		if c.wet_at(p):
			for i in 5:
				_dot(out,p+side*(i-2)*0.088+UP*(0.10+0.11*sin(i*0.78)),0.11,CREST if i%2 else FOAM)
	for s: Dictionary in c.slides:
		_ankles(out,s,t)
	if not beam.is_empty() and (beam.from as Vector3).distance_to(beam.to) > 1.36:
		_rope(out,beam.from+beam.dir*1.32,beam.to,0.112,t)
	if c.post.is_finite() and c.wet_at(c.post):
		_column(out,c.post,t)
	for foot: Vector3 in c.gates:
		if c.wet_at(foot):
			var h := 0.58+0.16*cos(foot.dot(side)*3.0+t*4.0)
			for i in 10:
				var u := i/9.0
				var p := foot+UP*h*sin(2.3*u)-way*0.32*u*u
				_dot(out,p,0.117,BLUE if i < 7 else CREST)
			Hand.far_cubes(out,Hand.facing(foot+UP*h-way*0.08,-way),0.24,0.38,0.72)
	if not c.trap.is_empty():
		for s: float in [-1.0,1.0]:
			var p: Vector3 = c.trap.at+side*0.37*s+UP*0.10
			Hand.far_cubes(out,Hand.facing(p,-side*s),0.32,0.30,0.78,s < 0.0)
			_rope(out,p-way*0.38,p+way*0.38,0.064,t)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for heel: Vector3 in RuneTrap.feet_of(c.source):
			_rope(out,heel+UP*0.12,heel-way*0.6+UP*0.05,0.065,t)
