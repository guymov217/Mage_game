extends RefCounted
## One instanced pass for the fine wire work, eyespots, feathers of flame,
## live silk threads and transient effects. The lamp and all eight moths
## remain physical voxel meshes, including their damaged faces.
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const PEACH := Color("fccaa8")
const IVORY := Color("fff0bf")
const FEED := Color("d4e785")
const GOLD := Color("eba956")
const DARK := Color("48243a")
const BRASS := Color("a76547")
const SILK := Color("f8ccae")
const DIM := Color("574458")
const ICE := Color("a6e3f5")
const HOT := Color("f16645")
const PINK := Color("f78693")
const STEEL := Color("a5c8e8")
const COBALT := Color("477adb")
const MINT := Color("7dff9a")
const GHOST := Color("60dcca")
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
	node.name = "SilkAndEmber"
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
	a.memory.silk = node
	draw(a)


static func draw(a: Creature) -> void:
	var m := a.memory
	m.next_draw = a.age+1.0/40.0
	var mm: MultiMesh = m.silk.multimesh
	var out := cells(a)
	var count := mini(out.size(),mm.instance_count)
	for i in count:
		mm.set_instance_transform(i,out[i][0])
		mm.set_instance_custom_data(i,out[i][1])
	mm.visible_instance_count = count
	var lamp := PEACH
	if a.age<m.frost_until:
		lamp = ICE
	elif a.age<m.dim_until:
		lamp = DIM
	elif a.age<m.fed_until:
		lamp = FEED
	elif m.stage==1:
		lamp = Color("da8a66")
	elif m.stage==2:
		lamp = Color("924655")
	_stain(a,"lantern",lamp,0.67)
	_stain(a,"filigree",BRASS,0.43)
	for bug: Dictionary in m.moths.values():
		var tint := IVORY if bug.role=="bearer" else FEED
		if m.stage==2:
			tint = HOT
		if bug.role=="fled":
			tint = PINK
		if bug.role=="dead":
			tint = DARK
		_stain(a,bug.id,tint,0.60)


static func _stain(a: Creature, key: String, c: Color, k: float) -> void:
	var mesh: MeshInstance3D = a.visual.get_node(key)
	var tint := c.srgb_to_linear()
	mesh.set_instance_shader_parameter("potion",Vector4(tint.r,tint.g,tint.b,k))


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



static func cells(a: Creature) -> Array:
	var out := []
	_lamp(a,out)
	for bug: Dictionary in a.memory.moths.values():
		if bug.role!="dead" and not bug.body.severed and bug.body.alive_count>0:
			_moth(a,bug,out)
	_moves(a,out)
	if not a.memory.magnet_axis.is_zero_approx() and a.age<a.memory.magnet_until:
		_magnets(a,out,a.memory.magnet_axis)
	if not a.memory.shade.is_empty() and a.age<a.memory.shade.until:
		_shade(a,out)
	return out


