extends RefCounted
## The violet fingers bring a strip of the actual garment home. The colour
## belongs to its owner. A charcoal edge advances as the trailing threads burn.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const UP := Vector3.UP
const PURPLE := Color("8337cd")
const EDGE := Color("d9b8ff")
const GOLD := Color("ffd45e")
const ORANGE := Color("ed6921")
const RED := Color("a02e13")
const ASH := Color("321c27")
const FIRE := [RED,ORANGE,GOLD]


static func _dot(out: Array, at: Vector3, size: float, c: Color, e := 0.0) -> void:
	out.append(VoxelShape.cube(at,size,c,e))


## A broken tongue of flame, hottest at the fork, no bright opaque core.
static func _fire(out: Array, at: Vector3, axis: Vector3, t: float, wide: float) -> void:
	for i in 7:
		var u := (i+fposmod(t*6.0,1.0))/7.0
		var curl := Vector3(sin(9.0*u+t*5.0),0.0,cos(6.0*u+t*4.0))*wide*u
		_dot(out,at+axis*u+curl,wide*(1.2-u*0.83),GOLD if i == 1 else (RED if i > 4 else ORANGE),1.0-0.52*u)


## -Z is the line of flight of a carried bolt. Fingers rake forward through
## a fireball split into separate burning tails.
static func ball(t: float, _speed: float) -> Array:
	var out := []
	Hand.far_cubes(out,Transform3D.IDENTITY,0.39,0.28+0.20*sin(t*11.0),0.95)
	for i in 7:
		var side := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/7.0+t*3.0)
		var at := side*0.17+Vector3.BACK*0.045
		_fire(out,at,Vector3.BACK*(0.45+0.14*sin(i*2.5))+side*0.09,t+0.3*i,0.105)
	return out


static func _rag(out: Array, r: Dictionary, t: float, life: float) -> void:
	var at: Vector3 = r.at
	var down: bool = r.landed
	var charred := clampf(float(r.t)/life,0.0,1.0) if down else 0.0
	var forward := ((r.to as Vector3)-(r.from as Vector3)).slide(UP).normalized()
	if forward.length() < 0.1:
		forward = Vector3.FORWARD
	var side := forward.cross(UP)
	if not down:
		Hand.far_cubes(out,Hand.facing(at+UP*0.12,forward),0.37,0.91,0.9)
		# Two hot stitch marks show where the rag will land, even if he moves.
		for sign_: float in [-1.0,1.0]:
			for i in 6:
				var hint: Vector3 = r.to+side*sign_*0.3+UP*0.05+forward*(0.08*i-0.2)
				_dot(out,hint,0.059,ORANGE if i%2 else PURPLE,0.83)
	for i in 9:
		var u := i/8.0
		for j in range(-3,4):
			if i > 6 and (i+absi(j))%3 == 0:
				continue
			var w := side.rotated(forward,0.0 if down else 0.9*sin(t*7.0+u*3.0))
			var lift := 0.0 if down else 0.17*sin(6.0*u+t*14.0)*u
			var p := at+forward*(0.3 if down else 0.0)-forward*u*0.64+w*j*0.062+UP*lift
			var edge := absi(j) == 3 or i == 0
			var cloth: Color = (r.dyed as Color).lerp(ASH,charred)
			_dot(out,p,0.078*(1.0-0.55*charred),ORANGE if edge else cloth,0.78 if edge else 0.06)
			if (edge or i%3 == 0) and (3*i+j)%5 == 0:
				_fire(out,p,(UP*0.42-forward*0.12)*(1.0-charred),t+j,0.082*(1.0-0.65*charred))


