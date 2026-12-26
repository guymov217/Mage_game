extends RefCounted
## One batch for the gilded slate, flying chalk, mistakes and dust.
## The glyphs use exactly the recognizer's path and reading direction.
const Acts := preload("res://scripts/creatures/exam_acts.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const SLATE := Color("1d302b")
const GRAY := Color("536459")
const GOWN := Color("3e4a44")
const CHALK := Color("f4d6d0")
const MINT := Color("81edcd")
const SOFT := Color("b0aca0")
const ROSE := Color("ff698a")
const OAK := Color("4a3127")
const COPPER := Color("a1754e")
const BRASS := Color("e8b777")
const COLD := Color("a3e3ec")
static var _glyphs := {}
const PAINT := """
shader_type spatial;
render_mode specular_disabled;
varying vec4 dye;
void vertex(){ dye=INSTANCE_CUSTOM; }
void fragment(){
	vec2 border=min(UV,1.-UV);
	float edge=smoothstep(.01,.068,min(border.x,border.y));
	ALBEDO = dye.rgb*(.71+.29*edge);
	ROUGHNESS = .42;
	EMISSION = dye.rgb*dye.a;
}
"""



static func enter(a: Creature) -> void:
	if a.director.yard.headless:
		return
	var node := MultiMeshInstance3D.new()
	node.name = "MovingChalk"
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = PAINT
	var shape := BoxMesh.new()
	shape.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = shape
	mm.instance_count = 1300
	mm.visible_instance_count = 0
	node.multimesh = mm
	a.director.add_child(node)
	node.global_transform = Transform3D.IDENTITY
	a.memory.writing = node
	draw(a)


static func draw(a: Creature) -> void:
	var m := a.memory
	m.next_draw = a.age+1.0/40.0
	var out := cells(a)
	var mm: MultiMesh = m.writing.multimesh
	var count := mini(out.size(),mm.instance_count)
	for i in count:
		mm.set_instance_transform(i,out[i][0])
		mm.set_instance_custom_data(i,out[i][1])
	mm.visible_instance_count = count
	for id in ["mantle","sleeve_left","sleeve_right","slate"]:
		var mesh := a.visual.get_node_or_null(id) as MeshInstance3D
		if mesh==null:
			continue
		var color := (SLATE if id=="slate" else GOWN).srgb_to_linear()
		mesh.set_instance_shader_parameter("potion",Vector4(color.r,color.g,color.b,0.91))


static func _box(out: Array, at: Vector3, size: Vector3, c: Color, energy := 0.24, basis := Basis.IDENTITY) -> void:
	var tint := c.srgb_to_linear()
	tint.a = energy
	out.append([Transform3D(basis.scaled_local(size),at),tint])


static func _bar(out: Array, p: Vector3, q: Vector3, w: float, c: Color, energy := 1.14) -> void:
	var axis := p.direction_to(q)
	if axis.is_zero_approx():
		return
	var side := axis.cross(Vector3.FORWARD if absf(axis.z)<0.95 else U).normalized()
	_box(out,(p+q)*0.5,Vector3(w,p.distance_to(q)+0.24*w,w),c,energy,Basis(side,axis,side.cross(axis)))


static func _rad(t: float) -> Vector3:
	return X*cos(t)+Z*sin(t)



static func board_basis(a: Creature) -> Transform3D:
	if not a.memory.has("slate_frame"):
		return a.flesh_frame(Vector3(1.38,0.28,-0.04))
	var frame: Transform3D = a.memory.slate_frame
	return frame.translated_local(Vector3(1.38,0.28,-0.04))


## The book stack and candle are the actual "desk" voxels. The narrow
## lectern, T and spring-loaded bookend use the existing chalk batch.
static func _desk(a: Creature, out: Array) -> void:
	var m := a.memory
	if not m.has("desk_shift") or not a.active_part("desk"):
		return
	var tr: Transform3D = m.get("slate_frame",a.torso.global_transform)
	tr = tr.translated_local(m.desk_shift+Vector3(1.24,-0.60,-0.08))
	var b := tr.basis
	var foot := tr.origin.slide(U)+U*0.08-b.z*0.16
	var shelf := tr*Vector3(0.0,-0.30,-0.16)
	_box(out,shelf,Vector3(0.94,0.10,0.60),OAK,0.53,b)
	_box(out,shelf+b.z*0.31,Vector3(0.96,0.068,0.044),BRASS,0.92,b)
	_box(out,foot,Vector3(0.77,0.16,0.56),COPPER,0.52,b)
	_bar(out,foot,shelf,0.28,OAK,0.52)
	if m.move=="lesson" and m.desk_cast==null and m.stage<2 and not m.memory_mode and a.age>=m.pause_until:
		_box(out,tr*Vector3(0.0,0.0,0.042),Vector3(0.36,0.37,0.028),SLATE,0.28,b)
		_bar(out,tr*Vector3(-0.14,0.12,0.072),tr*Vector3(0.14,0.12,0.072),0.051,BRASS,1.76)
		_bar(out,tr*Vector3(0,0.12,0.072),tr*Vector3(0,-0.12,0.072),0.051,BRASS,1.76)
	var elapsed: float = a.age-m.desk_at
	if elapsed<0.0 or elapsed>=1.3:
		return
	# A concertina of pages unfolds from the desk towards the lecturer.
	var length := (1.0-smoothstep(0.36,1.25,elapsed))*3.13
	var hinge := tr*Vector3(-0.27,0.03,0.12)
	for i in 10:
		var tip := tr*Vector3(-0.27-length*(i+1)/10.0,0.03+(0.19 if i%2==0 else 0.0),0.12)
		_bar(out,hinge,tip,0.088,CHALK if i%2==0 else BRASS,1.02)
		hinge = tip
	_box(out,hinge,Vector3(0.13,0.55,0.37),OAK,0.54,b)
	_box(out,hinge-b.x*0.10,Vector3(0.12,0.47,0.39),MINT,1.1,b)
	for i in 7:
		var t := clampf(elapsed*1.25-i*0.032,0,1)
		var p := tr*Vector3(-0.35-i*0.41,0.08+sin(t*PI)*(0.34+i*0.053),0.12+0.22*t)
		_box(out,p,Vector3(0.12,0.044,0.12)*(1.0-t),CHALK,1.12,b.rotated(b.z,t*6.4+i))


static func side_basis(a: Creature) -> Transform3D:
	return a.torso.global_transform.translated_local(Vector3(-3.11,0.32,0.38))


static func _points(school: String) -> PackedVector3Array:
	if not _glyphs.has(school):
		var raw := GlyphShapes.build(str(Grammar.school(school).get("symbol","")))
		var points := PackedVector3Array()
		if raw.size()>1:
			var box := Rect2(raw[0],Vector2.ZERO)
			for q in raw:
				box = box.expand(q)
			for i in 57:
				var v := raw[roundi(i*(raw.size()-1)/56.0)]-box.get_center()
				points.append(Vector3(v.x,-v.y,0.0)/maxf(0.01,maxf(box.size.x,box.size.y)))
		_glyphs[school] = points
	return _glyphs[school]


static func _glyph(out: Array, tr: Transform3D, school: String, size: float, f: float, hue: Color,
		age: float, hanging := false) -> void:
	var pts := _points(school)
	if pts.size()<2:
		return
	var w := 0.034*size+0.017
	var tip := tr*(pts[0]*size)
	for i in range(1,pts.size()):
		var p := tr*(pts[i-1]*size)
		var q := tr*(pts[i]*size)
		if hanging:
			_bar(out,p-tr.basis.z*w*0.47,q-tr.basis.z*w*0.47,w*1.61,SLATE,0.16)
		_bar(out,p,q,w*0.72,GRAY,0.35)
		var progress := clampf(f*(pts.size()-1)-i+1,0.0,1.0)
		if progress>0.0:
			tip = p.lerp(q,progress)+tr.basis.z*w*0.62
			_bar(out,p+tr.basis.z*w*0.62,tip,w*(1.0+sin(i*3.61)*0.05),hue,1.52)
	if f>0.0 and f<1.0:
		var end := tip+tr.basis*Vector3(0.11,-0.11,0.29)
		_bar(out,tip,end,w*1.18,SOFT,1.32)
		_box(out,tip,Vector3.ONE*w*1.54,BRASS,2.6,tr.basis)
		for n in 8:
			var dt := fposmod(age+n*0.148,0.35)
			var drift := _rad(n*7.59)*(0.76*dt)
			_box(out,tip+drift-U*(4.9*dt*dt),Vector3.ONE*(0.032-0.06*dt),CHALK,1.4)


static func _slate(a: Creature, tr: Transform3D, out: Array) -> void:
	var m := a.memory
	var t := a.age
	if m.memory_mode:
		var dt := t-float(m.break_at)
		if dt<1.3:
			for n in 39:
				var p := tr*Vector3(1.38*cos(8.37*n),1.3*sin(4.57*n),0.0)
				p += (_rad(n*2.28)*1.3+U*1.43)*dt-U*4.9*dt*dt
				if p.y>0.05:
					_box(out,p,Vector3(0.17,0.24,0.11),SLATE if n%4 else COPPER,0.8,Basis.from_euler(_rad(n)*dt*8))
		return
	var b := tr.basis
	var surface := Color("162338") if t<m.veil else SLATE
	if t<m.board_wet or t<m.slippery:
		surface = Color("27435a")
	_box(out,tr.origin,Vector3(3.20,3.00,0.12),surface,0.42,b)
	for axis: Vector3 in [X,U]:
		var half := 1.59 if axis==X else 1.49
		var edge := Vector3(0.105,3.08,0.18) if axis==X else Vector3(3.26,0.105,0.18)
		for s: float in [-1.0,1.0]:
			_box(out,tr*(axis*s*half),edge,OAK,0.50,b)
			_box(out,tr*(axis*s*(half-0.05)+Z*0.092),edge*(Vector3(1,1,0.12)-axis*0.83),COPPER,0.63,b)
			for q: float in [-1.0,1.0]:
				var corner := Vector3(1.59*q,1.49*s,0.11)
				_box(out,tr*corner,Vector3(0.15,0.15,0.065),COPPER,0.7,b)
				_box(out,tr*(corner+Z*0.05),Vector3(0.071,0.071,0.05),BRASS,0.8,b.rotated(b.z,PI/4.0))
				_bar(out,tr*(corner-X*0.21*q),tr*(corner-U*0.21*s),0.036,BRASS,0.55)
	for s: float in [-1.0,1.0]:
		var foot := tr*Vector3(1.32*s,-1.41,0.0)
		var floor_p := Vector3(foot.x,0.14,foot.z)
		_bar(out,foot,floor_p,0.14,OAK,0.57)
		_box(out,floor_p,Vector3(0.24,0.22,0.18),COPPER,0.74,b)
		_box(out,floor_p+b.z*0.12,Vector3.ONE*0.095,BRASS,0.88,b.rotated(b.z,t*1.81))
	for n in 22:
		var p := Vector3(sin(n*1.79)*1.26,cos(n*3.27)*1.28,0.068)
		_bar(out,tr*p,tr*(p+Vector3(0.03+0.13*sin(n+2),0.008,0)),0.012,GRAY,0.36)
	_box(out,tr*Vector3(0,-1.51,0.14),Vector3(2.86,0.13,0.29),OAK,0.75,b)
	for n in 4:
		_box(out,tr*Vector3(-1.22+n*0.27,-1.41,0.16),Vector3(0.19,0.057,0.058),ROSE if n==1 else CHALK,0.64,b)
	if m.slate_hits>0:
		var last := Vector3(1.48,1.11,0.087)
		for n in 8:
			var p := last+Vector3(-0.11,-0.15+sin(2.83*n)*0.24,0.0)
			_bar(out,tr*last,tr*p,0.03,GRAY,0.65)
			last = p
	if t<m.board_wet or t<m.slippery:
		for n in 14:
			var q := Vector3(1.34*sin(8.31*n),1.4-fposmod(2.73*n+t*0.41,2.7),0.09)
			_bar(out,tr*q,tr*(q+0.08*U),0.026,COLD,0.98)


## The off-board writing hangs from the Lecturer's free hand. Chalk
## dust follows the same stroke sample as the lit tip of the glyph.
static func _ribbon(a: Creature, out: Array, face: Transform3D, school: String, f: float) -> void:
	var pts := _points(school)
	if pts.size()<2:
		return
	var nib := f*float(pts.size()-1)
	var index := mini(floori(nib),pts.size()-2)
	var end := face*(pts[index].lerp(pts[index+1],nib-index)*2.70+Vector3(0.11,-0.11,0.29))
	var start := a.flesh_at(Vector3(-0.96,-0.28,0.58))
	var elbow := start.lerp(end,0.5)+face.basis*Vector3(-0.52,-0.77,0.40)
	for i in 18:
		var u := (i+fposmod(a.age*5.0,1.0))/18.0
		var p := start.lerp(elbow,u).lerp(elbow.lerp(end,u),u)
		_box(out,p,Vector3.ONE*(0.065-0.038*u),BRASS if i%4==0 else MINT,1.37)
	_box(out,start,Vector3.ONE*0.11,MINT,1.42,face.basis)
	# Two brass corners framing the air, without a second opaque slate.
	for s: float in [-1.0,1.0]:
		var corner := face*Vector3(1.49*s,1.48*s,0.0)
		_bar(out,corner,corner-face.basis.x*0.42*s,0.048,BRASS,1.0)
		_bar(out,corner,corner-face.basis.y*0.42*s,0.048,BRASS,1.0)


## Both endpoints are fixed at release. The floor chalk and the
## projectile agree even if the wizard moves or the board recoils.
static func _lane(a: Creature, out: Array) -> void:
	var m := a.memory
	var origin: Vector3 = m.origin
	var target: Vector3 = m.target
	var axis := origin.direction_to(target).slide(U).normalized()
	if axis.is_zero_approx():
		return
	var side := axis.cross(U)
	var start := origin.slide(U)+U*0.055
	var end := target.slide(U)+U*0.055
	var length := start.distance_to(end)
	for s: float in [-1.0,1.0]:
		var edge := side*0.52*s
		_bar(out,start+edge,end+edge+axis*0.7,0.047,ROSE,1.43)
		_bar(out,end+edge-axis*0.52,end-edge+axis*0.52,0.078,CHALK,1.8)
	for i in 6:
		var tip := start+axis*length*(i+fposmod(a.age*2.5,1.0))/6.0
		for s: float in [-1.0,1.0]:
			_bar(out,tip,tip-axis*0.29+side*0.22*s,0.049,ROSE,1.61)
	for i in 18:
		var p := origin.lerp(target,(i+fposmod(a.age*5.0,1.0))/18.0)
		_box(out,p,Vector3.ONE*0.059,ROSE,1.76)


## A small brass hourglass on top of the frame, away from the answers.
## Only appears after contact, so it never looks like a second assignment.
## The energy falls as the sand collects in the upper bulb.
static func _hourglass(out: Array, tr: Transform3D, dt: float) -> void:
	var frame := tr.translated_local(Vector3(1.09,1.88,0.17))
	var u := smoothstep(0.0,0.54,dt)
	var energy := lerpf(1.60,0.51,u)
	for sign_x: float in [-1.0,1.0]:
		var foot := frame*(U*sign_x*0.31)
		_box(out,foot,Vector3(0.58,0.083,0.19),BRASS,energy,frame.basis)
		_bar(out,frame*Vector3(0.21*sign_x,-0.28,0.0),frame*Vector3(-0.21*sign_x,0.28,0.0),0.05,BRASS,energy)
		var fill := u if sign_x>0.0 else 1.0-u
		if fill>0.02:
			_box(out,frame*(U*sign_x*(0.258-0.06*fill)),Vector3(0.19,0.12*fill,0.073),COLD,energy,frame.basis)
	if u<1.0:
		for i in 4:
			var y := fposmod(dt*2.9+0.25*i,1.0)*0.40-0.20
			_box(out,frame*Vector3(0.0,y,0.046),Vector3.ONE*0.056,MINT,1.72,frame.basis)


## The sponge goes over it in three strokes and leaves a wet, empty board.
static func _smear(out: Array, face: Transform3D, dt: float) -> void:
	for n in 3:
		var u := clampf(dt*3.6-n*0.8,0.0,1.0)
		if u <= 0.0:
			continue
		var from := Vector3(-1.15 if n%2 == 0 else 1.15,0.85-0.8*n,0.05)
		var to := Vector3(-from.x,from.y-0.25,0.05)
		var end := from.lerp(to,u)
		_bar(out,face*from,face*end,0.42,GRAY,0.30)
		_bar(out,face*(from+U*0.16),face*(end+U*0.16),0.05,CHALK,0.42)
		if u < 1.0:
			_box(out,face*(end+Z*0.12),Vector3(0.52,0.36,0.26),BRASS,1.1,face.basis)
			for i in 10:
				var s := fposmod(dt*2.0+i*0.137,1.0)
				_box(out,face*(end+Vector3(sin(i*2.4)*0.5*s,0.2*s,0.2+0.6*s))-U*0.7*s*s,Vector3.ONE*0.07*(1.0-s),CHALK,1.3)


static func _lesson(a: Creature, tr: Transform3D, out: Array) -> void:
	var m := a.memory
	var t := a.age
	var f := clampf(1.0-a.telegraph/maxf(0.01,m.wind),0.0,1.0)
	var surface := tr.translated_local(Z*0.21)
	if m.move=="red_correction":
		_glyph(out,surface,m.mistake.spec.subject,1.74,1.0,ROSE,t)
		for n in 40:
			var p := PI/2.0+TAU*n/40.0
			if n>40.0*minf(1.0,0.08+f*1.65):
				break
			var q := p+TAU/40.0
			var r := 1.27+0.021*cos(n*2.642)
			_bar(out,surface*Vector3(cos(p)*r,sin(p)*r,0.0),surface*Vector3(cos(q)*r,sin(q)*r,0.0),0.096,ROSE,1.85)
		return
	var color := MINT if a.age<m.pause_until or a.age<m.desk_until else CHALK
	var clock := f
	if m.move=="lesson" and not m.memory_mode and m.rewind_at>=0.0:
		var dt := t-float(m.rewind_at)
		_hourglass(out,tr,dt)
		# Chalk follows its exact path backwards. The timer rail already
		# reflects the true remaining window, including the reclaimed time.
		if dt<0.34:
			f = clampf(f+(1.0-smoothstep(0.0,0.34,dt))*float(m.rewind_s)/maxf(0.01,m.wind),0.0,1.0)
			color = COLD
	if m.payload!="":
		_glyph(out,surface.translated_local(-X*0.79),m.subject,1.26,clampf(f*2.21,0.0,1.0),color,t,m.memory_mode)
		_glyph(out,surface.translated_local(X*0.79),m.payload,1.26,clampf((f-0.54)*2.18,0.0,1.0),color,t,m.memory_mode)
		var comma := BRASS if f>=0.44 else SOFT
		_box(out,surface*(-U*0.62),Vector3.ONE*0.14,comma,1.65,tr.basis)
		_bar(out,surface*(-U*0.64),surface*(-U*0.83-X*0.09),0.09,comma,1.46)
	else:
		for school: String in [m.subject,m.alternate]:
			if school=="":
				continue
			var side: bool = school==m.alternate
			var face := side_basis(a) if side else surface
			if m.claimed.has(school):
				_bar(out,face*Vector3(-0.75,0.0,0.0),face*Vector3(-0.41,-0.48,0.0),0.16,MINT,1.6)
				_bar(out,face*Vector3(-0.41,-0.48,0.0),face*Vector3(0.76,0.6,0.0),0.16,MINT,1.6)
			else:
				if m.move=="last_chalk":
					_glyph(out,m.reply_face,school,2.70,1.0,ROSE,t,m.memory_mode or side)
				else:
					if Acts.wiped(a):
						_smear(out,face,t-float(m.start)-float(Acts.cfg().show_s))
						continue
					_glyph(out,face,school,2.70,Acts.written(a,f),color,t,m.memory_mode or side)
					if side:
						_ribbon(a,out,face,school,f)
	for n in 30:
		var passed := (n+0.5)/30.0<clock
		_box(out,surface*Vector3(0.091*(n-14.5),1.48,0.0),Vector3(0.070,0.051,0.04),COPPER if passed else BRASS,0.8,tr.basis)


static func _threats(a: Creature, out: Array) -> void:
	var m := a.memory
	var t := a.age
	var f := clampf(1.0-a.telegraph/maxf(0.01,m.wind),0.0,1.0)
	if m.hard:
		var stubs: Array = m.stubs if m.move=="chalk_stub" else m.shots
		for row: Dictionary in stubs:
			if not row.has("flight"):
				continue
			for i in 14:
				var u := (i+f)/14.0
				var p: Vector3 = row.origin.lerp(row.target,u)-U*0.5*pow(u*float(row.flight),2.0)
				_box(out,p,Vector3.ONE*0.067,CHALK if i%4 else ROSE,1.47)
		if m.move=="eraser_clap" or t<m.dust_until:
			_chalk_fall(a,out,f)
			return
	if m.move=="eraser_clap" or t<m.dust_until:
		for i in 28:
			var p: Vector3 = m.dust+_rad(i*TAU/28.0)*2.89
			_box(out,p,Vector3(0.09,0.09,0.36),SOFT if t<m.dust_until else ROSE,1.31,Basis(U,-i*TAU/28.0))
		if m.move=="eraser_clap":
			for s: float in [-1.0,1.0]:
				var p := a.torso.to_global(Vector3(-0.48+s*(1.07-0.98*f),0.4,0.96))
				_box(out,p,Vector3(0.18,0.59,0.28),ROSE,0.79,a.torso.global_basis)
		else:
			for i in 86:
				var lift := fposmod(i*0.42+t*0.63,1.0)
				var p: Vector3 = m.dust+_rad(4.37*i+lift*0.79)*(1.50+sin(i*1.87)*1.22)+U*lift*1.93
				_box(out,p,Vector3.ONE*(0.093-0.07*lift),SOFT,1.19)
	elif m.move=="easel_ram":
		var end: Vector3 = m.ram_from+m.ram_dir*m.ram_stop
		for s: float in [-1.0,1.0]:
			var offset: Vector3 = m.ram_dir.cross(U)*s*1.16+U*0.053
			_bar(out,m.ram_from.slide(U)+offset,end.slide(U)+offset,0.057,ROSE,1.54)
			var marker: Vector3 = m.ram_from.lerp(end,f).slide(U)+U*0.053
			_bar(out,marker,marker+offset*0.52-m.ram_dir*0.66,0.093,ROSE,1.68)
	elif m.move in ["pointer_rap","chalk_stub"]:
		var p := a.flesh_at(Vector3(-0.42,0.04,0.98))
		if m.move=="pointer_rap":
			_bar(out,p,p.lerp(m.target,0.53+f*0.39),0.08,ROSE,1.8)
		elif not m.hard:
			for n in 11:
				var q := p.lerp(m.target,(n+f)/11.0)
				_box(out,q,Vector3.ONE*0.052,ROSE,1.46)


## Each heavy grain drops straight into a chalk dash at its foot.
## The last dashes lie at the same radius as the accuracy penalty.
static func _chalk_fall(a: Creature, out: Array, f: float) -> void:
	var m := a.memory
	var tell: bool = m.move=="eraser_clap"
	if tell:
		for sign_x: float in [-1.0,1.0]:
			var p := a.torso.to_global(Vector3(-0.48+sign_x*(1.07-0.98*f),0.4,0.96))
			_box(out,p,Vector3(0.18,0.59,0.28),ROSE,0.79,a.torso.global_basis)
	for i in 56:
		var angle := i*2.40
		var ray := _rad(angle)
		var pos: Vector3 = m.dust+ray*m.cloud_r*sqrt(i/55.0)
		var u := fposmod(i*0.374+a.age*1.37,1.0)
		var width := 0.09+0.19*(0.5+0.5*cos(i*1.79))
		_box(out,pos,Vector3(width,0.04,0.086),ROSE if tell else SOFT,1.12,Basis(U,-angle))
		var grain := pos+U*(1.0-u*u)*(0.41 if tell else 2.23)
		_box(out,grain,Vector3.ONE*(0.052+0.036*u),CHALK,1.30)


static func cells(a: Creature) -> Array:
	var m := a.memory
	var out := []
	var tr := board_basis(a)
	var t := a.age
	_slate(a,tr,out)
	_desk(a,out)
	if m.move in ["last_chalk","last_flight"]:
		_lane(a,out)
	if m.move in ["lesson","red_correction","last_chalk"]:
		_lesson(a,tr,out)
	var dt := t-float(m.flourish)
	if dt<0.78:
		for n in 31:
			var f := clampf(dt*1.83-n*0.008,0.0,1.0)
			var q := tr*Vector3(sin(n*7.64),cos(n*3.51),0.42)
			q = q.lerp(a.director.hand(),f)+_rad(n*6.84)*sin(PI*f)*0.79
			_box(out,q,Vector3.ONE*0.079,MINT if n%3 else CHALK,1.49)
	for n in 34:
		var speed := 0.52+sin(n*1.69)*0.23
		var drift := fposmod(t*speed+0.45*n,1.0)
		var p := a.torso.to_global(Vector3(-0.62,0,0.29)).slide(U)
		p += _rad(n*1.76+drift*1.29)*(0.35+0.59*drift)+U*(0.055+0.62*drift*drift)
		_box(out,p,Vector3.ONE*(0.064-0.042*drift),SOFT,0.76)
	for i in int(m.goal):
		var p := tr*Vector3((i-float(m.goal)*0.5+0.5)*0.31,1.70,0.0)
		_box(out,p,Vector3(0.157,0.157,0.083),MINT if i<m.stage else BRASS,1.08,tr.basis.rotated(tr.basis.z,PI/4.0))
	_threats(a,out)
	return out