## A bone-white thorax and paired ribs on the mosaic. The same silhouette
## folds up and sprouts antennae and green wings as the spell takes hold.
static func _shade(a: Creature, out: Array) -> void:
	var g: Dictionary = a.memory.shade
	var t := a.age-float(g.start)
	var up := smoothstep(0.0,0.56,t) if g.serial>0 else 0.0
	var scale := 0.82+0.18*smoothstep(0.0,0.35,float(g.until)-a.age)
	var power := (1.62+0.24*sin(4.7*t))*smoothstep(0.0,0.28,float(g.until)-a.age)
	var front: Vector3 = (a.director.player()-g.point).slide(U).normalized()
	if front.is_zero_approx():
		front = Z
	var pose := Basis(U.cross(front),U,front)*Basis(X,-1.46*(1.0-up))
	var base := Transform3D(pose.scaled_local(Vector3.ONE*scale),g.point)
	_box(out,base.origin,Vector3(0.098,0.52,0.108)*scale,IVORY,power,pose)
	for s: float in [-1.0,1.0]:
		var flap := s*(0.09+up*0.79*sin(t*19.6))
		var fan := base.rotated_local(U,flap)
		var end := fan*Vector3(s*0.62,0.34,0)
		var lower := fan*Vector3(s*0.41,-0.32,0)
		var root := fan*Vector3(0,0.10,0)
		var elbow := fan*Vector3(s*0.44,0.0,0)
		_bar(out,root,end,0.071,MINT,power)
		_bar(out,root,lower,0.056,MINT,power)
		_bar(out,root,elbow,0.046,IVORY,power)
		_bar(out,end,elbow,0.064,GHOST,power)
		_bar(out,elbow,lower,0.044,GHOST,power)
		_bar(out,base*Vector3(0,0.21,0),base*Vector3(s*0.17,0.40,0),0.032,IVORY,power)
		if up>0:
			_box(out,fan*Vector3(s*0.39,0.12,0),Vector3(0.12,0.13,0.09)*scale,IVORY,power,fan.basis)
			_box(out,base*Vector3(s*0.061,0.16,0.075),Vector3.ONE*0.082,MINT,power,pose)
		for j in 4:
			var f := fposmod(t*1.44+0.25*j+0.12*s,1.0)
			var p := elbow+X*0.13*s*sin(PI*f)+U*f*(0.44-up*1.09)
			_box(out,p,Vector3.ONE*0.065*(1.0-f),MINT,power)
	if g.serial>0:
		var hunter: Dictionary = a.memory.moths[a.memory.chaser]
		var from: Vector3 = hunter.body.global_position
		for i in 7:
			var f := fposmod(t*1.5+i/7.0,1.0)
			_box(out,from.lerp(g.point,f)+U*0.15*sin(PI*f),Vector3.ONE*0.045,GHOST,power)


## Two little horseshoes clamp the brass cheeks. Iron filings race from
## their poles toward the caster. Leave the shutters and flare lane clear.
static func _magnets(a: Creature, out: Array, axis: Vector3) -> void:
	var right := U.cross(axis)
	var basis := Basis(right,U,axis)
	var left := float(a.memory.magnet_until)-a.age
	var glow := 0.44+0.82*smoothstep(0.0,0.33,left)
	for side: float in [-1.0,1.0]:
		var base := a.pos()+axis*1.23+right*side*1.09-U*0.11
		var tr := Transform3D(basis,base).rotated_local(Z,-0.21*side)
		var prev := -X*0.22
		for i in range(1,7):
			var end := (-X*cos(i*PI/6.0)+U*sin(i*PI/6.0))*0.22
			_bar(out,tr*prev,tr*end,0.116,STEEL,glow)
			prev = end
		for pole: float in [-1.0,1.0]:
			var leg := X*pole*0.22
			var tint := HOT if side*pole>0.0 else COBALT
			_box(out,tr*(leg-U*0.13),Vector3(0.12,0.31,0.13),tint,glow,tr.basis)
			_box(out,tr*(leg-U*0.316),Vector3(0.157,0.085,0.16),IVORY,glow,tr.basis)
			var tip := tr*(leg-U*0.35)
			for j in 5:
				var u := fposmod(j*0.2+0.14*side+0.08*pole+a.age*1.38,1.0)
				var path := right*side*(0.33*sin(PI*u))+U*(0.44*u*u-0.15*sin(PI*u))
				var p := tip+path+axis*(0.08+u*1.03)
				var size := maxf(0.06,sin(PI*u))
				_box(out,p,Vector3(0.061,0.064,0.18)*size,STEEL if j%2 else tint,glow,basis)