static func _stake(out: Array, foot: Vector3, side: Vector3, t: float, post: bool) -> void:
	var k := smoothstep(0.0,0.18,t)
	# A charred corkscrew supporting a grasping hand, with fingers at the
	# sides like hooks on an upright coat stand. The wall has open gaps.
	var tall := (1.90 if post else 1.35)*k
	for i in 15:
		var u := i/14.0
		var xy := side.rotated(UP,u*8.0+t*1.6)
		var stem := foot+UP*tall*u
		_dot(out,stem,0.155,ASH,0.1)
		for s: float in [-1.0,1.0]:
			var p := stem+xy*(0.15*s)
			_dot(out,p,0.139,RED if i%3 else ORANGE,0.5)
			if i%4 == 0:
				_fire(out,p,UP*0.52-xy*0.08,t+s+i,0.108)
	Hand.far_cubes(out,Hand.facing(foot+UP*tall,UP),0.56 if post else 0.44,0.28+0.16*sin(t*3.0))
	if post:
		for s: float in [-1.0,1.0]:
			for i in 7:
				var u := i/6.0
				var p := foot+side*s*u*0.7+UP*(0.48+u*u*0.4)*tall
				_dot(out,p,0.143,PURPLE if i%2 else ORANGE,0.68)
			Hand.far_cubes(out,Hand.facing(foot+side*0.73*s+UP*tall*0.89,UP+side*s),0.35,0.48)


static func paint(c, out: Array, beam: Dictionary) -> void:
	var t := float(c.age)
	var aim: Vector3 = c.flat_aim()
	var side := aim.cross(UP)
	for foot: Vector3 in c.stakes:
		_stake(out,foot,side,t,c.spec.form == "raise")
	if not c.trap.is_empty():
		# A pair of boot traps. Teeth point in, where the spell will bite.
		for s: float in [-1.0,1.0]:
			for j in 7:
				var p: Vector3 = c.trap.at+side*s*0.31+aim*(j-3)*0.113
				_dot(out,p+UP*0.06,0.115,ASH)
				_dot(out,p-side*s*0.06+UP*(0.12+0.035*sin(3.0*t)),0.079,ORANGE if j%2 else GOLD,0.8)
			Hand.far_cubes(out,Hand.facing(c.trap.at+side*0.47*s+UP*0.13,-side*s),0.34,0.29,0.94,s < 0.0)
	for s: Dictionary in c.sweeps:
		var n := 9 if float(s.half) > 2.0 else 4
		var u := clampf(t/0.42,0.0,1.0)
		for i in n:
			var turn := (2.0*(i+0.5)/n-1.0)*float(s.half)
			var axis := aim.rotated(UP,turn)
			var p: Vector3 = s.origin+axis*lerpf(1.45,float(s.far),u)+UP*(0.42*sin(u*PI)-0.28)
			Hand.far_cubes(out,Hand.facing(p,axis),0.49-0.29*u,u)
			_fire(out,p,-axis*0.85,t+0.4*i,0.145)
	if not beam.is_empty():
		var dir: Vector3 = beam.dir
		var start: Vector3 = beam.from+dir*1.35
		var span := start.distance_to(beam.to)
		if (beam.to as Vector3).distance_to(beam.from) > 1.35:
			var n := maxi(1,ceili(span/0.092))
			for i in n:
				var axis := side.rotated(dir,t*5.0+i*0.41)
				var mid := start.lerp(beam.to,float(i)/n)
				_dot(out,mid+axis*0.10,0.104,PURPLE,0.78)
				_dot(out,mid-axis*0.10,0.104,ORANGE if i%4 else GOLD,0.88)
			Hand.far_cubes(out,Hand.facing(beam.to-dir*0.24,dir),0.44,0.76)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for s: float in [-1.0,1.0]:
			var palm: Vector3 = c.source.torso.global_position+side*0.44*s+UP*0.12
			Hand.far_cubes(out,Hand.facing(palm,aim),0.28,0.58,0.78,s < 0.0)
			_fire(out,palm,UP*0.36,t+s,0.091)
	for catch_: Dictionary in c.catches:
		var p: Vector3 = catch_.at
		var toward: Vector3 = (c.source.torso.global_position-p).slide(UP).normalized() if is_instance_valid(c.source) else -aim
		var wet := bool(catch_.patch.wet)
		var curl := smoothstep(0.0,0.27,float(catch_.t))
		Hand.cubes(out,Hand.round_limb(p,UP,toward,0.07,0.56),0.56,curl)
		for i in 7:
			var q := p+toward*(0.075*i)+UP*(i*0.017)
			_dot(out,q,0.094,catch_.patch.dyed if i%2 else EDGE,0.34)
			if i%2 == 0 and not wet:
				_fire(out,q,UP*0.45+toward*0.19,t+i,0.105)
	for rag: Dictionary in c.rags:
		_rag(out,rag,t,float(c.cfg.rag_s))
