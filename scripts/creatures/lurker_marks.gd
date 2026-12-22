extends RefCounted
## One batched instance, no collision and no light nodes. The same frame
## reads the creature clock for the rush, warning, restraint and cut.
const U := Vector3.UP
const BARK := Color("482819")
const SOIL := Color("996744")
const SAP := Color("bdff65")
const LEAF := Color("499151")
const EMBER := Color("fd7128")
const PETAL := Color("ffe8a8")


static func _cell(out: Array, p: Vector3, size: float, color: Color, bright := 0.0) -> void:
	out.append(VoxelShape.cube(p,size,color,bright))


static func _ridge(out: Array, start: Vector3, end: Vector3, fraction: float) -> void:
	var axis := start.direction_to(end)
	var side := axis.cross(U)
	for i in 15:
		var k := i/14.0
		var p := start.lerp(end,k)
		p += side*sin(k*11.0)*0.087
		var crest := maxf(0.0,1.0-absf(fraction-k)*4.5)
		_cell(out,p+U*0.035,0.115,SAP,0.47+0.82*crest)
		for sign_x: float in [-1.0,1.0]:
			var h := 0.05+0.13*crest
			var rock := p+side*sign_x*(0.121+0.033*sin(7.21*i+sign_x))
			_cell(out,rock+U*h,0.182,BARK)
			_cell(out,rock+U*(h+0.079),0.114,SOIL)
			if i%4==1:
				var bud := rock+side*sign_x*0.07+U*(h+0.13)
				_cell(out,bud,0.099,LEAF)
				_cell(out,bud+side*sign_x*0.05+U*0.066,0.072,SAP,0.5)


static func _hook(out: Array, p: Vector3, k: float) -> void:
	# Four crooked claws open alongside the actual trapped foot.
	for i in 4:
		var way := Vector3.RIGHT.rotated(U,i*PI*0.5+PI/4.0)
		for j in 6:
			var f := j/5.0
			var pt := p+way*(0.41-0.11*f*f)+U*(0.035+f*(0.12+k*0.20))
			_cell(out,pt,0.122-0.043*f,SOIL if j<5 else PETAL,0.0 if j<5 else 0.9)
			if j in [1,3]:
				_cell(out,pt-way*0.06,0.069,SAP,0.8)


static func _vines(out: Array, p: Vector3, fraction: float) -> void:
	for i in 33:
		var k := i/32.0
		if k<fraction:
			continue
		var way := Vector3.RIGHT.rotated(U,6*PI*k)
		var v := p+way*0.153+U*(0.076+0.58*k)
		_cell(out,v,0.109,LEAF,0.29)
		if i%3==2:
			_cell(out,v+way*0.079+U*0.064,0.085,SAP,0.77)


static func _wound(out: Array, point: Vector3, right: Vector3, clock: float) -> void:
	# Open brackets leave the living wood and the actual hit point visible.
	for side: float in [-1.0,1.0]:
		for j in 7:
			var p := point+right*side*(0.243+0.037*absf(j-3))+U*((j-3)*0.045)
			_cell(out,p,0.083,EMBER,0.78)
			_cell(out,p-right*side*0.024,0.059,PETAL,1.16)
		for i in 5:
			var t := fmod(clock*1.37+i*0.19,1.0)
			var p := point+right*side*(0.25+0.104*sin(i+3.76*t))+U*(0.13+0.39*t)
			_cell(out,p,0.078-0.042*t,EMBER.lerp(PETAL,t),0.86)


static func frame(a: Creature, brain, focus: Vector3, moving: bool, hot: bool, resist: float, still: bool) -> Array:
	var out := []
	var pos := a.pos().slide(U)
	if moving:
		var trail := a.torso.linear_velocity.slide(U).normalized()
		if trail.is_zero_approx():
			trail = Vector3.LEFT
		_ridge(out,pos-trail*1.61,pos,0.91)
	elif hot:
		var right: Vector3 = a.director.yard.magister.flat_right()
		_wound(out,focus,right,0.0 if still else a.age)
	elif brain.snared() and is_instance_valid(a.memory.get("ankle")):
		_vines(out,a.memory.ankle.global_position.slide(U),resist/0.5)
	elif a.moves.cur.get("id","")=="ankle_snare" and a.moves.cur.get("phase","")=="tell":
		var foot: Vector3 = brain.snare_at.slide(U)
		var t := 1.0-clampf(a.telegraph/maxf(a.moves.telegraph_of("ankle_snare"),0.1),0.0,1.0)
		_ridge(out,pos,foot,t)
		_hook(out,foot,t)
	return out