static func _lamp(a: Creature, out: Array) -> void:
	var m := a.memory
	var t := a.age
	var open: bool = m.pane==2 or t<m.open_until
	var amber := PEACH if t>=m.fed_until else FEED
	var faded: bool = t<m.guard_until or t<m.dim_until
	var hue := ICE if t<m.frost_until else (PINK if faded else amber)
	var central := a.torso.global_transform
	var plane := central.translated_local(Vector3(0.025,-0.28,1.30))
	# Copper ribs over a six-sided glazed face, dark hinged shutters
	# that fan out along both edges on the attack's anticipation.
	var corners := [Vector2(0,0.89),Vector2(0.63,0.53),Vector2(0.69,-0.43),
		Vector2(0,-0.96),Vector2(-0.69,-0.43),Vector2(-0.63,0.53)]
	for i in 6:
		var p := Vector3(corners[i].x,corners[i].y,0)
		var q := Vector3(corners[(i+1)%6].x,corners[(i+1)%6].y,0)
		_bar(out,plane*p,plane*q,0.12,DARK,0.28)
		_bar(out,plane*(p+Z*0.063),plane*(q+Z*0.063),0.047,GOLD,0.89)
		_box(out,plane*(p+Z*0.065),Vector3.ONE*0.12,hue,1.31,central.basis*Basis(Z,0.70))
	var hinge := 0.0
	if m.pane==2:
		hinge = 1.68
	elif open:
		var u := clampf((t-float(m.warn_at))/0.25,0.0,1.0)
		hinge = (1.0-pow(1.0-u,3.0))*1.51+0.09*sin(u*PI)
	elif t-m.open_until<0.18 and m.open_until>0:
		hinge = 1.54*(1.0-(t-float(m.open_until))/0.18)
	for sign_x: float in [-1.0,1.0]:
		var panel := plane.translated_local(X*sign_x*0.655+Z*0.03).rotated_local(U,sign_x*hinge)
		for i in range(-5,6):
			var y := i*0.119
			var w := 0.49-0.15*absf(y)
			var at := Vector3(-sign_x*w*0.5,y,0)
			if m.pane==2 and abs(i)<4:
				continue
			_box(out,panel*at,Vector3(w,0.10,0.049),DIM if i%3 else BRASS,0.28,panel.basis)
			_box(out,panel*(at+Z*0.035),Vector3(w*0.87,0.033,0.056),GOLD if i%3 else PEACH,0.72,panel.basis)
		if m.pane==1:
			var crack := [Vector2(-0.43,0.48),Vector2(-0.26,0.23),Vector2(-0.39,0.04),
				Vector2(-0.14,-0.17),Vector2(-0.21,-0.44)]
			for i in 4:
				var p := Vector3(sign_x*crack[i].x,crack[i].y,0.082)
				var q := Vector3(sign_x*crack[i+1].x,crack[i+1].y,0.082)
				_bar(out,panel*p,panel*q,0.042,ICE,1.67)
	# Three separate tongues of heat recede one at a time. A pending
	# half douse visibly dims the outer flame.
	var flames := maxi(0,3-int(m.stage))
	for i in flames:
		var side := float(i)-float(flames-1)*0.5
		var base := X*side*0.29-U*0.45+Z*0.175
		var scale_y := 0.65+cos(8.0*t+i)*0.07
		if m.move=="lantern_flare":
			scale_y += 0.46
		if faded:
			scale_y *= 0.46
		if m.half and i==flames-1:
			scale_y *= 0.52
		for j in 8:
			var u := j/7.0
			var point := base+U*u*scale_y+X*(sin(3.9*u-5.2*t+i)*0.056*u)
			var size := 0.056+0.12*sin(PI*pow(u,0.61))
			_box(out,plane*point,Vector3(size,0.117,size),IVORY if j<3 else hue,1.83 if open else 0.83,central.basis)
		if open:
			for j in 5:
				var u := fposmod(0.67*t+j*0.21+i*0.13,1.0)
				var p := base+U*(scale_y+u*0.68)+X*sin(u*8+i)*0.095
				_box(out,plane*p,Vector3.ONE*(1.0-u)*0.072,hue,2.04)
	# A douse vents steam sideways, then gravity wins and the droplets
	# fall. Fizz is attached to the body only on the first frame.
	var since := t-float(m.last_douse)
	if since<1.26:
		for i in 62:
			var u := since-i%8*0.046
			if u<0.0:
				continue
			var dir := _rad(i*2.641)
			var p := central.origin+dir*(1.24+u*1.65)
			if i%3==1:
				p.y += 1.33*u+0.01*i-4.9*u*u
				if p.y>0.05:
					_box(out,p,Vector3(0.06,0.15,0.062),ICE,1.57)
			else:
				p.y += 1.93*u-0.48+sin(i*1.1)*0.37
				_box(out,p,Vector3.ONE*(0.13+0.12*sin(i+u))*maxf(0.0,1.2-u),IVORY if i%4==0 else ICE,0.85)


