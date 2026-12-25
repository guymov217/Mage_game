extends RefCounted
## Mirror Hall. One batch carries the floating glyphs, angled returns,
## illuminated seams, and the facets falling from a shattered plane.
const Acts := preload("res://scripts/creatures/prism_acts.gd")
const Kit := preload("res://scripts/creatures/bestiary/beast_kit_b.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const DEEP := Color("112139")
const NIGHT := Color("10142a")
const BACK := Color("3e434a")
const SILVER := Color("8a9098")
const BRIGHT := Color("c8ccd0")
const PINK := Color("ffe4f0")
const FROST := Color("d8f0ff")
const HOT := Color("fd8967")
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
	// Negative energy marks the gold inlay. Keep its narrow dark rim
	// visible even against silver facets and the white hit flash.
	if (dye.a < 0.0) {
		float foil = smoothstep(0.04,0.23,min(border.x,border.y));
		ALBEDO = vec3(0.0);
		EMISSION = mix(vec3(0.025,0.002,0.048),dye.rgb*(-dye.a),foil);
	}
}
"""



static func enter(a: Creature) -> void:
	if a.director.yard.headless:
		return
	var node := MultiMeshInstance3D.new()
	node.name = "SilverScript"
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
	a.memory.facets = node
	draw(a)


static func draw(a: Creature) -> void:
	var m := a.memory
	m.next_draw = a.age+1.0/40.0
	var out := cells(a)
	var mm: MultiMesh = m.facets.multimesh
	var count := mini(out.size(),mm.instance_count)
	for i in count:
		mm.set_instance_transform(i,out[i][0])
		mm.set_instance_custom_data(i,out[i][1])
	mm.visible_instance_count = count
	var tint := FROST
	if a.age<m.window_until and m.copied!="":
		tint = Caster.school_color(m.copied)
	for id in ["prism","clasp","staff_gem"]:
		var mesh: MeshInstance3D = a.visual.get_node(id)
		var color := tint.srgb_to_linear()
		mesh.set_instance_shader_parameter("potion",Vector4(color.r,color.g,color.b,0.96))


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



static func _facet(out: Array, p: Vector3, w: float, color: Color, phase: float) -> void:
	var b := Basis.from_euler(Vector3(0.34,phase,0.28))
	var point := p+b.y*w*1.84
	var middle := p-b.y*w*0.43
	var other := p-b.y*w*1.55
	for i in 5:
		var f := (i+0.5)/5.0
		var span := (1.0-absf(f-0.40))*w
		_box(out,other.lerp(point,f),Vector3(span,w*0.72,w*0.48),color if i in [1,3] else BACK,0.64,b)
	for s: float in [-1.0,1.0]:
		var corner := middle+b.x*(s*w*0.64)
		_bar(out,point,corner,w*0.14,PINK if s>0 else BRIGHT,1.51)
		_bar(out,other,corner,w*0.14,color,1.46)


static func _shards(out: Array, p: Vector3, elapsed: float, count: int, color: Color) -> void:
	if elapsed<0 or elapsed>1.19:
		return
	for i in count:
		# Each fragment leaves on its own ballistic path.
		var velocity := _rad(i*2.427)*(0.57+fposmod(i*0.78,2.35))+U*(1.45+sin(i*6.8)*1.6)
		var q := p+velocity*elapsed-U*4.9*elapsed*elapsed
		if q.y>0.041:
			_facet(out,q,0.047+0.018*sin(i*7.3),color,elapsed*9.2+i)


static func cells(a: Creature) -> Array:
	var m := a.memory
	var tr := a.torso.global_transform
	var out := []
	var t := a.age
	_body(a,out,tr)
	if not m.tuned.is_empty():
		_fissures(a,out)
	if t<m.window_until:
		_phrase(a,out,tr)
	if t<m.pane_until or m.move=="mirror_pane":
		_pane(a,out)
	for row: Dictionary in m.returns:
		_ring(a,out,row,tr)
	_shards(out,a.pos(),t-float(m.cracked_at),24,FROST)
	_shards(out,m.pane_at,t-float(m.pane_broke),15,PINK)
	_threat(a,out,tr)
	return out


## Where the mark of a tuned limb is now.
static func tuned_at(a: Creature, limb: String) -> Vector3:
	var k: Vector3i = a.memory.tuned[limb].cell
	return a._frames()[a.visual._names.find(limb)]*a._place(k) if k.x >= 0 else a.part_target(limb)


## A fork in each live glass surface, anchored in the struck part's pose.
## A short pair of echoes peels away. The split remains a target even
## without motion or colour. At most nine boxes per limb in SilverScript.
## The warm inlay is separate from the pale Sound sparks and blade flash.
static func _fissures(a: Creature, out: Array) -> void:
	var hue := Caster.school_color("sound")
	for limb: String in a.memory.tuned:
		if not a.active_part(limb):
			continue
		var row: Dictionary = a.memory.tuned[limb]
		var part := a.visual.get_node(limb) as MeshInstance3D
		var age := a.age-float(row.at)
		var x := part.global_basis.x*(-1.0 if limb.ends_with("_l") else 1.0)
		var y := part.global_basis.y
		var p := tuned_at(a,limb)+part.global_basis.z*0.032
		var k := 0.095 if limb.begins_with("boot") else 0.15
		var bend := p+(x*0.23-y*0.29)*k
		var top := p+(y+x*0.38)*k
		var gold := Color("ffb331")
		var copper := Color("ff6222")
		_bar(out,p-(y+x*0.31)*k,bend,0.049,copper,-1.50)
		_bar(out,bend,p,0.046,gold,-1.58)
		_bar(out,p,top,0.049,gold,-1.72)
		_bar(out,p,p+(y*0.57-x*0.7)*k,0.044,copper,-1.65)
		_box(out,p,Vector3.ONE*0.059,hue,1.35,part.global_basis)
		if age>=0.54 or a.director.yard.hud.reduce_motion:
			continue
		for i in 2:
			var f := clampf((age-i*0.09)/0.45,0.0,1.0)
			if f<=0.0 or f>=1.0:
				continue
			var q := p+x*(0.12+0.29*f)
			for sign_y: float in [-1.0,1.0]:
				_bar(out,q,q+(y*sign_y-x*0.44)*k*(1.0+f),0.034*(1.0-f),hue,1.45)


static func _body(a: Creature, out: Array, tr: Transform3D) -> void:
	var m := a.memory
	var chest := a.flesh_frame(Vector3(0.0,0.1,0.3)).basis
	var brow := a.flesh_frame(Vector3(0.0,0.29,0.29)).basis
	var t := a.age
	var cold: bool = t<m.frost_until
	var hot: bool = t<m.hot_until and m.heat>=2
	var glow := HOT if hot else FROST
	var live: bool = t<m.window_until
	var stored := mini(3,m.fresh.size())
	# From its third part on it wears what he sent last: a plate of each colour on either shoulder, and those give back.
	var worn: Array = Acts.worn(a) if Acts.wears(a) else []
	for i in worn.size():
		var side_x := -1.0 if i == 0 else 1.0
		var hue := Caster.school_color(worn[i])
		for j in 5:
			_box(out,a.flesh_at(Vector3(side_x*(0.40+0.05*j),0.52-0.055*j*(1.0+0.12*j),0.10)),Vector3(0.17,0.09,0.42-0.03*j),hue,1.25,chest)
		_bar(out,a.flesh_at(Vector3(side_x*0.33,0.42,0.33)),a.flesh_at(Vector3(side_x*0.10,-0.18,0.36)),0.07,hue,1.4)
	for i in 3:
		var phase := t*1.25+i*TAU/3.0
		var p := tr*Vector3(cos(phase)*1.06,0.51+sin(phase*2)*0.23,sin(phase)*0.55)
		var hue := SILVER
		if i < worn.size():
			hue = Caster.school_color(worn[i])
		elif worn.is_empty() and i<stored and not m.fresh[i].failed:
			hue = Caster.school_color(m.fresh[i].school)
		_facet(out,p,0.144 if i<stored or i < worn.size() else 0.089,hue,phase)
		if cold:
			_bar(out,p,p+U*0.13,0.069,FROST,1.67)
	var thread := 0.067 if live else 0.035
	var color := Caster.school_color(m.copied) if live and m.copied!="" else BRIGHT
	var side := -1.0 if a.director.wizard.wand_side()=="L" else 1.0
	var hand := a.flesh_at(Vector3(0.71*side,0.023,0.35))
	var tip := a.flesh_at(Vector3(0.886*side,0.41,0.431))
	var heart := a.flesh_at(Vector3(0.18*side,0.1,0.24))
	_bar(out,hand,tip,thread,color)
	for j in 10:
		var u := fposmod(t*1.52+j*0.10,1.0)
		var q := heart.lerp(hand,u)+U*sin(PI*u)*0.13
		_box(out,q,Vector3.ONE*(0.084-u*0.03),color,1.65)
	if t<m.blind_until:
		for i in range(-4,5):
			_box(out,a.flesh_at(Vector3(i*0.051,0.303,0.318)),Vector3(0.065,0.087,0.06),FROST if cold else DEEP,0.65,brow)
	if m.mask_lost:
		# A mirror plate replaces the broken face immediately.
		for i in range(-4,5):
			var span := 0.56-0.053*absf(i)
			_box(out,a.flesh_at(Vector3(i*0.055,0.27,0.283)),Vector3(0.062,span,0.082),SILVER if i<2 else BRIGHT,0.84,brow)
	for i in mini(2,int(m.stage)):
		var dir := 1.0 if i==0 else -1.0
		var line := [Vector3(0.023,0.02,0.385),Vector3(0.13,-0.073,0.335),Vector3(0.17,-0.22,0.307),
			Vector3(0.09,-0.34,0.307),Vector3(0.24,-0.63,0.307),Vector3(0.19,-0.73,0.31)]
		for j in 5:
			var v := Vector3(dir,1.0,1.0)
			_bar(out,a.flesh_at(line[j]*v),a.flesh_at(line[j+1]*v),0.026,glow,1.57)
	if m.stage>=2:
		var core := a.flesh_at(Vector3(0.028,0.009,0.38))
		_facet(out,core,0.086+0.022*sin(t*7.8),FROST,t*3.4)


static func _symbol(rec: Dictionary) -> PackedVector3Array:
	if rec.has("figure"):
		return rec.figure
	var ev: CastEvent = rec.ev
	var points := PackedVector3Array()
	if ev.stroke!=null and ev.stroke.points.size()>1:
		# The Double's own drawing is the player's release in a mirror.
		points = Kit.glyph_points(ev.stroke,Vector3.ZERO,Vector3.FORWARD,1.0,31)
	elif not rec.failed:
		var id := str(Grammar.school(rec.school).get("symbol",""))
		if id!="":
			var glyph := GlyphShapes.build(id)
			if glyph.size()>=2:
				var bounds := Rect2(glyph[0],Vector2.ZERO)
				for p in glyph:
					bounds = bounds.expand(p)
				var step := maxi(1,ceili(float(glyph.size())/31.0))
				for i in range(0,glyph.size(),step):
					var q: Vector2 = (glyph[i]-bounds.get_center())/maxf(0.1,maxf(bounds.size.x,bounds.size.y))
					points.append(Vector3(-q.x,-q.y,0.0))
	rec.figure = points
	return points


static func _phrase(a: Creature, out: Array, tr: Transform3D) -> void:
	var m := a.memory
	var now := a.age
	for i: int in range(m.phrase.size()-1,-1,-1):
		var rec: Dictionary = m.phrase[i]
		var color := SILVER if rec.failed else Caster.school_color(rec.school)
		var full: bool = i==0 or i==m.cursor
		var progress := 1.0
		if i==0 and m.move=="reflection":
			progress = clampf((now-float(m.start))/maxf(0.1,float(m.wind)*0.70),0.03,1.0)
		elif i==m.cursor and i!=0:
			progress = clampf(1.0-(float(m.copy_at)-now)/0.30,0.0,1.0)
		var size := 2.80 if i==0 else (1.12+1.68*progress if full else 1.12)
		var x := 1.90 if i==0 else (-1.23 if i==1 else -2.62)
		if i!=0 and full:
			x = -2.0
		if i!=0 and not full and m.cursor in [1,2]:
			continue
		var panel := tr.translated_local(Vector3(x,1.25 if i==0 or full else 0.65,0.46))
		var w := size*0.54
		var vectors := [Vector3(-w,w,0),Vector3(w,w,0),Vector3(w,-w,0),Vector3(-w,-w,0)]
		for j in 4:
			var p: Vector3 = panel*vectors[j]
			var q: Vector3 = panel*vectors[(j+1)%4]
			_bar(out,p,p.lerp(q,0.25),0.037,color,1.46)
			_bar(out,q,p.lerp(q,0.75),0.037,BRIGHT,1.1)
			_box(out,p,Vector3.ONE*0.051,PINK,1.43)
		var points := _symbol(rec)
		var count := mini(points.size()-1,ceili((points.size()-1)*progress))
		for j in maxi(0,count):
			var at := panel*(points[j]*size)
			var to := panel*(points[j+1]*size)
			_bar(out,at,to,size*0.042,NIGHT,0.16)
			_bar(out,at+tr.basis.z*0.047,to+tr.basis.z*0.047,size*0.024,color,1.47)
		if count>=0 and full:
			var where := panel*(points[count]*size)
			_box(out,where,Vector3.ONE*0.11,PINK,1.55)


static func _pane(a: Creature, out: Array) -> void:
	var m := a.memory
	if m.pane=="":
		return
	var face: Vector3 = m.pane_face
	var side := U.cross(face)
	var tr := Transform3D(Basis(side,U,face),m.pane_at)
	var color := Caster.school_color(m.pane)
	var h := 1.0 if m.move!="mirror_pane" else clampf(1.0-a.telegraph/maxf(0.001,m.wind),0.0,1.0)
	for sign_x: float in [-1.0,1.0]:
		var foot := tr*Vector3(sign_x*0.80,-1.0,0)
		_bar(out,foot,foot+U*2*h,0.065,BRIGHT,1.23)
		_bar(out,foot+U*2*h,m.pane_at+U*(2*h-1),0.059,color)
		_bar(out,foot,foot-side*0.8*sign_x,0.059,color)
		for i in 6:
			var p := foot-side*sign_x*0.058+U*(1.0+2*i)*h/6.0
			_box(out,p,Vector3.ONE*0.085,color,1.30)
	# Broken diagonal highlights make the intercept plane readable over
	# the clock face. Keep the middle clear for the projected glyph.
	for j in 3:
		for i in 14:
			var u := fposmod(0.15*a.age + j/3.0 + i*0.011, 1.0)
			var x := -0.69 + 1.38*u
			var y := -0.91 + 1.82*fposmod(u + j*0.34, 1.0)
			if y > 2.0*h - 1.0:
				continue
			var p := tr*Vector3(x,y,0.035)
			_bar(out,p,p+side*0.012+U*0.017,0.018,FROST,1.25)
	if m.pane_hits>0:
		var point := tr*Vector3(-0.29,0.38,0.0)
		for i in 5:
			var dir := side*cos(i*1.26)+U*sin(i*1.26)
			var mid := point+dir*0.18
			_bar(out,point,mid,0.028,PINK)
			_bar(out,mid,mid+dir*0.24+side*0.06,0.021,PINK)


static func _ring(a: Creature, out: Array, row: Dictionary, tr: Transform3D) -> void:
	var progress := 1.0-clampf((float(row.due)-a.age)/0.35,0.0,1.0)
	var size := 0.084+0.29*progress
	var tint := Caster.school_color(row.school)
	for i in 15:
		var angle := i*TAU/15.0
		var p: Vector3 = row.pos+tr.basis*(X*cos(angle)+U*sin(angle))*size
		_box(out,p,Vector3.ONE*0.047,BRIGHT,1.57)
	for i in 11:
		var p: Vector3 = row.pos+row.axis*(0.077+i*0.18)
		_box(out,p,Vector3.ONE*0.053,tint,1.48)


static func _threat(a: Creature, out: Array, tr: Transform3D) -> void:
	var m := a.memory
	var t := a.age
	if m.hard and (m.move=="shard_volley" or not m.volley.is_empty()):
		var waiting: Array = m.fan if m.move=="shard_volley" else m.volley
		for part: Dictionary in waiting:
			_facet(out,part.origin,0.15,FROST,part.slot+2.0*t)
			for i in 21:
				var p: Vector3 = part.origin.lerp(part.aim,i/21.0)
				_box(out,p,Vector3.ONE*0.057,HOT if i%4==0 else PINK,1.36)
		return
	match m.move:
		"shatter_burst":
			for i in 40:
				var ray := _rad(i*TAU/40.0)
				var p := tr.origin.slide(U)+U*0.12
				_bar(out,p+ray*3.75,p+ray*4.04,0.084,HOT,1.40)
				var end := p+ray*0.84+U*(1.15+sin(6.0*t+i*2.7))
				_box(out,end,Vector3.ONE*0.067,FROST,1.84)
		"shard_volley":
			for dx: float in [-0.79,0.0,0.79]:
				var p := tr*Vector3(dx*0.72,0.38,0.53)
				var q: Vector3 = m.target+tr.basis.x*dx
				_facet(out,p,0.13,FROST,dx+2.0*t)
				for i in 23:
					var point := p.lerp(q,i/23.0)
					_box(out,point,Vector3.ONE*0.048,HOT if i%4==0 else PINK,1.36)
		"staff_strike","mirror_shove":
			var from := a.flesh_at(Vector3(0.77,0.72,0.53))
			for i in 12:
				_box(out,from.lerp(m.target,i/12.0),Vector3.ONE*0.064,HOT,1.21)
		"mirror_step":
			for i in 10:
				var p: Vector3 = m.step_from.lerp(m.step_to,i/10.0)
				_box(out,p.slide(U)+U*0.07,Vector3.ONE*0.076,FROST)
	if t-m.step_start<0.67:
		var start: Vector3 = m.step_from
		for i in 7:
			var q := start.lerp(a.pos(),float(i)/7.0)
			_bar(out,q-U*0.64,q+U*0.68,0.054+0.009*i,FROST,0.83)