static func _moth(a: Creature, bug: Dictionary, out: Array) -> void:
	var m := a.memory
	var t := a.age
	var body: VoxelPart = bug.body
	var tr := body.global_transform
	var p := tr.origin
	var rush: bool = bug.id in [m.sipper,m.biter,m.diver]
	var eyes := HOT if m.stage==2 or rush else FEED
	if bug.role in ["bearer","climb"]:
		var hook := a.torso.to_global(Vector3(0.38,2.04,-0.20))
		var sag := 0.34 if bug.role=="climb" else clampf(0.5-0.26*p.distance_to(hook),0.043,0.42)
		var before := hook
		for i in range(1,11):
			var u := i*0.1
			var q := hook.lerp(p,u)-U*(sag*4.0*u*(1.0-u))
			_bar(out,before,q,0.035,SILK,1.05)
			before = q
			if i%5==0:
				_box(out,q,Vector3.ONE*0.076,GOLD)
		eyes = GOLD
	var cycle := t*TAU*(7.7 if rush else 4.0)+float(bug.index)*0.9
	var fold := 0.55*sin(cycle)
	if m.move=="wing_gale" and bug.role=="bearer":
		fold = 1.11
	if bug.id==m.diver:
		fold = 1.25
	if bug.id==m.biter and float(bug.get("hover",0.0))>0.0:
		fold = 0.70
	for s: float in [-1.0,1.0]:
		# Each luminous border folds on a separate wing axis. Eyespots
		# remain legible at a distance, even when the wing turns edge on.
		var fan := tr.rotated_local(U,s*fold)
		if bug.torn>0 and s>0:
			continue
		var span := 0.51 if rush else 0.43
		var edge := Vector3(span*s,0.31,0.035)
		var base := Vector3(0.045*s,0.028,0.14)
		var sweep := Vector3(span*s*0.65,0.006,0.16)
		var last := base
		for i in range(1,6):
			var u := i*0.20
			var end := base.lerp(edge,u)+U*sin(PI*u)*0.104
			_bar(out,fan*last,fan*end,0.052,eyes,1.34)
			last = end
		_bar(out,fan*edge,fan*sweep,0.046,PINK if rush else SILK,0.94)
		var dot := Vector3(s*0.273,0.16,0.17)
		_box(out,fan*dot,Vector3(0.126,0.15,0.093),DARK,0.12,fan.basis)
		_box(out,fan*(dot+Z*0.057),Vector3.ONE*0.082,eyes,2.01,fan.basis)
		_bar(out,tr*Vector3(s*0.038,0.17,0.08),tr*Vector3(s*0.14,0.36,0.18),0.025,GOLD)
	var n := 15 if rush or bug.role=="return" else 4
	for i in n:
		var u := fposmod(i*0.073+t*1.97,1.0)
		var q := p-body.linear_velocity*u*0.22+_rad(i*2.41)*0.21-U*u*u*0.53
		_box(out,q,Vector3.ONE*(0.06-u*0.03),eyes,1.46)
	if bug.id==m.biter or bug.id==m.sipper:
		var tip: Vector3 = a.director.hand()
		for i in 12:
			var u := fposmod(i/12.0+1.67*t,1.0)
			var q := p.lerp(tip,u)+U*sin(PI*u)*0.13
			_box(out,q,Vector3.ONE*0.03,FEED if bug.id==m.sipper else PINK,1.24)
	if bug.id==m.diver and m.move=="moth_dive":
		for i in 18:
			_box(out,p.lerp(m.target,i/18.0),Vector3.ONE*0.049,HOT,1.49)


## Paired golden seams stay planted while scales lift, then race down
## the same fan. Reuse the existing instanced pass and 76-cell budget.
static func _gale(out: Array, m: Dictionary, t: float) -> void:
	var source: Vector3 = m.gale_from.slide(U)+U*0.09
	var axis: Vector3 = m.gale_axis
	var reach: float = m.gale_radius
	var half: float = m.gale_half
	var warning: bool = m.move=="wing_gale"
	var beat := 1.0-clampf((float(m.gale_until)-t)/0.30,0.0,1.0)
	for side: float in [-1.0,1.0]:
		var edge := axis.rotated(U,side*half)
		for i in 10:
			var end := source+edge*reach*(i+1)*0.1
			_bar(out,end-edge*0.42,end,0.065,GOLD if warning else SILK,1.43)
	for i in 55:
		var ray := axis.rotated(U,half*(float(i%11)/5.0-1.0))
		var lift := fposmod(t*1.74+i*0.257,1.0)
		var u := 1.0 if i<11 else 0.15+0.81*lift
		var p := source+ray*reach*(u if warning else lerpf(u*0.24,1.0,beat))
		p += U*(0.12+lift*0.67 if warning else lift*1.28)
		var trail := U*0.14 if warning else ray*0.38
		_bar(out,p-trail,p,0.063,IVORY if i%3==0 else GOLD,1.24)


static func _moves(a: Creature, out: Array) -> void:
	var m := a.memory
	var t := a.age
	if m.move=="ember_rain" or t<m.burn_until:
		for i in 82:
			var ray := _rad(i*2.41)
			var p: Vector3 = m.scorch+ray*sqrt(float(i)/82.0)*2.50
			var u := fposmod(t*1.32+i*0.329,1.0)
			var color := GOLD if i%3==0 else HOT
			if m.move=="ember_rain":
				_box(out,m.scorch+ray*2.5,Vector3.ONE*0.092,color,1.14)
			else:
				_box(out,p,Vector3(0.28,0.072,0.22),BRASS if i%3 else DARK)
				_bar(out,p,p+U*(0.081+u*0.34)+ray*(u*0.14),0.062,color,1.50)
			var drop: Vector3 = (a.pos()-U*0.92).lerp(p,sqrt(u))
			drop.y += (1.0-u)*u*1.21
			_box(out,drop,Vector3(0.048,0.13,0.049),IVORY if i%5==0 else color,1.58)
	if m.hard and (m.move=="wing_gale" or t<m.gale_until):
		_gale(out,m,t)
	elif m.move=="wing_gale" or t<m.gale_until:
		var r := 1.0-clampf((float(m.gale_until)-t)/0.30,0.0,1.0)
		var tr := a.torso.global_transform
		for i in 76:
			var yaw := -0.98+1.96*float(i%19)/18.0
			var ray := Z.rotated(U,yaw)
			var p := tr*(ray*(6.0 if m.move=="wing_gale" else 0.73+r*5.27))
			p.y = 0.13+float(i%4)*0.41
			_bar(out,p,p+tr.basis*ray*0.19,0.053,GOLD if i%3 else SILK)
	if m.move=="lantern_flare":
		var source := a.torso.to_global(Vector3(0.0,-0.26,1.47))
		for i in 27:
			var u := fposmod(i*0.19+t*1.62,1.0)
			var at := source.lerp(m.target,u*0.93)
			var ray := _rad(i*2.41)*(1.0-u)*0.114
			_box(out,at+ray,Vector3.ONE*0.069,HOT if i%2 else PEACH,1.38)
	if m.move=="lantern_fall":
		var p := a.pos().slide(U)+U*0.061
		for i in 18:
			var ray := _rad(i*TAU/18.0)
			_bar(out,p+ray,p+ray*1.24,0.079,HOT,1.44)
